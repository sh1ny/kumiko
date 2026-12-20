import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:domain/domain.dart';
import 'package:host_protocol/host_protocol.dart';
import 'package:sqlite3/sqlite3.dart';

import '../host_faults.dart';
import '../host_log.dart';
import '../host_options.dart';
import '../store/store.dart';
import 'adapter_detector.dart';

const _permissionsKey = 'agents.permissions';
const _maxBuiltinEditsBytes = 8 * 1024;
const _maxComposedProfileBytes = maxProfileBytes - 256;
// Leave room for the JSON-RPC envelope, including its request id.
const _listBudget = maxControlMessage - 1024;
final _reportedModelControls = RegExp(r'[\x00-\x1f\x7f-\x9f]');
final _jsonBytes = JsonUtf8Encoder();

RpcException _invalidProfile(String field, String message) =>
    RpcException(ErrorCode.invalidProfile, message, {'field': field});

/// Detected fields are not stored. Every reader composes through here, and
/// every launch uses [launchArgs] and [launchEnv]. A new editable field needs
/// its own key here and in the diff (C6).
RuntimeProfile composeBuiltin(
  RuntimeProfile detected,
  Json edits, {
  bool allowManaged = true,
  bool codexSettings = false,
}) {
  T edited<T>(String field, T original) =>
      edits.containsKey(field) ? edits[field] as T : original;
  final rawArgs = edits['args'];
  final rawEnv = edits['env'];
  final model = edited('model', detected.model);
  final effort = edited('reasoningEffort', detected.reasoningEffort?.name);
  final permissions = edited('permissions', detected.permissions?.name);
  final composed = RuntimeProfile(
    id: detected.id,
    name: edited('name', detected.name),
    runtimeKind: detected.runtimeKind,
    executable: edited('executable', detected.executable),
    baseArgs: detected.args,
    args: rawArgs == null ? const [] : (rawArgs as List).cast<String>(),
    env: rawEnv == null ? detected.env : (rawEnv as Map).cast<String, String>(),
    program: edited('program', detected.program),
    model: model,
    reasoningEffort: effort == null
        ? null
        : ReasoningEffort.values.byName(effort),
    permissions: permissions == null
        ? null
        : PermissionLevel.values.byName(permissions),
  );
  if (composed.program != null && composed.env.keys.any(_isClaudeProgramKey)) {
    throw _invalidProfile(
      'env',
      'Command and $claudeProgramEnvKey cannot both be set.',
    );
  }
  _validateProfile(
    composed,
    allowManaged: allowManaged,
    codexSettings: codexSettings,
  );
  if (_jsonBytes.convert(composed.toJson()).length > _maxComposedProfileBytes) {
    throw _invalidProfile(
      'profile',
      'A built-in profile may be at most $_maxComposedProfileBytes bytes.',
    );
  }
  return composed;
}

bool _isClaudeProgramKey(String key) =>
    (Platform.isWindows ? key.toUpperCase() : key) == claudeProgramEnvKey;

void _validateProfile(
  RuntimeProfile profile, {
  bool allowManaged = false,
  bool codexSettings = false,
}) {
  final issues = RuntimeProfileDefinition(
    id: profile.id,
    name: profile.name,
    runtimeKind: profile.runtimeKind,
    executable: profile.executable,
    args: launchArgs(profile),
    env: launchEnv(profile),
    model: profile.model,
    reasoningEffort: profile.reasoningEffort,
    permissions: profile.permissions,
  ).validate(codexSettings: codexSettings);
  for (final issue in issues) {
    if (issue is ManagedArgumentConflict) {
      if (allowManaged) continue;
      throw RpcException(
        ErrorCode.runtimeArgumentConflict,
        issue.message,
        issue.data,
      );
    }
    throw _invalidProfile(issue.field, issue.message);
  }
}

const _ompModes = {
  PermissionLevel.ask: 'always-ask',
  PermissionLevel.acceptEdits: 'write',
  PermissionLevel.fullAccess: 'yolo',
};
const _claudeModes = {
  PermissionLevel.ask: 'default',
  PermissionLevel.acceptEdits: 'acceptEdits',
  PermissionLevel.approveForMe: 'auto',
  PermissionLevel.fullAccess: 'bypassPermissions',
};

