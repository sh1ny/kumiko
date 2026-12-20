/// Pure argv shell and runtime profiles and shared validation (design D6, D11).
/// The host validates every save again with the same code.
library;

import 'dart:convert';

part 'codex_managed_arguments.dart';

/// Profiles a user may keep.
const int maxUserProfiles = 64;

/// UTF-8 size of a profile id and of its name. A terminal pane names the
/// profile it runs in its state (`{profileId, profileName}`), which is at
/// most 4 KiB (`maxTabStateBytes`); these keep it within that.
const int maxProfileIdBytes = 128;
const int maxProfileNameBytes = 256;

/// Arguments in one profile.
const int maxProfileArgs = 256;

/// UTF-8 size of one argument.
const int maxProfileArgBytes = 4096;

/// Environment overrides in one profile.
const int maxProfileEnv = 128;

/// UTF-8 size of one encoded profile (12 KiB): [maxUserProfiles] of them and
/// the detected shells fit in one `profile/list` result, which as a control
/// message is at most 1 MiB.
const int maxProfileBytes = 12 * 1024;

/// Id prefix of detected, in-memory profiles.
const String builtinProfilePrefix = 'builtin:';

bool isBuiltinProfileId(String id) => id.startsWith(builtinProfilePrefix);

/// One reason a profile is invalid: the [field] it concerns and a message
/// fit to show the user.
class ProfileIssue {
  const ProfileIssue(this.field, this.message);

  final String field;
  final String message;

  @override
  String toString() => '$field: $message';
}

/// An argv launch description: separate arguments, never a command string.
class ProfileDefinition {
  const ProfileDefinition({
    required this.id,
    required this.name,
    required this.executable,
    this.args = const [],
    this.cwd,
    this.env = const {},
  });

  factory ProfileDefinition.fromJson(Map<String, Object?> json) {
    final args = json['args'];
    final env = json['env'];
    return ProfileDefinition(
      id: json['id']! as String,
      name: json['name']! as String,
      executable: json['executable']! as String,
      args: args == null
          ? const []
          : [for (final a in args as List) a as String],
      cwd: json['cwd'] as String?,
      env: env == null
          ? const {}
          : {
              for (final e in (env as Map).entries)
                e.key as String: e.value as String,
            },
    );
  }

  final String id;
  final String name;
  final String executable;
  final List<String> args;
  final String? cwd;
  final Map<String, String> env;

  bool get isBuiltin => isBuiltinProfileId(id);

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'executable': executable,
    'args': args,
    if (cwd != null) 'cwd': cwd,
    'env': env,
  };

  /// Every reason this profile cannot be saved; empty when it is valid.
  List<ProfileIssue> validate() {
    final issues = _validateProfileFields(
      id: id,
      name: name,
      executable: executable,
      args: args,
      env: env,
    );
    if (issues.isEmpty) _validateProfileSize(issues, toJson());
    return issues;
  }
}

/// Reasoning effort a profile can ask the runtime to apply.
enum ReasoningEffort { low, medium, high, xhigh }

/// Permissions levels in order from strictest to least strict.
enum PermissionLevel {
  ask('Ask'),
  acceptEdits('Accept edits'),
  approveForMe('Approve for me'),
  fullAccess('Full access');

  const PermissionLevel(this.label);

  final String label;
}

/// The level this runtime can apply, or null when its own config decides.
PermissionLevel? runtimePermissionLevel(
  String kind,
  PermissionLevel requested, {
  bool codexSettings = false,
}) => switch (kind) {
  'claude-code' => requested,
  'codex' when codexSettings => requested,
  'omp' =>
    requested == PermissionLevel.approveForMe
        ? PermissionLevel.acceptEdits
        : requested,
  _ => null,
};

/// Fields whose values Kumiko applies independently of the profile arguments.
enum ManagedProfileField {
  model('Model'),
  reasoningEffort('Reasoning effort'),
  permissions('Permissions');

  const ManagedProfileField(this.label);

  final String label;
}

/// A runtime flag that controls a managed profile field.
class ManagedArgument {
  const ManagedArgument._(
    this.flag,
    this.field, {
    this.takesValue = true,
    this._conversion,
  });

  final String flag;
  final ManagedProfileField field;
  final bool takesValue;
  final String? Function(String? value)? _conversion;
}

/// A managed argument and its half-open span in the original argv.
class ManagedArgumentMatch {
  const ManagedArgumentMatch._(
    this.argument,
    this.start,
    this.end,
    this.conversion,
  );

  final ManagedArgument argument;
  final int start;
  final int end;

  /// The equivalent field value, or `null` when conversion would lose meaning.
  final String? conversion;
}

