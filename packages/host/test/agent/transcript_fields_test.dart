import 'dart:collection';
import 'dart:convert';

import 'package:host/src/agent/tool_secret_redaction.dart';
import 'package:host/src/agent/transcript_fields.dart';
import 'package:host_protocol/host_protocol.dart';
import 'package:test/test.dart';

/// A native argument object that counts how many of its entries were read.
class _CountingMap extends MapBase<String, Object?> {
  _CountingMap(this._inner);
  final Map<String, Object?> _inner;
  int visited = 0;

  @override
  Object? operator [](Object? key) => _inner[key];
  @override
  void operator []=(String key, Object? value) => _inner[key] = value;
  @override
  void clear() => _inner.clear();
  @override
  Iterable<String> get keys => _inner.keys;
  @override
  Object? remove(Object? key) => _inner.remove(key);
  @override
  Iterable<MapEntry<String, Object?>> get entries sync* {
    for (final entry in _inner.entries) {
      visited++;
      yield entry;
    }
  }
}

String _same(String text) => text;

AgentEvent _finish(
  AgentEvent event, {
  String Function(String) redact = _same,
}) => finishToolEvent(event, redact: redact)!;

void main() {
  test('a list input becomes one entry named input', () {
    final input = convertToolInput(['a', 'b']);
    expect(
      [for (final e in input.entries) (e.name, e.value)],
      [('input', '["a","b"]')],
    );
    expect(input.clipped, isFalse);
  });

  test('object values become a bounded JSON-text prefix marked clipped', () {
    final input = convertToolInput({
      'small': {'k': 1},
      'big': {'text': 'x' * 5000},
    });
    expect(input.entries.first.value, '{"k":1}');
    expect(input.entries.last.value, startsWith('{"text":"xxx'));
    expect(input.clipped, isTrue);
    final event = _finish(
      AgentEvent.tool(toolCallId: 't').withFields(input.fields),
    );
    final big = event.input!.last.value;
    expect(big, startsWith('{"text":"xxx'));
    expect(jsonStringContentBytes(big), lessThanOrEqualTo(1024));
    expect(event.inputClipped, isTrue);
  });

  test('OMP subject is read from the late path argument', () {
    final args = {
      for (var i = 0; i < 9; i++) 'arg$i': 'v' * 1024,
      'path': 'lib/late.dart',
    };
    final fields = ompToolFields('read', args);
    final event = _finish(
      AgentEvent.tool(toolCallId: 'omp-1', title: 'read').withFields(fields),
    );
    expect(event.subject, 'lib/late.dart');
    expect(event.category, AgentToolCategory.read);
    expect(event.inputClipped, isTrue);
    expect(
      utf8.encode(jsonEncode(event.toJson()['input'])).length,
      lessThanOrEqualTo(maxAgentToolInputBytes),
    );
  });

  test('OMP names the argument its subject came from', () {
    final event = _finish(
      AgentEvent.tool(toolCallId: 'omp-3', title: 'write').withFields(
        ompToolFields('write', {'path': 'omp-readme.txt', 'content': 'x'}),
      ),
    );
    expect(event.subject, 'omp-readme.txt');
    expect(event.subjectInput, 'path');
    final bash = ompToolFields('bash', {'command': 'ls', 'cwd': '/repo'});
    expect(bash['subjectInput'], 'command');
  });

  test('every subject argument the host names is one receivers accept', () {
    for (final (tool, argument) in [
      ('read', 'path'),
      ('edit', 'path'),
      ('write', 'path'),
      ('bash', 'command'),
      ('grep', 'pattern'),
      ('glob', 'path'),
      ('web_search', 'query'),
      ('task', 'task'),
    ]) {
      final named = ompToolFields(tool, {argument: 'x'})['subjectInput'];
      expect(named, argument, reason: tool);
      expect(agentSubjectInputNames, contains(named), reason: tool);
    }
    final codex = codexItemFields('commandExecution', {'command': 'ls'});
    expect(agentSubjectInputNames, contains(codex!['subjectInput']));
  });

  test('OMP names no subject argument without a subject', () {
    expect(ompToolFields('read', {'offset': 3})['subjectInput'], isNull);
    expect(ompToolFields('todo_write', {'path': 'a'})['subjectInput'], isNull);
    final elided = ompToolFields('read', {
      'path': 'lib/a…[40 chars elided for RPC frame]',
    });
    expect(elided['subject'], isNull);
    expect(elided['subjectInput'], isNull);
  });

  test('Codex names command for a command execution only', () {
    final run = codexItemFields('commandExecution', {
      'command': 'mise run test',
      'cwd': 'mise run test',
      'status': 'inProgress',
    })!;
    expect(run['subjectInput'], 'command');
    final change = codexItemFields('fileChange', {
      'changes': [
        {'path': 'lib/a.dart', 'kind': 'update', 'diff': '+x'},
      ],
    })!;
    expect(change['subjectInput'], isNull);
    final mcp = codexItemFields('mcpToolCall', {
      'server': 's',
      'tool': 't',
      'arguments': {'path': 'x'},
    });
    expect(mcp?['subjectInput'], isNull);
  });

  test('Claude names no subject entry even when one equals the subject', () {
    final fields = acpToolFields({
      'toolCallId': 'c',
      'kind': 'edit',
      'locations': [
        {'path': 'lib/a.dart'},
      ],
      'rawInput': {'file_path': 'lib/a.dart', 'old_string': 'lib/a.dart'},
    }, first: true);
    expect(fields['subject'], 'lib/a.dart');
    expect(fields.containsKey('subjectInput'), isFalse);
  });

  test('conversion inspects at most 256 entries and keeps the subject', () {
    final args = _CountingMap({
      for (var i = 0; i < 300; i++) '${'n' * 70}$i': 'value',
      'path': 'lib/kept.dart',
    });
    final fields = ompToolFields('read', args);
    expect(args.visited, 256);
    final event = _finish(
      AgentEvent.tool(toolCallId: 'omp-2', title: 'read').withFields(fields),
    );
    expect(event.input, isEmpty);
    expect(event.inputClipped, isTrue);
    expect(event.subject, 'lib/kept.dart');
  });

  test('all entries dropped gives an empty clipped input', () {
    final input = convertToolInput({'a' * 65: '1', 'b' * 90: '2'});
    final event = _finish(
      AgentEvent.tool(toolCallId: 't').withFields(input.fields),
    );
    expect(event.toJson()['input'], isEmpty);
    expect(event.inputClipped, isTrue);
  });

  test('10 KiB multibyte value clamps to 1 KiB at a boundary', () {
    final value = '猫' * (10 * 1024 ~/ 3);
    final event = _finish(
      AgentEvent.tool(toolCallId: 't')
          .withFields(convertToolInput({'text': value}).fields),
    );
    final kept = event.input!.single.value;
    expect(utf8.encode(kept).length, lessThanOrEqualTo(1024));
    expect(utf8.encode(kept).length, greaterThan(1020));
    expect(value, startsWith(kept));
    expect(event.inputClipped, isTrue);
  });

  test('200-byte name is dropped with inputClipped', () {
    final event = _finish(
      AgentEvent.tool(toolCallId: 't').withFields(
        convertToolInput({'x' * 200: 'gone', 'path': 'kept'}).fields,
      ),
    );
    expect([for (final e in event.input!) e.name], ['path']);
    expect(event.inputClipped, isTrue);
  });

  test('escaped 20 KiB title clamps to 4 KiB encoded', () {
    final event = _finish(
      AgentEvent.tool(toolCallId: 't', title: '\u0001' * (20 * 1024 ~/ 6)),
    );
    expect(
      jsonStringContentBytes(event.title!),
      lessThanOrEqualTo(maxAgentToolTitleBytes),
    );
    expect(jsonStringContentBytes(event.title!), greaterThan(4090));
  });

  test('64 long locations keep 32 KiB and set locationsTruncated', () {
    final event = _finish(
      AgentEvent.tool(
        toolCallId: 't',
        locations: [
          for (var i = 0; i < 64; i++) {'path': '$i${'p' * 4096}'},
        ],
      ),
    );
    expect(event.locations, isNotEmpty);
    expect(event.locations.length, lessThan(64));
    expect(
      utf8.encode(jsonEncode(event.toJson()['locations'])).length,
      lessThanOrEqualTo(maxAgentLocationsBytes),
    );
    expect(event.toJson()['locationsTruncated'], isTrue);
  });

  test('diff counts cover every line of a 900-line text pair', () {
    final old = [for (var i = 0; i < 900; i++) 'old $i'].join('\n');
    final next = [for (var i = 0; i < 900; i++) 'new $i ${'w' * 80}']
        .join('\n');
    final counts = diffFields([
      {'type': 'diff', 'path': 'lib/a.dart', 'oldText': old, 'newText': next},
    ]);
    expect(counts['linesAdded'], 900);
    expect(counts['linesRemoved'], 900);
    expect(counts['diffFormat'], 'texts');
  });

  test('new file lines starting with plus or minus count as added texts', () {
    final counts = diffFields([
      {'type': 'diff', 'path': 'lib/n.dart', 'newText': '+a\n-b\n-c\n'},
    ]);
    expect(counts['linesAdded'], 3);
    expect(counts['linesRemoved'], 0);
    expect(counts['diffFormat'], 'texts');
  });

  test('one replaced line counts one added and one removed', () {
    final counts = diffFields([
      {
        'type': 'diff',
        'path': 'lib/a.dart',
        'oldText': 'a\nb\r\nc',
        'newText': 'a\nX\r\nc',
      },
    ]);
    expect(counts['linesAdded'], 1);
    expect(counts['linesRemoved'], 1);
  });

  test('only LF breaks a line, as on the desktop', () {
    // A bare CR is text: each side is one line, and the line changed.
    expect(textDiffCounts('keep\rold\rend', 'keep\rnew\rend'), (
      added: 1,
      removed: 1,
    ));
    // CRLF is one break, and a final newline starts no line.
    expect(textDiffCounts('a\r\nb\r\n', 'a\nc\n'), (added: 1, removed: 1));
    expect(lineCount('a\r\nb'), 2);
    // A final CR ends no line: it is the unterminated line's text.
    expect(textDiffCounts('abc', 'abc\r'), (added: 1, removed: 1));
    expect(lineCount('a\r'), 1);
    expect(lineCount(''), 0);
    expect(lineCount('\n'), 1);
  });

  test('line counts match a split of every short text', () {
    // The rule written plainly: split on LF, drop the CR of a CRLF, and the
    // part after a final LF is no line.
    List<String> split(String text) {
      if (text.isEmpty) return const [];
      final parts = text.split('\n');
      final last = parts.removeLast();
      return [
        for (final p in parts)
          p.endsWith('\r') ? p.substring(0, p.length - 1) : p,
        if (last.isNotEmpty) last,
      ];
    }

    ({int added, int removed}) diff(String old, String next) {
      final a = split(old), b = split(next);
      var head = 0;
      while (head < a.length && head < b.length && a[head] == b[head]) {
        head++;
      }
      var tail = 0;
      while (tail < a.length - head &&
          tail < b.length - head &&
          a[a.length - 1 - tail] == b[b.length - 1 - tail]) {
        tail++;
      }
      return (added: b.length - head - tail, removed: a.length - head - tail);
    }

    final texts = <String>[''];
    for (var length = 1; length <= 4; length++) {
      for (final text in texts.where((t) => t.length == length - 1).toList()) {
        for (final c in const ['a', 'b', '\r', '\n']) {
          texts.add(text + c);
        }
      }
    }
    for (final old in texts) {
      expect(lineCount(old), split(old).length, reason: jsonEncode(old));
      for (final next in texts) {
        expect(
          textDiffCounts(old, next),
          diff(old, next),
          reason: '${jsonEncode(old)} -> ${jsonEncode(next)}',
        );
      }
    }
  });

  test('text items join without invented blank lines', () {
    expect(joinTextItems(['first\n', 'second\n']), 'first\nsecond\n');
    expect(joinTextItems(['first', 'second']), 'first\nsecond');
    expect(joinTextItems(['first', '', 'second']), 'first\nsecond');
    expect(joinTextItems(['first\n']), 'first\n');
  });

  test('a diff without new text gets no counts', () {
    expect(
      diffFields([
        {'type': 'diff', 'path': 'lib/a.dart', 'oldText': 'a'},
      ]),
      isEmpty,
    );
  });

  test('unified diff counts lines outside headers', () {
    expect(
      unifiedDiffCounts('--- a/x\n+++ b/x\n@@ -1,2 +1,3 @@\n a\n-b\n+c\n+d\n'),
      (added: 2, removed: 1),
    );
    expect(unifiedDiffCounts('+x'), (added: 1, removed: 0));
  });

  test('unified diff counts follow each hunk header across files', () {
    const diff =
        '--- a/x\n+++ b/x\n@@ -1,2 +1,2 @@\n----old\n+++new\n same\n'
        '--- a/y\n+++ b/y\n@@ -1 +1 @@\n-y\n+z\n'
        '\\ No newline at end of file\n';
    // The changed lines that start with --- and +++ count; the second file's
    // headers do not.
    expect(unifiedDiffCounts(diff), (added: 2, removed: 2));
  });

  test('lines after an unreadable or huge hunk header are not counted', () {
    expect(unifiedDiffCounts('@@ bad @@\n+a\n-b\n'), (added: 0, removed: 0));
    expect(unifiedDiffCounts('@@ -1,1 +1,99999999999 @@\n+a\n-b\n'), (
      added: 0,
      removed: 0,
    ));
  });

  test('value clipped inside a secret keeps no protected fragment', () {
    const secret = 'kumiko-run-secret-0123456789';
    final value = '${'a' * 1015}$secret tail';
    String redact(String text) => redactToolSecrets(text, const [secret]);
    final event = _finish(
      AgentEvent.tool(toolCallId: 't')
          .withFields(convertToolInput({'token': value, secret: 'x'}).fields),
      redact: redact,
    );
    final wire = jsonEncode(event.toJson());
    for (var length = 4; length <= secret.length; length++) {
      expect(
        wire,
        isNot(contains(secret.substring(0, length))),
        reason: '$length',
      );
    }
    expect(event.inputClipped, isTrue);
  });

  test('exactly 256 dropped entries still mark the input clipped', () {
    final input = convertToolInput({
      for (var i = 0; i < maxInspectedInputEntries; i++) '${'n' * 300}$i': 'v',
    });
    expect(input.entries, isEmpty);
    expect(input.clipped, isTrue);
    final event = _finish(
      AgentEvent.tool(toolCallId: 't').withFields(input.fields),
    );
    expect(event.toJson()['input'], isEmpty);
    expect(event.inputClipped, isTrue);
  });

  test('a full input builds no further value and reads no further entry', () {
    // Each entry encodes as {"name":"a","value":"..."}: 23 bytes plus the
    // value. Three 1 KiB values and a 927-byte one fill 4 KiB exactly.
    final args = _CountingMap({
      'a': 'x' * 1024,
      'b': 'x' * 1024,
      'c': 'x' * 1024,
      'd': 'x' * 927,
      'e': 'x' * 10,
      'f': 'x' * 10,
      'g': 'x' * 10,
    });
    var valuesBuilt = 0;
    final input = convertToolInput(
      args,
      redact: (text) {
        if (text.startsWith('x')) valuesBuilt++;
        return text;
      },
    );
    expect([for (final e in input.entries) e.name], ['a', 'b', 'c', 'd']);
    expect(input.clipped, isTrue);
    expect(
      utf8.encode(jsonEncode(input.fields['input'])).length,
      maxAgentToolInputBytes,
    );
    // e cannot fit even with an empty value: its value is never built, and
    // f and g are never read.
    expect(valuesBuilt, 4);
    expect(args.visited, 5);
  });

  test('rejected long names leave room for a later short entry', () {
    final input = convertToolInput({
      for (var i = 0; i < 4; i++) '${'n' * 70}$i': 'v' * 4096,
      'path': 'lib/kept.dart',
    });
    expect(
      [for (final e in input.entries) (e.name, e.value)],
      [('path', 'lib/kept.dart')],
    );
    expect(input.clipped, isTrue);
    final event = _finish(
      AgentEvent.tool(toolCallId: 't').withFields(input.fields),
    );
    expect(event.input!.single.name, 'path');
    expect(event.inputClipped, isTrue);
  });

  test('bounds apply to redacted text, so a secret does not cost space', () {
    final secret = 'kumiko-run-secret-${'s' * 200}';
    String redact(String text) => redactToolSecrets(text, [secret]);
    final value = '${'a' * 1000}$secret';
    final name = 'p$secret';
    final event = _finish(
      AgentEvent.tool(toolCallId: 't').withFields(
        ompToolFields('bash', {name: value, 'command': value}, redact: redact),
      ),
      redact: redact,
    );
    expect(event.input!.first.name, 'p<redacted>');
    expect(event.input!.first.value, '${'a' * 1000}<redacted>');
    expect(event.inputClipped, isFalse);
    expect(event.subject, '${'a' * 1000}<redacted>');
  });

  test('redaction covers names, values, serialized keys, subject and verb', () {
    const secret = 'S3CRET-VALUE-XYZ';
    String redact(String text) => redactToolSecrets(text, const [secret]);
    final event = _finish(
      AgentEvent.tool(toolCallId: secret).withFields({
        ...convertToolInput({
          secret: 'v',
          'nested': {secret: 1},
          'command': 'echo $secret',
        }).fields,
        'subject': 'echo $secret',
        'verb': 'tool-$secret',
      }),
      redact: redact,
    );
    final json = event.toJson()..remove('toolCallId');
    expect(jsonEncode(json), isNot(contains(secret)));
    expect(event.toolCallId, secret);
  });
}
