import 'dart:convert';

import 'package:domain/domain.dart';
import 'package:host_protocol/host_protocol.dart';
import 'package:sqlite3/sqlite3.dart';

import '../host_faults.dart';
import '../host_log.dart';
import '../host_options.dart';
import '../store/store.dart';
import 'adapter_detector.dart';

/// Detected profiles are read-only and memory-only; user profiles and per-kind
/// defaults live in the store. The historical `default_runtime` setting is
/// retained by the migration and is never read by this service.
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

  List<RuntimeProfile> _users() => [
    for (final row in _store.select(
      'SELECT id, name, runtime_kind, executable, args_json, env_json FROM runtime_profile ORDER BY created_at, rowid',
    ))
      RuntimeProfile(
        id: row['id'] as String,
        name: row['name'] as String,
        runtimeKind: row['runtime_kind'] as String,
        executable: row['executable'] as String,
        args: decodeProfileArgs(row['args_json'] as String),
        env: {
          for (final e
              in (jsonDecode(row['env_json'] as String) as Map).entries)
            e.key as String: e.value as String,
        },
      ),
  ];

  static Iterable<RuntimeProfile> _builtins(
    AdapterDetectionResult detection,
  ) sync* {
    if (detection.profile case final profile?) yield profile;
    if (detection.codex case final profile?) yield profile;
    if (detection.omp case final profile?) yield profile;
  }

  Map<String, (String, String)> _defaults() => {
    for (final row in _store.select(
      'SELECT runtime_kind, profile_id, profile_name FROM runtime_default',
    ))
      row['runtime_kind'] as String: (
        row['profile_id'] as String,
        row['profile_name'] as String,
      ),
  };

  void _ensureDefault(RuntimeProfile profile) => _store.execute(
    'INSERT INTO runtime_default VALUES (?, ?, ?) '
    'ON CONFLICT(runtime_kind) DO NOTHING',
    [profile.runtimeKind, profile.id, profile.name],
  );

  void _refreshName(RuntimeProfile profile) => _store.execute(
    'UPDATE runtime_default SET profile_name = ? '
    'WHERE runtime_kind = ? AND profile_id = ? AND profile_name <> ?',
    [profile.name, profile.runtimeKind, profile.id, profile.name],
  );

  /// Built-ins precede users in creation order. Stored defaults are never
  /// replaced by detection or removal.
  Future<RuntimeListResult> list() async {
    final detection = await _detected;
    final profiles = _read(() => [..._builtins(detection), ..._users()]);
    final first = <String, RuntimeProfile>{};
    final byId = <String, RuntimeProfile>{};
    for (final profile in profiles) {
      first.putIfAbsent(profile.runtimeKind, () => profile);
      byId[profile.id] = profile;
    }
    var stored = _read(_defaults);
    RuntimeProfile? match(String kind, (String, String)? entry) {
      final profile = byId[entry?.$1];
      return profile?.runtimeKind == kind ? profile : null;
    }

    bool needsWrite(String kind) {
      final entry = stored[kind];
      if (entry == null) return first.containsKey(kind);
      final profile = match(kind, entry);
      return profile != null && profile.name != entry.$2;
    }

    if (supportedRuntimeKinds.any(needsWrite)) {
      stored = _write(() {
        final current = _defaults();
        for (final kind in supportedRuntimeKinds) {
          final entry = current[kind];
          if (entry == null) {
            if (first[kind] case final profile?) _ensureDefault(profile);
          } else if (match(kind, entry) case final profile?) {
            if (profile.name != entry.$2) _refreshName(profile);
          }
        }
        return _defaults();
      });
    }
    RuntimeDefault describe(String kind) {
      final entry = stored[kind];
      final available = match(kind, entry) != null;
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

    return RuntimeListResult(
      profiles: profiles,
      defaults: [for (final kind in supportedRuntimeKinds) describe(kind)],
    );
  }

  static String _unavailableReason(
    String kind,
    String? id,
    AdapterDetectionResult detection,
  ) {
    if (id != null && !isBuiltinProfileId(id)) {
      return 'The default runtime profile for $kind is unavailable. '
          'Choose or add a runtime profile.';
    }
    return switch (kind) {
      'claude-code' => detection.reason ?? adapterInstallReason,
      'codex' =>
        'Codex was not detected. Install the native Codex CLI '
            'or add a runtime profile.',
      'omp' =>
        'OMP was not detected. Install the native OMP CLI '
            'or add a runtime profile.',
      _ => 'No runtime profile is available for $kind.',
    };
  }

  /// The exact stored/detected profile, or null.
  Future<RuntimeProfile?> find(String id) async {
    final detection = await _detected;
    if (detection.profile?.id == id) return detection.profile;
    if (detection.codex?.id == id) return detection.codex;
    if (detection.omp?.id == id) return detection.omp;
    return _read(() {
      for (final profile in _users()) {
        if (profile.id == id) return profile;
      }
      return null;
    });
  }

  /// Creates or edits a user profile after pure domain validation. The first
  /// save also selects a default atomically if none was ever selected.
  Future<EmptyResult> save(RuntimeSaveParams params) async {
    final profile = params.profile;
    if (profile.isBuiltin) throw _readOnly();
    _requireSupported(profile.runtimeKind);
    final issues = RuntimeProfileDefinition(
      id: profile.id,
      name: profile.name,
      runtimeKind: profile.runtimeKind,
      executable: profile.executable,
      args: profile.args,
      env: profile.env,
    ).validate();
    if (issues.isNotEmpty) {
      throw RpcException(
        ErrorCode.invalidProfile,
        issues.map((i) => i.message).join(' '),
        {'field': issues.first.field},
      );
    }
    final detection = await _detected;
    _write(() {
      final existing = _store.select(
        'SELECT runtime_kind FROM runtime_profile WHERE id = ?',
        [profile.id],
      );
      final exists = existing.isNotEmpty;
      if (exists && existing.single['runtime_kind'] != profile.runtimeKind) {
        throw RpcException(
          ErrorCode.invalidProfile,
          'A runtime profile cannot change kind. Copy it to choose another kind.',
          {'field': 'runtimeKind'},
        );
      }
      if (!exists &&
          (_store
                      .select('SELECT COUNT(*) AS n FROM runtime_profile')
                      .single['n']
                  as int) >=
              maxUserProfiles) {
        throw RpcException(
          ErrorCode.invalidProfile,
          'At most $maxUserProfiles runtime profiles can be kept.',
          {'detail': 'profile-cap'},
        );
      }
      final now = DateTime.now().toUtc().toIso8601String();
      _store.execute(
        'INSERT INTO runtime_profile(id, name, runtime_kind, executable, args_json, env_json, created_at, updated_at) '
        'VALUES (?, ?, ?, ?, ?, ?, ?, ?) ON CONFLICT(id) DO UPDATE SET name = excluded.name, '
        'executable = excluded.executable, args_json = excluded.args_json, env_json = excluded.env_json, updated_at = excluded.updated_at',
        [
          profile.id,
          profile.name,
          profile.runtimeKind,
          profile.executable,
          encodeProfileArgs(profile.args),
          jsonEncode(profile.env),
          now,
          now,
        ],
      );
      _refreshName(profile);
      final kind = profile.runtimeKind;
      final builtin = _builtins(detection)
          .where((p) => p.runtimeKind == kind)
          .firstOrNull;
      if (builtin != null) {
        _ensureDefault(builtin);
      } else {
        _store.execute(
          'INSERT INTO runtime_default '
          'SELECT runtime_kind, id, name FROM runtime_profile WHERE runtime_kind = ? '
          'ORDER BY created_at, rowid LIMIT 1 ON CONFLICT(runtime_kind) DO NOTHING',
          [kind],
        );
      }
    });
    _log.event('runtime-save', ids: {'profile': profile.id});
    return const EmptyResult();
  }

  /// Deletes only the user profile. Even its selected default and all native
  /// session records are intentionally left unchanged.
  Future<EmptyResult> remove(RuntimeRemoveParams params) async {
    if (isBuiltinProfileId(params.id)) throw _readOnly();
    await _detected;
    _write(() {
      if (!_exists(params.id)) throw _unknown(params.id);
      _store.execute('DELETE FROM runtime_profile WHERE id = ?', [params.id]);
    });
    _log.event('runtime-remove', ids: {'profile': params.id});
    return const EmptyResult();
  }

  Future<EmptyResult> setDefault(RuntimeSetDefaultParams params) async {
    final kind = params.runtimeKind;
    _requireSupported(kind);
    final detection = await _detected;
    _write(() {
      final builtin = _builtins(detection)
          .where((p) => p.id == params.id)
          .firstOrNull;
      final String? name;
      if (builtin != null) {
        name = builtin.runtimeKind == kind ? builtin.name : null;
      } else {
        final rows = _store.select(
          'SELECT name FROM runtime_profile WHERE id = ? AND runtime_kind = ?',
          [params.id, kind],
        );
        name = rows.isEmpty ? null : rows.single['name'] as String;
      }
      if (name == null) {
        throw RpcException(
          ErrorCode.invalidProfile,
          'There is no $kind runtime profile "${params.id}".',
        );
      }
      _store.execute(
        'INSERT INTO runtime_default VALUES (?, ?, ?) '
        'ON CONFLICT(runtime_kind) DO UPDATE SET '
        'profile_id = excluded.profile_id, profile_name = excluded.profile_name',
        [kind, params.id, name],
      );
    });
    _log.event('runtime-default', ids: {'profile': params.id});
    return const EmptyResult();
  }

  void _requireSupported(String kind) {
    if (!supportedRuntimeKinds.contains(kind)) {
      throw RpcException(
        ErrorCode.invalidProfile,
        'Unsupported runtime kind "$kind".',
        {'field': 'runtimeKind'},
      );
    }
  }

  bool _exists(String id) => _store.select(
    'SELECT 1 FROM runtime_profile WHERE id = ?',
    [id],
  ).isNotEmpty;
  RpcException _unknown(String id) => RpcException(
    ErrorCode.invalidProfile,
    'There is no runtime profile "$id".',
  );
  RpcException _readOnly() => RpcException(
    ErrorCode.readOnlyProfile,
    'Built-in runtime profiles are read-only; copy it with a new id to edit it.',
  );
}