/// A profile argument would set a field that Kumiko already manages.
class ManagedArgumentConflict extends ProfileIssue {
  ManagedArgumentConflict(ManagedArgument argument)
    : flag = argument.flag,
      super(
        argument.field.name,
        '${argument.flag} sets ${argument.field.label}. Set it in the profile field instead.',
      );

  static const code = 'runtime-argument-conflict';

  final String flag;

  Map<String, Object?> get data => {'flag': flag, 'field': field};
}

const _ompManagedArguments = [
  ManagedArgument._(
    '--approval-mode',
    ManagedProfileField.permissions,
    // These are the only native approval modes with an equivalent level.
    conversion: _ompPermissions,
  ),
  ManagedArgument._(
    '--auto-approve',
    ManagedProfileField.permissions,
    takesValue: false,
    conversion: _fullAccess,
  ),
  ManagedArgument._(
    '--plan-yolo',
    ManagedProfileField.permissions,
    takesValue: false,
  ),
  ManagedArgument._(
    '--model',
    ManagedProfileField.model,
    conversion: _modelConversion,
  ),
  ManagedArgument._('--provider', ManagedProfileField.model),
  ManagedArgument._('--preset', ManagedProfileField.model),
  ManagedArgument._(
    '--thinking',
    ManagedProfileField.reasoningEffort,
    conversion: _effortConversion,
  ),
];

/// Lists the flags that own a managed field for the given runtime kind.
///
/// This is the single list of managed flags, their argument spans and lossless
/// conversions. Update it for new runtime kinds, versions or aliases before
/// applying settings for them (C2).
List<ManagedArgument> managedArguments(String kind) =>
    kind == 'omp' ? _ompManagedArguments : const [];

/// Finds managed flags in argv without consuming unrelated tokens.
///
/// Only the bare spelling of a flag that takes a value consumes the following
/// token, and only if the token does not begin with `-`.
Iterable<ManagedArgumentMatch> matchManagedArguments(
  String kind,
  List<String> args, {
  bool codexSettings = false,
}) sync* {
  if (kind == 'codex' && codexSettings) {
    yield* _matchCodexArguments(args);
    return;
  }
  final managed = managedArguments(kind);
  if (managed.isEmpty) return;
  for (var i = 0; i < args.length; i++) {
    final token = args[i];
    for (final argument in managed) {
      final length = argument.flag.length;
      if (!token.startsWith(argument.flag)) continue;
      final bare = token.length == length;
      if (!bare && token.codeUnitAt(length) != 0x3d) continue;
      var end = i + 1;
      String? value;
      if (argument.takesValue) {
        if (!bare) {
          value = token.substring(length + 1);
        } else if (end < args.length && !args[end].startsWith('-')) {
          value = args[end++];
        }
      }
      final conversion = (argument.takesValue || bare)
          ? argument._conversion?.call(value)
          : null;
      yield ManagedArgumentMatch._(argument, i, end, conversion);
      i = end - 1;
      break;
    }
  }
}

String? _ompPermissions(String? value) => switch (value) {
  'always-ask' => PermissionLevel.ask.name,
  'write' => PermissionLevel.acceptEdits.name,
  'yolo' => PermissionLevel.fullAccess.name,
  _ => null,
};

String _fullAccess(String? _) => PermissionLevel.fullAccess.name;

String? _modelConversion(String? value) =>
    value != null && isValidRuntimeModel(value) ? value : null;

String? _effortConversion(String? value) {
  for (final effort in ReasoningEffort.values) {
    if (effort.name == value) return value;
  }
  return null;
}

T? _optionalEnum<T extends Enum>(List<T> values, Object? value, String field) {
  if (value == null) return null;
  for (final entry in values) {
    if (entry.name == value) return entry;
  }
  throw ArgumentError.value(value, field, 'Unknown value');
}

/// Maximum UTF-8 byte length of a model selector.
const int maxRuntimeModelBytes = 256;

final _modelControls = RegExp(r'[\x00-\x1f\x7f-\x9f]');

/// Whether a model selector fits the field and can be passed as an argv value.
bool isValidRuntimeModel(String model) =>
    model.length <= maxRuntimeModelBytes &&
    !model.startsWith('-') &&
    !model.startsWith('@') &&
    !_modelControls.hasMatch(model) &&
    model.trim().isNotEmpty &&
    utf8.encode(model).length <= maxRuntimeModelBytes;

/// An adapter launch description. Arguments are never command text; the
/// working directory belongs to the session target, not the runtime profile.
class RuntimeProfileDefinition {
  const RuntimeProfileDefinition({
    required this.id,
    required this.name,
    required this.runtimeKind,
    required this.executable,
    this.args = const [],
    this.env = const {},
    this.model,
    this.reasoningEffort,
    this.permissions,
  });