/// Resolve settings for the calling peer; legacy Codex owns its own config.
RuntimeSettings effectiveSettings(
  RuntimeProfile profile,
  PermissionLevel allAgents, {
  bool codexSettings = false,
}) {
  final requested = profile.permissions ?? allAgents;
  if (codexSettings && profile.runtimeKind == 'codex') {
    return RuntimeSettingsApplied(
      level: requested,
      appliedBy: RuntimeSettingsApplication.codexThread,
    );
  }
  final level = runtimePermissionLevel(profile.runtimeKind, requested);
  if (level == null) {
    return const RuntimeSettingsNotApplied(reason: 'agent-config');
  }
  final modes = profile.runtimeKind == 'omp' ? _ompModes : _claudeModes;
  return RuntimeSettingsApplied(
    level: level,
    inPlaceOf: level == requested ? null : requested,
    nativeMode: modes[level]!,
    appliedBy: profile.runtimeKind == 'omp'
        ? RuntimeSettingsApplication.commandLine
        : RuntimeSettingsApplication.confirmed,
  );
}

String launchFingerprint(
  RuntimeProfile profile,
  List<String> args,
  Map<String, String> env,
  RuntimeSettings settings,
) {
  final applied = settings is RuntimeSettingsApplied ? settings : null;
  // The object keys (including environment names) are in canonical order.
  return sha256
      .convert(
        _jsonBytes.convert({
          'appliedBy': ?applied?.appliedBy.name,
          if (applied != null) 'effort': ?profile.reasoningEffort?.name,
          'executable': profile.executable,
          'kind': profile.runtimeKind,
          'launchArgs': args,
          'launchEnv': SplayTreeMap<String, String>.of(env),
          if (applied?.appliedBy == RuntimeSettingsApplication.codexThread)
            'level': applied!.level.name,
          if (applied != null) 'model': ?profile.model,
          'nativeMode': ?applied?.nativeMode,
        }),
      )
      .toString();
}

List<RuntimeManagedArgument> _managedReport(
  RuntimeProfile profile,
  List<String> args, {
  required bool codexSettings,
}) {
  final reports = <ManagedArgument, (int, String?)>{};
  for (final match in matchManagedArguments(
    profile.runtimeKind,
    args,
    codexSettings: codexSettings,
  )) {
    final old = reports[match.argument];
    reports[match.argument] = old == null
        ? (1, match.conversion)
        : (old.$1 + 1, old.$2 == match.conversion ? old.$2 : null);
  }
  return [
    for (final report in reports.entries)
      RuntimeManagedArgument(
        report.key.flag,
        report.key.field,
        report.value.$1,
        report.value.$2 != null,
      ),
  ];
}

bool _sameArgs(List<String>? left, List<String>? right) {
  if (identical(left, right)) return true;
  if (left == null || right == null || left.length != right.length) {
    return false;
  }
  for (var i = 0; i < left.length; i++) {
    if (left[i] != right[i]) return false;
  }
  return true;
}

bool _sameEnv(Map<String, String> left, Map<String, String> right) =>
    left.length == right.length &&
    left.entries.every((e) => right[e.key] == e.value);

/// Capture once at `_open` entry (C17). A run never reads the profile or
/// inherited level again, including while it waits for attach or restores.
class LaunchPlan {
  LaunchPlan._(
    this.profile,
    this.args,
    this.env,
    this.settings,
    this.fingerprint,
  );
  final RuntimeProfile profile;
  final List<String> args;
  final Map<String, String> env;
  final RuntimeSettings settings;
  final String fingerprint;

  List<String> get processArgs {
    if (profile.runtimeKind != 'omp') return args;
    final applied = settings as RuntimeSettingsApplied;
    return [
      '--approval-mode=${applied.nativeMode}',
      if (profile.model case final model?) '--model=$model',
      if (profile.reasoningEffort case final effort?)
        '--thinking=${effort.name}',
      ...args,
    ];
  }

