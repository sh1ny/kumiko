import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'kumiko_theme.dart';

const _runner = MethodChannel('kumiko/windows_appearance');

/// Sets the native caption before the first frame; an unsupported runner does
/// not prevent the themed client from opening.
Future<void> configureWindowsCaption(
  KumikoTheme theme, {
  MethodChannel channel = _runner,
  void Function(String)? log,
}) async {
  final caption = theme.caption;
  try {
    await channel.invokeMethod<void>('applyCaption', {
      'dark': theme.brightness == Brightness.dark,
      'background': caption.background.toARGB32() & 0xFFFFFF,
      'foreground': caption.foreground.toARGB32() & 0xFFFFFF,
    });
  } on PlatformException catch (error) {
    (log ?? debugPrint)(
      'Windows caption: ${error.message ?? error.code}'
      '${error.details == null ? '' : ' (${error.details})'}',
    );
  } on MissingPluginException {
    (log ?? debugPrint)('Windows caption: missing runner handler');
  }
}
