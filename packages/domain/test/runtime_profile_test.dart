import 'dart:convert';

import 'package:domain/domain.dart';
import 'package:test/test.dart';

RuntimeProfileDefinition profile({
  String id = 'user-1',
  String name = 'Claude Code',
  String runtimeKind = 'claude-code',
  String executable = 'node',
  List<String> args = const [],
  Map<String, String> env = const {},
}) => RuntimeProfileDefinition(
  id: id,
  name: name,
  runtimeKind: runtimeKind,
  executable: executable,
  args: args,
  env: env,
);

void main() {
  test('args and overrides round-trip without command parsing or cwd', () {
    final p = profile(
      args: ['', '--setting="a b"', r'c:\a b\c'],
      env: {'ANTHROPIC_LOG': 'debug'},
    );
    expect(p.validate(), isEmpty);
    final back = RuntimeProfileDefinition.fromJson(
      jsonDecode(jsonEncode(p.toJson())) as Map<String, Object?>,
    );
    expect(back.toJson(), p.toJson());
    expect(back.args, ['', '--setting="a b"', r'c:\a b\c']);
    expect(back.toJson(), isNot(contains('cwd')));
    expect(decodeProfileArgs(encodeProfileArgs(p.args)), p.args);
  });
  test('empty executable and env name with = are invalid', () {
    for (final executable in ['', '  ']) {
      expect(
        profile(executable: executable).validate().single.field,
        'executable',
      );
    }
    for (final name in ['', 'A=B']) {
      expect(profile(env: {name: 'x'}).validate().single.field, 'env');
    }
  });
  test('runtimeKind required', () {
    expect(profile(runtimeKind: '').validate().single.field, 'runtimeKind');
    expect(profile(runtimeKind: '  ').validate().single.field, 'runtimeKind');
    final json = profile().toJson()..remove('runtimeKind');
    expect(
      () => RuntimeProfileDefinition.fromJson(json),
      throwsA(isA<TypeError>()),
    );
  });
  test('runtimes: Invalid value refused', () {
    for (final model in [
      '',
      ' ',
      '-opus',
      '@opus',
      'op\nus',
      'op\u0085us',
      'é' * 129,
    ]) {
      final invalid = RuntimeProfileDefinition.fromJson({
        ...profile().toJson(),
        'model': model,
      });
      expect(
        invalid.validate().single.field,
        'model',
        reason: jsonEncode(model),
      );
    }
    for (final (field, value) in [
      ('reasoningEffort', 'extreme'),
      ('permissions', 'trusted'),
    ]) {
      expect(
        () => RuntimeProfileDefinition.fromJson({
          ...profile().toJson(),
          field: value,
        }),
        throwsA(
          isA<ArgumentError>().having((error) => error.name, 'field', field),
        ),
      );
    }
    final largest = RuntimeProfileDefinition.fromJson({
      ...profile().toJson(),
      'model': 'é' * 128,
    });
    expect(largest.validate(), isEmpty);
  });

  test(
    'explicit settings round-trip and unset settings leave the JSON alone',
    () {
      final original = profile().toJson();
      final explicit = {
        ...original,
        'model': 'opus',
        'reasoningEffort': 'xhigh',
        'permissions': 'acceptEdits',
      };
      final decoded = RuntimeProfileDefinition.fromJson(explicit);
      expect(decoded.model, 'opus');
      expect(decoded.reasoningEffort, ReasoningEffort.xhigh);
      expect(decoded.permissions, PermissionLevel.acceptEdits);
      expect(decoded.toJson(), explicit);
      expect(
        RuntimeProfileDefinition.fromJson({
          ...original,
          'model': null,
          'reasoningEffort': null,
          'permissions': null,
        }).toJson(),
        original,
      );
    },
  );

  test('runtimes: Flag without a value', () {
    for (final flag in ['--approval-mode', '--auto-approve']) {
      final issue = profile(
        runtimeKind: 'omp',
        args: ['--mode', 'rpc', flag],
      ).validate().single;
      expect(
        issue,
        isA<ManagedArgumentConflict>()
            .having((error) => error.flag, 'flag', flag)
            .having((error) => error.field, 'field', 'permissions'),
      );
    }
  });

  test(
    'negotiated Codex managed arguments match parsed keys and exact spans',
    () {
      final argv = [
        '-mattached',
        '-s=workspace-write',
        '--ask-for-approval',
        'never',
        '-c',
        r'"m\u006fdel" = "name"',
        '-custom',
        '--config',
        'sandbox_workspace_write . "network_access" = false',
        '-cmodel_reasoning_effort="high"',
        '--full-auto',
        '--dangerously-bypass-approvals-and-sandbox',
        '--config=approvals_reviewer="user"',
        '-c',
        '"model.other"=false',
        '-c',
        'features.hooks=false',
        '-c',
        'example.text="--model=not-an-argument"',
      ];
      expect(matchManagedArguments('codex', argv), isEmpty);
      final matches = matchManagedArguments(
        'codex',
        argv,
        codexSettings: true,
      ).toList();
      expect(matches.map((m) => argv.sublist(m.start, m.end)), [
        ['-mattached'],
        ['-s=workspace-write'],
        ['--ask-for-approval', 'never'],
        ['-c', r'"m\u006fdel" = "name"'],
        ['--config', 'sandbox_workspace_write . "network_access" = false'],
        ['-cmodel_reasoning_effort="high"'],
        ['--full-auto'],
        ['--dangerously-bypass-approvals-and-sandbox'],
        ['--config=approvals_reviewer="user"'],
      ]);
      expect(matches.map((m) => m.conversion), everyElement(isNull));
    },
  );

  test('managed argument spans leave unrelated argv in place', () {
    final matches = matchManagedArguments('omp', [
      '--thinking=high',
      'notes.md',
      '--approval-mode',
      'write',
      '--model',
      '--auto-approve',
      'another.md',
      '--thinking',
    ]);
    expect(
      matches.map(
        (match) =>
            (match.argument.flag, match.start, match.end, match.conversion),
      ),
      [
        ('--thinking', 0, 1, 'high'),
        ('--approval-mode', 2, 4, 'acceptEdits'),
        ('--model', 4, 5, null),
        ('--auto-approve', 5, 6, 'fullAccess'),
        ('--thinking', 7, 8, null),
      ],
    );
  });

  test('only lossless managed argument conversions are offered', () {
    expect(
      matchManagedArguments('omp', [
        '--approval-mode',
        'always-ask-cached',
        '--plan-yolo',
        '--model=provider/opus',
        '--model=@prompt',
        '--preset',
        'native',
        '--thinking=auto',
      ]).map((match) => match.conversion),
      [null, null, 'provider/opus', null, null, null],
    );
    expect(matchManagedArguments('claude-code', ['--model', 'opus']), isEmpty);
    expect(matchManagedArguments('codex', ['--model', 'opus']), isEmpty);
  });

  test('shared shell-profile bounds include runtimeKind in encoded size', () {
    expect(maxUserProfiles, 64);
    expect(profile(args: List.filled(256, 'a')).validate(), isEmpty);
    expect(profile(args: List.filled(257, 'a')).validate().first.field, 'args');
    expect(profile(args: ['é' * 2048]).validate(), isEmpty);
    expect(profile(args: ['é' * 2048 + 'a']).validate().first.field, 'args');
    Map<String, String> env(int n) => {for (var i = 0; i < n; i++) 'K$i': 'v'};
    expect(profile(env: env(128)).validate(), isEmpty);
    expect(profile(env: env(129)).validate().first.field, 'env');
    expect(profile(id: 'a' * 128, name: 'a' * 256).validate(), isEmpty);
    expect(profile(id: 'a' * 129).validate().first.field, 'id');
    expect(profile(name: 'a' * 257).validate().first.field, 'name');
    final overhead = utf8.encode(jsonEncode(profile().toJson())).length;
    final fits = profile(env: {'K': 'a' * (maxProfileBytes - overhead - 6)});
    expect(utf8.encode(jsonEncode(fits.toJson())).length, maxProfileBytes);
    expect(fits.validate(), isEmpty);
    expect(
      profile(env: {'K': '${fits.env['K']}a'}).validate().single.field,
      'profile',
    );
  });
  test('built-in identity is shared with shell profiles', () {
    expect(profile(id: 'builtin:claude-code').isBuiltin, isTrue);
    expect(profile().isBuiltin, isFalse);
  });
}