  AgentRunSettings runSettings({RuntimeSettingsNotApplied? without}) {
    final resolved = without ?? settings;
    return AgentRunSettings(
      settings: resolved,
      fingerprint: without == null
          ? fingerprint
          : launchFingerprint(profile, args, env, without),
      model: resolved is RuntimeSettingsApplied ? profile.model : null,
      effort: resolved is RuntimeSettingsApplied
          ? profile.reasoningEffort
          : null,
    );
  }
}

typedef _DefaultRow = (String id, String name);
typedef _BuiltinRow = (
  RuntimeProfile? profile,
  RuntimeRetainedEdit? retained,
  bool edited,
);

/// Owns the current host run's profiles, defaults, reported models and list
/// generation. A snapshot of a mutation is built before its transaction commits.
class RuntimeProfileService {
  RuntimeProfileService({
    required this._store,
    required this._log,
    required this._faults,
    required HostOptions options,
  }) {
    _detected = AdapterDetector(
      AdapterDetectionConfig(
        pathDirs: options.runtimeSearchPath,
        wellKnownDirs: options.runtimeWellKnownDirs,
      ),
    ).detect();
  }

  final Store _store;
  final HostLog _log;
  final HostFaults _faults;
  late final Future<AdapterDetectionResult> _detected;
  int _generation = 1;
  List<String> _claudeModels = const [];

  void reportClaudeModels(Iterable<String> report) {
    final models = <String>{};
    for (final id in report) {
      if (id.isEmpty ||
          id.length > maxRuntimeModelBytes ||
          _reportedModelControls.hasMatch(id) ||
          utf8.encode(id).length > maxRuntimeModelBytes) {
        continue;
      }
      models.add(id);
      if (models.length == 32) break;
    }
    final next = List<String>.unmodifiable(models);
    if (_sameArgs(next, _claudeModels)) return;
    _claudeModels = next;
    _generation++;
  }

  RpcException _storeFailed(Object cause) => RpcException(
    ErrorCode.storeError,
    'runtime profile store failed: $cause',
  );

  T _read<T>(T Function() body) {
    try {
      return body();
    } on SqliteException catch (error) {
      throw _storeFailed(error);
    }
  }

  T _write<T>(T Function() body) => _read(() {
    if (_faults.profileWriteFails) {
      throw RpcException(
        ErrorCode.storeError,
        'injected profile write failure',
      );
    }
    _store.execute('BEGIN IMMEDIATE');
    try {
      final result = body();
      _store.execute('COMMIT');
      return result;
    } catch (_) {
      try {
        _store.execute('ROLLBACK');
      } on SqliteException {
        /* Already rolled back. */
      }
      rethrow;
    }
  });

  int _writes() =>
      _store.select('SELECT total_changes()').single.values.single as int;

  LaunchPlan capture(RuntimeProfile profile, {bool codexSettings = false}) {
    final level = _read(_level);
    final args = launchArgs(profile);
    final env = launchEnv(profile);
    final settings = effectiveSettings(
      profile,
      level,
      codexSettings: codexSettings,
    );
    return LaunchPlan._(
      profile,
      args,
      env,
      settings,
      launchFingerprint(profile, args, env, settings),
    );
  }

  PermissionLevel _level() {
    final value = _store
        .select("SELECT value FROM setting WHERE key = 'agents.permissions'")
        .firstOrNull;
    return value == null
        ? PermissionLevel.fullAccess
        : PermissionLevel.values.byName(value['value']! as String);
  }

  static RuntimeProfile _user(Row row) => RuntimeProfile(
    id: row['id'] as String,
    name: row['name'] as String,
    runtimeKind: row['runtime_kind'] as String,
    executable: row['executable'] as String,
    args: decodeProfileArgs(row['args_json'] as String),
    env: (jsonDecode(row['env_json'] as String) as Map).cast<String, String>(),
    model: row['model'] as String?,
    reasoningEffort: switch (row['reasoning_effort']) {
      final String name => ReasoningEffort.values.byName(name),
      _ => null,
    },
    permissions: switch (row['permissions']) {
      final String name => PermissionLevel.values.byName(name),
      _ => null,
    },
  );

