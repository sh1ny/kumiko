import 'dart:convert';

import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

const _required = <String, Set<int>>{
  'Inter': {400, 500, 600, 700},
  'JetBrains Mono': {400, 600},
  'Shippori Mincho': {600, 700},
};

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Packaged families render with their declared static weights', (
    tester,
  ) async {
    final manifest = (jsonDecode(
      await rootBundle.loadString('FontManifest.json'),
    ) as List<Object?>).cast<Map<String, Object?>>();
    final fonts = <String, List<Object?>>{
      for (final entry in manifest)
        entry['family']! as String: entry['fonts']! as List<Object?>,
    };
    var size = 0;
    for (final entry in _required.entries) {
      final declared = fonts[entry.key];
      expect(declared, isNotNull, reason: 'missing ${entry.key} font family');
      final faces = <int, String>{
        for (final face in declared!.cast<Map<String, Object?>>())
          (face['weight'] as int? ?? 400): face['asset']! as String,
      };
      expect(faces.keys, unorderedEquals(entry.value), reason: entry.key);
      for (final face in faces.entries) {
        final bytes = await rootBundle.load(face.value);
        size += bytes.lengthInBytes;
        final alias = 'Kumiko font probe ${entry.key} ${face.key}';
        await (FontLoader(alias)..addFont(Future.value(bytes))).load();
        final weight = FontWeight.values[face.key ~/ 100 - 1];
        final measured = _advances(entry.key, weight);
        expect(
          measured,
          _advances(alias, weight),
          reason: '${entry.key} $weight',
        );
        expect(
          measured,
          isNot(_advances('Unregistered Kumiko probe font', weight)),
        );
      }
    }
    expect(size, lessThanOrEqualTo(20 * 1024 * 1024));
  });
}

List<double> _advances(String family, FontWeight weight) => [
  for (final sample in ['Kumiko Lattice', 'Wiii !% 01'])
    _measure(sample, family, weight),
];

double _measure(String sample, String family, FontWeight weight) {
  final painter = TextPainter(
    text: TextSpan(
      text: sample,
      style: TextStyle(fontFamily: family, fontWeight: weight, fontSize: 24),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}
