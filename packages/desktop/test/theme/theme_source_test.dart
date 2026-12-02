import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'support/theme_source.dart';

void main() {
  test(
    'Rejects raw styles through imports, nested widgets and style copies',
    () {
      const source = '''
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart' as m;
Widget screen() => m.Card(
  color: const ui.Color.fromARGB(255, 0, 0, 0),
  shadowColor: m.Colors.amber.shade900,
  shape: m.RoundedRectangleBorder(borderRadius: m.BorderRadius.circular(9)),
  child: m.Column(children: [
    m.Text('code', style: m.TextStyle(fontFamily: 'Courier', fontWeight: m.FontWeight.w400)),
    m.Text('body', style: text.copyWith(fontSize: 13)),
    const m.SizedBox(width: 14, child: content),
    m.SizedBox.square(dimension: 8),
    m.Padding(padding: m.EdgeInsets.only(left: 4), child: m.SizedBox(height: 8)),
    m.Wrap(spacing: compact ? 4 : 8),
    m.ConstrainedBox(constraints: m.BoxConstraints(maxWidth: 400), child: content),
  ]),
);
''';
      expect(
        findRawStyles(
          source,
          path: 'example.dart',
        ).map((hit) => (hit.line, hit.rule)),
        unorderedEquals([
          (4, 'colour'),
          (5, 'colour'),
          (6, 'radius'),
          (8, 'typography'),
          (8, 'typography'),
          (9, 'typography'),
          (10, 'size'),
          (11, 'size'),
          (12, 'spacing'),
          (12, 'size'),
          (13, 'spacing'),
          (14, 'size'),
        ]),
      );
    },
  );

  test('Named structural geometry sizes content, not gaps or padding', () {
    const source = '''
Widget screen() => Column(children: [
  SizedBox(width: LayoutGeometry.sidebar, child: content),
  ConstrainedBox(constraints: BoxConstraints(maxWidth: LayoutGeometry.sidebar), child: content),
  SizedBox(width: LayoutGeometry.sidebar),
  Padding(padding: EdgeInsets.all(LayoutGeometry.sidebar), child: content),
  SizedBox(height: tokens.spacing.sm),
  const SizedBox.shrink(),
  Padding(padding: EdgeInsets.zero, child: content),
  Positioned(left: 0, bottom: 0, child: content),
  Text('fontFamily: Courier, Color(0x00000000)'),
]);
int chunks(int n) => 64 + n * 2;
''';
    expect(
      findRawStyles(
        source,
        path: 'example.dart',
      ).map((hit) => (hit.line, hit.rule)),
      [(4, 'structural geometry'), (5, 'structural geometry')],
    );
  });

  test('The desktop and debug entry points take their styling from the theme', () {
    final lib = p.absolute('lib');
    final theme = p.join(lib, 'src', 'theme');
    final violations = <String>[];
    for (final entity in Directory(
      lib,
    ).listSync(recursive: true, followLinks: false)) {
      if (entity is! File ||
          p.extension(entity.path) != '.dart' ||
          p.isWithin(theme, entity.path)) {
        continue;
      }
      final path = p.relative(entity.path);
      for (final hit in findRawStyles(entity.readAsStringSync(), path: path)) {
        violations.add(
          '$path:${hit.line}:${hit.column}: take ${hit.rule} from semantic tokens',
        );
      }
    }
    expect(violations..sort(), isEmpty);
  });
}