  static Iterable<(String, String, String, RuntimeProfile?)> _builtins(
    AdapterDetectionResult detection,
  ) => [
    (builtinClaudeRuntimeId, 'claude-code', 'Claude Code', detection.profile),
    (builtinCodexRuntimeId, 'codex', 'Codex', detection.codex),
    (builtinOmpRuntimeId, 'omp', 'OMP', detection.omp),
  ];

  _BuiltinRow _compose(
    String id,
    String kind,
    String name,
    RuntimeProfile? detected,
    Json? edits,
  ) {
    final hasEdits = edits != null;
    RuntimeRetainedEdit? retained(RuntimeRetainedEditReason reason) => hasEdits
        ? RuntimeRetainedEdit(
            id: id,
            name: edits['name'] as String? ?? name,
            runtimeKind: kind,
            reason: reason,
          )
        : null;
    if (detected == null) {
      return (null, retained(RuntimeRetainedEditReason.notDetected), false);
    }
    try {
      return (
        composeBuiltin(detected, edits ?? const {}),
        null,
        edits?.isNotEmpty ?? false,
      );
    } on RpcException catch (error) {
      if (error.reason != ErrorCode.invalidProfile) rethrow;
      return (null, retained(RuntimeRetainedEditReason.overLimit), false);
    }
  }

  ({
    List<RuntimeProfile> profiles,
    Set<String> edited,
    List<RuntimeRetainedEdit> retained,
  })
  _project(AdapterDetectionResult detection) {
    final edits = {
      for (final row in _store.select(
        'SELECT id, edits_json FROM runtime_builtin_edit',
      ))
        row['id'] as String: jsonDecode(row['edits_json'] as String) as Json,
    };
    final profiles = <RuntimeProfile>[];
    final edited = <String>{};
    final retained = <RuntimeRetainedEdit>[];
    for (final (id, kind, name, detected) in _builtins(detection)) {
      final (profile, kept, changed) = _compose(
        id,
        kind,
        name,
        detected,
        edits[id],
      );
      if (profile != null) profiles.add(profile);
      if (changed) edited.add(id);
      if (kept != null) retained.add(kept);
    }
    profiles.addAll(
      _store
          .select('SELECT * FROM runtime_profile ORDER BY created_at, rowid')
          .map(_user),
    );
    return (profiles: profiles, edited: edited, retained: retained);
  }

  Map<String, _DefaultRow> _defaults() => {
    for (final row in _store.select(
      'SELECT runtime_kind, profile_id, profile_name FROM runtime_default',
    ))
      row['runtime_kind'] as String: (
        row['profile_id'] as String,
        row['profile_name'] as String,
      ),
  };

  Map<String, _DefaultRow> _neededDefaults(
    List<RuntimeProfile> profiles,
    Map<String, _DefaultRow> stored,
  ) {
    final writes = <String, _DefaultRow>{};
    for (final profile in profiles) {
      final kind = profile.runtimeKind;
      if (!supportedRuntimeKinds.contains(kind)) continue;
      final old = stored[kind];
      if (old == null) {
        writes.putIfAbsent(kind, () => (profile.id, profile.name));
      } else if (old.$1 == profile.id && old.$2 != profile.name) {
        writes[kind] = (profile.id, profile.name);
      }
    }
    return writes;
  }

  void _setDefault(String kind, _DefaultRow profile) => _store.execute(
    'INSERT INTO runtime_default VALUES (?, ?, ?) '
    'ON CONFLICT(runtime_kind) DO UPDATE SET profile_id = excluded.profile_id, '
    'profile_name = excluded.profile_name WHERE profile_id <> excluded.profile_id '
    'OR profile_name <> excluded.profile_name',
    [kind, profile.$1, profile.$2],
  );

