import 'package:desktop/src/theme/kumiko_theme.dart';
import 'package:desktop/src/theme/windows_caption.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('test/windows_appearance');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  test(
    'Windows receives the selected caption and startup reports no error',
    () async {
      final calls = <MethodCall>[];
      final messages = <String>[];
      messenger.setMockMethodCallHandler(
        channel,
        (call) async => calls.add(call),
      );
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      await configureWindowsCaption(
        latticeTheme,
        channel: channel,
        log: messages.add,
      );
      expect(calls.single.method, 'applyCaption');
      expect(calls.single.arguments, {
        'dark': true,
        'background': latticeTheme.caption.background.toARGB32() & 0xFFFFFF,
        'foreground': latticeTheme.caption.foreground.toARGB32() & 0xFFFFFF,
      });
      expect(messages, isEmpty);
    },
  );

  test('Caption rejection and a missing handler report a diagnostic and finish startup', () async {
    final messages = <String>[];
    messenger.setMockMethodCallHandler(channel, (_) async {
      throw PlatformException(
        code: 'caption-attribute',
        message: 'DWM rejected caption appearance',
        details: {'attribute': 'DWMWA_CAPTION_COLOR', 'hresult': '0x80070057'},
      );
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await configureWindowsCaption(
      latticeTheme,
      channel: channel,
      log: messages.add,
    );
    expect(
      messages.single,
      allOf(contains('DWMWA_CAPTION_COLOR'), contains('0x80070057')),
    );

    messenger.setMockMethodCallHandler(channel, null);
    await configureWindowsCaption(
      latticeTheme,
      channel: channel,
      log: messages.add,
    );
    expect(messages, hasLength(2));
    expect(messages.last, contains('missing runner handler'));
    expect(messages.last, isNot(contains('HRESULT')));
  });
}