  factory RuntimeProfileDefinition.fromJson(Map<String, Object?> json) =>
      RuntimeProfileDefinition(
        id: json['id']! as String,
        name: json['name']! as String,
        runtimeKind: json['runtimeKind']! as String,
        executable: json['executable']! as String,
        args: [
          for (final arg in (json['args'] as List? ?? const [])) arg as String,
        ],
        env: {
          for (final entry in (json['env'] as Map? ?? const {}).entries)
            entry.key as String: entry.value as String,
        },
        model: json['model'] as String?,
        reasoningEffort: _optionalEnum(
          ReasoningEffort.values,
          json['reasoningEffort'],
          'reasoningEffort',
        ),
        permissions: _optionalEnum(
          PermissionLevel.values,
          json['permissions'],
          'permissions',
        ),
      );

  final String id;
  final String name;
  final String runtimeKind;
  final String executable;
  final List<String> args;
  final Map<String, String> env;
  final String? model;
  final ReasoningEffort? reasoningEffort;
  final PermissionLevel? permissions;
  bool get isBuiltin => isBuiltinProfileId(id);

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'runtimeKind': runtimeKind,
    'executable': executable,
    'args': args,
    'env': env,
    if (model != null) 'model': model,
    if (reasoningEffort != null) 'reasoningEffort': reasoningEffort!.name,
    if (permissions != null) 'permissions': permissions!.name,
  };

  List<ProfileIssue> validate({bool codexSettings = false}) {
    final issues = _validateProfileFields(
      id: id,
      name: name,
      executable: executable,
      args: args,
      env: env,
    );
    if (runtimeKind.trim().isEmpty) {
      issues.add(
        const ProfileIssue('runtimeKind', 'The runtime kind is required.'),
      );
    }
    final value = model;
    if (value != null && !isValidRuntimeModel(value)) {
      issues.add(
        const ProfileIssue(
          'model',
          'Model must be nonblank, at most $maxRuntimeModelBytes bytes, and must '
              'not contain control characters or start with "-" or "@".',
        ),
      );
    }
    for (final match in matchManagedArguments(
      runtimeKind,
      args,
      codexSettings: codexSettings,
    )) {
      issues.add(ManagedArgumentConflict(match.argument));
      break;
    }
    if (issues.isEmpty) _validateProfileSize(issues, toJson());
    return issues;
  }
}

List<ProfileIssue> _validateProfileFields({
  required String id,
  required String name,
  required String executable,
  required List<String> args,
  required Map<String, String> env,
}) {
  final issues = <ProfileIssue>[];
  if (id.isEmpty) {
    issues.add(const ProfileIssue('id', 'The id is required.'));
  } else if (utf8.encode(id).length > maxProfileIdBytes) {
    issues.add(
      const ProfileIssue(
        'id',
        'The id is longer than $maxProfileIdBytes bytes.',
      ),
    );
  }
  if (name.trim().isEmpty) {
    issues.add(const ProfileIssue('name', 'The name is required.'));
  } else if (utf8.encode(name).length > maxProfileNameBytes) {
    issues.add(
      const ProfileIssue(
        'name',
        'The name is longer than $maxProfileNameBytes bytes.',
      ),
    );
  }
  if (executable.trim().isEmpty) {
    issues.add(const ProfileIssue('executable', 'The executable is required.'));
  }
  if (args.length > maxProfileArgs) {
    issues.add(
      const ProfileIssue(
        'args',
        'At most $maxProfileArgs arguments are allowed.',
      ),
    );
  }
  for (var i = 0; i < args.length; i++) {
    if (utf8.encode(args[i]).length > maxProfileArgBytes) {
      issues.add(
        ProfileIssue(
          'args',
          'Argument ${i + 1} is longer than $maxProfileArgBytes bytes.',
        ),
      );
      break;
    }
  }
  if (env.length > maxProfileEnv) {
    issues.add(
      const ProfileIssue(
        'env',
        'At most $maxProfileEnv environment entries are allowed.',
      ),
    );
  }
  for (final name in env.keys) {
    if (name.isEmpty || name.contains('=')) {
      issues.add(
        ProfileIssue(
          'env',
          'The environment variable name "$name" is invalid: it must not '
              'be empty or contain "=".',
        ),
      );
    }
  }
  return issues;
}

void _validateProfileSize(
  List<ProfileIssue> issues,
  Map<String, Object?> json,
) {
  if (utf8.encode(jsonEncode(json)).length > maxProfileBytes) {
    issues.add(
      const ProfileIssue('profile', 'A profile may be at most 12 KiB.'),
    );
  }
}

/// The stored form of an argument list: a JSON array of strings.
String encodeProfileArgs(List<String> args) => jsonEncode(args);

List<String> decodeProfileArgs(String stored) => [
  for (final a in jsonDecode(stored) as List) a as String,
];