  RuntimeListResult _snapshot(
    AdapterDetectionResult detection,
    ({
      List<RuntimeProfile> profiles,
      Set<String> edited,
      List<RuntimeRetainedEdit> retained,
    })
    view,
    Map<String, _DefaultRow> defaults,
    int generation, {
    bool mutation = false,
    required bool codexSettings,
  }) {
    final level = _level();
    final status = <String, RuntimeProfileStatus>{};
    final byId = <String, RuntimeProfile>{};
    for (final p in view.profiles) {
      byId[p.id] = p;
      final settings = effectiveSettings(
        p,
        level,
        codexSettings: codexSettings,
      );
      final args = launchArgs(p);
      status[p.id] = RuntimeProfileStatus(
        settings: settings,
        edited: view.edited.contains(p.id),
        fingerprint: launchFingerprint(p, args, launchEnv(p), settings),
        managedArguments: _managedReport(p, args, codexSettings: codexSettings),
      );
    }
    RuntimeDefault describe(String kind) {
      final entry = defaults[kind];
      final available = byId[entry?.$1]?.runtimeKind == kind;
      return RuntimeDefault(
        runtimeKind: kind,
        profileId: entry?.$1,
        profileName: entry?.$2,
        available: available,
        reason: available
            ? null
            : _unavailableReason(kind, entry?.$1, detection),
      );
    }

    final answer = RuntimeListResult(
      generation: generation,
      level: level,
      profiles: view.profiles,
      defaults: [for (final kind in supportedRuntimeKinds) describe(kind)],
      statuses: status,
      retainedEdits: view.retained,
      models: {if (_claudeModels.isNotEmpty) 'claude-code': _claudeModels},
    );
    if ((mutation && _faults.runtimeListTooLarge) ||
        _jsonBytes.convert(answer.toJson()).length > _listBudget) {
      throw RpcException(
        ErrorCode.listTooLarge,
        'The agent profile list does not fit one reply.',
      );
    }
    return answer;
  }

  RuntimeListResult _change(
    AdapterDetectionResult detection,
    void Function() change, {
    required bool codexSettings,
  }) {
    final answer = _write(() {
      final before = _writes();
      change();
      final view = _project(detection);
      final defaults = _defaults();
      for (final entry in _neededDefaults(view.profiles, defaults).entries) {
        _setDefault(entry.key, entry.value);
        defaults[entry.key] = entry.value;
      }
      final generation = _generation + (before == _writes() ? 0 : 1);
      return _snapshot(
        detection,
        view,
        defaults,
        generation,
        mutation: true,
        codexSettings: codexSettings,
      );
    });
    // No await between commit and publishing this generation to other readers.
    _generation = answer.generation;
    return answer;
  }

  Future<RuntimeListResult> list({bool codexSettings = false}) async {
    final detection = await _detected;
    return _read(() {
      final view = _project(detection);
      final defaults = _defaults();
      if (_neededDefaults(view.profiles, defaults).isEmpty) {
        return _snapshot(
          detection,
          view,
          defaults,
          _generation,
          codexSettings: codexSettings,
        );
      }
      return _change(detection, () {}, codexSettings: codexSettings);
    });
  }

  static String _unavailableReason(
    String kind,
    String? id,
    AdapterDetectionResult detection,
  ) {
    if (id != null && !isBuiltinProfileId(id)) {
      return 'The default runtime profile for $kind is unavailable. Choose or add a runtime profile.';
    }
    return switch (kind) {
      'claude-code' => detection.reason ?? adapterInstallReason,
      'codex' => 'Codex was not detected. Install the native Codex CLI or add a runtime profile.',
      'omp' => 'OMP was not detected. Install the native OMP CLI or add a runtime profile.',
      _ => 'No runtime profile is available for $kind.',
    };
  }

  RuntimeProfile? _find(AdapterDetectionResult detection, String id) {
    if (isBuiltinProfileId(id)) {
      for (final (key, kind, name, detected) in _builtins(detection)) {
        if (key != id || detected == null) continue;
        final row = _store.select(
          'SELECT edits_json FROM runtime_builtin_edit WHERE id = ?',
          [id],
        ).firstOrNull;
        return _compose(
          id,
          kind,
          name,
          detected,
          row == null ? null : jsonDecode(row['edits_json'] as String) as Json,
        ).$1;
      }
      return null;
    }
    final row = _store.select('SELECT * FROM runtime_profile WHERE id = ?', [
      id,
    ]).firstOrNull;
    return row == null ? null : _user(row);
  }

