part of 'profile.dart';

const _codexFlags = [
  ManagedArgument._('-m', ManagedProfileField.model),
  ManagedArgument._('--model', ManagedProfileField.model),
  ManagedArgument._('-s', ManagedProfileField.permissions),
  ManagedArgument._('--sandbox', ManagedProfileField.permissions),
  ManagedArgument._('-a', ManagedProfileField.permissions),
  ManagedArgument._('--ask-for-approval', ManagedProfileField.permissions),
  ManagedArgument._(
    '--full-auto',
    ManagedProfileField.permissions,
    takesValue: false,
  ),
  ManagedArgument._(
    '--dangerously-bypass-approvals-and-sandbox',
    ManagedProfileField.permissions,
    takesValue: false,
  ),
];

const _codexConfigKeys = {
  'model': ManagedArgument._('-c model', ManagedProfileField.model),
  'model_reasoning_effort': ManagedArgument._(
    '-c model_reasoning_effort',
    ManagedProfileField.reasoningEffort,
  ),
  'sandbox_mode': ManagedArgument._(
    '-c sandbox_mode',
    ManagedProfileField.permissions,
  ),
  'approval_policy': ManagedArgument._(
    '-c approval_policy',
    ManagedProfileField.permissions,
  ),
  'approvals_reviewer': ManagedArgument._(
    '-c approvals_reviewer',
    ManagedProfileField.permissions,
  ),
  'sandbox_workspace_write': ManagedArgument._(
    '-c sandbox_workspace_write',
    ManagedProfileField.permissions,
  ),
};

Iterable<ManagedArgumentMatch> _matchCodexArguments(List<String> args) sync* {
  for (var index = 0; index < args.length; index++) {
    final token = args[index];
    final config = _argvSuffix(token, '-c') ?? _argvSuffix(token, '--config');
    if (config != null) {
      var end = index + 1;
      final value =
          (token == '-c' || token == '--config') &&
              end < args.length &&
              !args[end].startsWith('-')
          ? args[end++]
          : config;
      final argument = _codexConfigArgument(value);
      if (argument != null) {
        yield ManagedArgumentMatch._(argument, index, end, null);
      }
      index = end - 1;
      continue;
    }
    for (final argument in _codexFlags) {
      if (!_matchesFlag(token, argument.flag)) continue;
      final end =
          index +
          (argument.takesValue &&
                  token == argument.flag &&
                  index + 1 < args.length &&
                  !args[index + 1].startsWith('-')
              ? 2
              : 1);
      yield ManagedArgumentMatch._(argument, index, end, null);
      index = end - 1;
      break;
    }
  }
}

bool _matchesFlag(String token, String flag) =>
    token.startsWith(flag) &&
    (token.length == flag.length ||
        token.codeUnitAt(flag.length) == 0x3d ||
        !flag.startsWith('--'));

String? _argvSuffix(String token, String flag) {
  if (!_matchesFlag(token, flag)) return null;
  if (token.length == flag.length) return '';
  final equals = token.codeUnitAt(flag.length) == 0x3d;
  return token.substring(flag.length + (equals ? 1 : 0));
}

ManagedArgument? _codexConfigArgument(String input) {
  final root = _tomlKeyPart(input, 0);
  if (root == null) return null;
  final argument = _codexConfigKeys[root.$1];
  if (argument == null) return null;
  var end = _keySpace(input, root.$2);
  while (end < input.length && input.codeUnitAt(end) == 0x2e) {
    if (root.$1 != 'sandbox_workspace_write') return null;
    final part = _tomlKeyPart(input, end + 1);
    if (part == null) return null;
    end = _keySpace(input, part.$2);
  }
  return end < input.length && input.codeUnitAt(end) == 0x3d ? argument : null;
}

int _keySpace(String input, int at) {
  while (at < input.length &&
      (input.codeUnitAt(at) == 0x20 || input.codeUnitAt(at) == 0x09)) {
    at++;
  }
  return at;
}

// Read the assignment's key only. In particular, dots and equals inside a
// quoted key are literal, and a managed word in the value has no effect.
(String, int)? _tomlKeyPart(String input, int offset) {
  final start = _keySpace(input, offset);
  if (start == input.length) return null;
  final quote = input.codeUnitAt(start);
  if (quote == 0x27) {
    final end = input.indexOf("'", start + 1);
    return end == -1 ? null : (input.substring(start + 1, end), end + 1);
  }
  if (quote != 0x22) {
    var end = start;
    while (end < input.length && _bareKeyUnit(input.codeUnitAt(end))) {
      end++;
    }
    return end == start ? null : (input.substring(start, end), end);
  }
  final key = StringBuffer();
  var end = start + 1;
  while (end < input.length) {
    final unit = input.codeUnitAt(end++);
    if (unit == 0x22) return (key.toString(), end);
    if (unit < 0x20) return null;
    if (unit != 0x5c) {
      key.writeCharCode(unit);
      continue;
    }
    if (end == input.length) return null;
    final escaped = input.codeUnitAt(end++);
    if (escaped == 0x75 || escaped == 0x55) {
      final digits = escaped == 0x75 ? 4 : 8;
      if (end + digits > input.length) return null;
      final value = int.tryParse(input.substring(end, end + digits), radix: 16);
      if (value == null ||
          value < 0 ||
          value > 0x10ffff ||
          (value >= 0xd800 && value <= 0xdfff)) {
        return null;
      }
      key.writeCharCode(value);
      end += digits;
      continue;
    }
    final value = switch (escaped) {
      0x22 || 0x5c => escaped,
      0x62 => 0x08,
      0x74 => 0x09,
      0x6e => 0x0a,
      0x66 => 0x0c,
      0x72 => 0x0d,
      _ => null,
    };
    if (value == null) return null;
    key.writeCharCode(value);
  }
  return null;
}

bool _bareKeyUnit(int unit) => switch (unit) {
  >= 0x30 && <= 0x39 ||
  >= 0x41 && <= 0x5a ||
  >= 0x61 && <= 0x7a ||
  0x2d ||
  0x5f => true,
  _ => false,
};