  Future<RuntimeProfile?> find(String id) async {
    final detection = await _detected;
    return _read(() => _find(detection, id));
  }

  Future<RuntimeListResult> save(
    RuntimeSaveParams params, {
    bool codexSettings = false,
  }) async {
    final profile = params.profile;
    _requireSupported(profile.runtimeKind);
    final detection = await _detected;
    final answer = _change(detection, () {
      if (profile.isBuiltin) {
        _saveBuiltin(detection, profile, codexSettings: codexSettings);
      } else {
        _saveUser(profile, codexSettings: codexSettings);
      }
      if (params.makeDefault) {
        _setDefault(profile.runtimeKind, (profile.id, profile.name));
      }
    }, codexSettings: codexSettings);
    _log.event('runtime-save', ids: {'profile': profile.id});
    return answer;
  }

  void _saveBuiltin(
    AdapterDetectionResult detection,
    RuntimeProfile profile, {
    required bool codexSettings,
  }) {
    final detected = _builtins(detection)
        .where((e) => e.$1 == profile.id)
        .firstOrNull
        ?.$4;
    if (detected == null) throw _unknown(profile.id);
    if (profile.runtimeKind != detected.runtimeKind ||
        !_sameArgs(profile.baseArgs, detected.args)) {
      throw RpcException(
        ErrorCode.builtinBaseReadOnly,
        'The detected base of a built-in profile is read-only.',
      );
    }
    final claude = detected.runtimeKind == 'claude-code';
    if (claude && profile.executable != detected.executable) {
      throw RpcException(
        ErrorCode.builtinBaseReadOnly,
        'The detected Node executable is read-only.',
      );
    }
    if (!claude && profile.program != null) {
      throw _invalidProfile(
        'program',
        'Only the Claude Code built-in has a separate program.',
      );
    }
    final edits = <String, Object?>{
      if (profile.name != detected.name) 'name': profile.name,
      if (profile.executable != detected.executable)
        'executable': profile.executable,
      if (profile.program != detected.program) 'program': profile.program,
      if (profile.args.isNotEmpty) 'args': profile.args,
      if (!_sameEnv(profile.env, detected.env)) 'env': profile.env,
      if (profile.model != detected.model) 'model': profile.model,
      if (profile.reasoningEffort != detected.reasoningEffort)
        'reasoningEffort': profile.reasoningEffort?.name,
      if (profile.permissions != detected.permissions)
        'permissions': profile.permissions?.name,
    };
    final encoded = jsonEncode(edits);
    if (utf8.encode(encoded).length > _maxBuiltinEditsBytes) {
      throw _invalidProfile(
        'profile',
        'Built-in edits may be at most $_maxBuiltinEditsBytes bytes.',
      );
    }
    composeBuiltin(
      detected,
      edits,
      allowManaged: false,
      codexSettings: codexSettings,
    );
    if (edits.isEmpty) {
      _store.execute('DELETE FROM runtime_builtin_edit WHERE id = ?', [
        profile.id,
      ]);
    } else {
      _store.execute(
        'INSERT INTO runtime_builtin_edit VALUES (?, ?, ?, ?) '
        'ON CONFLICT(id) DO UPDATE SET edits_json = excluded.edits_json, '
        'updated_at = excluded.updated_at WHERE edits_json <> excluded.edits_json',
        [profile.id, profile.runtimeKind, encoded, _now()],
      );
    }
  }

  void _saveUser(RuntimeProfile profile, {required bool codexSettings}) {
    if (profile.program != null || profile.baseArgs != null) {
      throw _invalidProfile(
        'profile',
        'Only a built-in profile has a detected launch base.',
      );
    }
    _validateProfile(profile, codexSettings: codexSettings);
    final row = _store.select(
      'SELECT runtime_kind FROM runtime_profile WHERE id = ?',
      [profile.id],
    ).firstOrNull;
    if (row != null && row['runtime_kind'] != profile.runtimeKind) {
      throw _invalidProfile(
        'runtimeKind',
        'A runtime profile cannot change kind. Copy it to choose another kind.',
      );
    }
    if (row == null &&
        (_store
                    .select('SELECT COUNT(*) FROM runtime_profile')
                    .single
                    .values
                    .single
                as int) >=
            maxUserProfiles) {
      throw RpcException(
        ErrorCode.invalidProfile,
        'At most $maxUserProfiles runtime profiles can be kept.',
        {'detail': 'profile-cap'},
      );
    }
    final now = _now();
    _store.execute(
      'INSERT INTO runtime_profile(id, name, runtime_kind, executable, args_json, env_json, '
      'created_at, updated_at, model, reasoning_effort, permissions) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?) '
      'ON CONFLICT(id) DO UPDATE SET name = excluded.name, executable = excluded.executable, '
      'args_json = excluded.args_json, env_json = excluded.env_json, updated_at = excluded.updated_at, '
      'model = excluded.model, reasoning_effort = excluded.reasoning_effort, permissions = excluded.permissions '
      'WHERE name <> excluded.name OR executable <> excluded.executable OR args_json <> excluded.args_json '
      'OR env_json <> excluded.env_json OR model IS NOT excluded.model OR reasoning_effort IS NOT excluded.reasoning_effort '
      'OR permissions IS NOT excluded.permissions',
      [
        profile.id,
        profile.name,
        profile.runtimeKind,
        profile.executable,
        encodeProfileArgs(profile.args),
        jsonEncode(profile.env),
        now,
        now,
        profile.model,
        profile.reasoningEffort?.name,
        profile.permissions?.name,
      ],
    );
  }

  Future<RuntimeListResult> remove(
    RuntimeRemoveParams params, {
    bool codexSettings = false,
  }) async {
    if (isBuiltinProfileId(params.id)) throw _readOnly();
    final detection = await _detected;
    final answer = _change(detection, () {
      final before = _writes();
      _store.execute('DELETE FROM runtime_profile WHERE id = ?', [params.id]);
      if (before == _writes()) throw _unknown(params.id);
    }, codexSettings: codexSettings);
    _log.event('runtime-remove', ids: {'profile': params.id});
    return answer;
  }

  Future<RuntimeListResult> setDefault(
    RuntimeSetDefaultParams params, {
    bool codexSettings = false,
  }) async {
    _requireSupported(params.runtimeKind);
    final detection = await _detected;
    final answer = _change(detection, () {
      final profile = _find(detection, params.id);
      if (profile == null || profile.runtimeKind != params.runtimeKind) {
        throw _unknown(params.id);
      }
      _setDefault(profile.runtimeKind, (profile.id, profile.name));
    }, codexSettings: codexSettings);
    _log.event('runtime-default', ids: {'profile': params.id});
    return answer;
  }

  Future<RuntimeListResult> reset(
    RuntimeResetParams params, {
    bool codexSettings = false,
  }) async {
    final detection = await _detected;
    if (!_builtins(detection).any((b) => b.$1 == params.id)) {
      throw _unknown(params.id);
    }
    return _change(detection, () {
      _store.execute('DELETE FROM runtime_builtin_edit WHERE id = ?', [
        params.id,
      ]);
    }, codexSettings: codexSettings);
  }

  Future<RuntimeListResult> setLevel(
    RuntimeSetLevelParams params, {
    bool codexSettings = false,
  }) async {
    final detection = await _detected;
    return _change(detection, () {
      if (_level() == params.level) return;
      _store.execute(
        'INSERT INTO setting VALUES (?, ?) ON CONFLICT(key) DO UPDATE SET value = excluded.value',
        [_permissionsKey, params.level.name],
      );
    }, codexSettings: codexSettings);
  }

  void _requireSupported(String kind) {
    if (!supportedRuntimeKinds.contains(kind)) {
      throw _invalidProfile('runtimeKind', 'Unsupported runtime kind "$kind".');
    }
  }

  String _now() => DateTime.now().toUtc().toIso8601String();

  RpcException _unknown(String id) => RpcException(
    ErrorCode.invalidProfile,
    'There is no available runtime profile "$id".',
  );

  RpcException _readOnly() => RpcException(
    ErrorCode.readOnlyProfile,
    'Built-in runtime profiles cannot be removed. Reset their edits instead.',
  );
}
