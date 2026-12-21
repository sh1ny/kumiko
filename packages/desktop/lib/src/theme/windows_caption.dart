import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'kumiko_theme.dart';

const settingsWindowButtonWidth = 48.0;
const settingsWindowButtonsWidth = 3 * settingsWindowButtonWidth;
const settingsCaptionHeight = 32.0;
const settingsCaptionMenuWidth = 32.0;
const settingsCaptionGearWidth = 40.0;
const settingsCaptionGearVisualWidth = 28.0;
const settingsCaptionGearVisualHeight = 24.0;
const settingsCaptionGlyphSize = 14.0;
const settingsSectionRowHeight = 30.0;
const settingsSectionListInset = 8.0;
const settingsInlineButtonHeight = 24.0;
const settingsInlineButtonMinimumSize = Size(0, settingsInlineButtonHeight);
const settingsSectionMinimumSize = Size(0, settingsSectionRowHeight);
const settingsInlineButtonInset = 9.0;
const settingsFooterInset = 12.0;
const settingsFooterGap = 18.0;
const settingsFieldControlHeight = 27.0;
const settingsPermissionPickerHeight = 26.0;
const settingsCaretSize = 12.0;
const settingsCaretGap = 8.0;
const settingsInputVerticalInset = 5.0;
const settingsSingleLineInputInset = 7.5;
const settingsInputFontSize = 12.0;
const settingsInputLetterSpacing = 0.0;
const settingsProfileRowInset = 5.0;
const settingsSelectorWidth = 178.0;
const settingsConfigSelectorWidth = 215.0;
const settingsPermissionsSelectorWidth = 278.0;
const settingsContentInset = 26.0;
const settingsContentVertical = 18.0;
const settingsSidebarHeadingSize = 18.0;
const settingsContentHeadingSize = 20.0;
const settingsFieldLabelWidth = 150.0;
const settingsFieldLabelGap = 14.0;
const settingsFieldGap = 9.0;
const settingsFieldMinimumWidth = 180.0;

Color captionColor(
  Map<Object?, Object?>? palette,
  String role,
  Color fallback,
) {
  final value = palette?[role];
  return value is int ? Color(value) : fallback;
}

const _runner = MethodChannel('kumiko/windows_appearance');

typedef SettingsFrameMetrics = ({
  int serial,
  double height,
  bool maximized,
  bool minimized,
  bool maximizeHovered,
  bool maximizePressed,
  Map<Object?, Object?>? systemColors,
});

/// Serializes committed Settings transitions for one window.
final class WindowsSettingsCaption extends ChangeNotifier {
  WindowsSettingsCaption({MethodChannel? channel, void Function(String)? log})
    : _channel = channel ?? _runner,
      _log = log ?? debugPrint {
    _channel.setMethodCallHandler(_handleMetrics);
    _send();
  }

  final MethodChannel _channel;
  final void Function(String) _log;
  SettingsFrameMetrics? _metrics;
  SettingsFrameMetrics? get metrics => _metrics;
  int _revision = 0;
  bool _active = false;
  bool _sending = false;
  bool _disposed = false;
  int? _failedRevision;

  void setActive(bool active) {
    if (_disposed || _active == active) return;
    _active = active;
    _revision++;
    if (_metrics != null) {
      _metrics = null;
      notifyListeners();
    }
    _send();
  }

  void _send() {
    if (_sending || _disposed) return;
    _sending = true;
    unawaited(_drain());
  }

  Future<void> _drain() async {
    while (true) {
      final revision = _revision;
      try {
        final response = await _channel.invokeMapMethod<Object?, Object?>(
          'setSettingsFrame',
          {
            'active': _active,
            'revision': revision,
            'height': settingsCaptionHeight,
            'leadingTools': settingsCaptionMenuWidth,
            'buttonWidth': settingsWindowButtonWidth,
            'trailingTools':
                settingsWindowButtonsWidth + settingsCaptionGearWidth,
          },
        );
        if (response != null) _accept(response);
      } on PlatformException catch (error) {
        _fail(revision, error.message ?? error.code);
      } on MissingPluginException {
        _fail(revision, 'missing runner handler');
      }
      if (revision == _revision) break;
    }
    _sending = false;
  }

  Future<void> _handleMetrics(MethodCall call) async {
    if (call.method != 'settingsFrameMetrics') throw MissingPluginException();
    if (call.arguments case final Map<Object?, Object?> args) _accept(args);
  }

  void _accept(Map<Object?, Object?> value) {
    if (_disposed ||
        !_active ||
        value['revision'] != _revision ||
        _failedRevision == _revision) {
      return;
    }
    if (value['error'] case final String error) {
      _fail(_revision, error);
      return;
    }
    if (value
        case {
          'active': true,
          'serial': final int serial,
          'height': final num height,
          'maximized': final bool maximized,
          'minimized': final bool minimized,
        }
        when height.isFinite && height > 0) {
      if ((_metrics?.serial ?? -1) >= serial) return;
      _metrics = (
        serial: serial,
        height: height.toDouble(),
        maximized: maximized,
        minimized: minimized,
        maximizeHovered: value['maximizeHovered'] == true,
        maximizePressed: value['maximizePressed'] == true,
        systemColors: value['systemColors'] as Map<Object?, Object?>?,
      );
      notifyListeners();
    }
  }

  void _fail(int revision, String error) {
    if (_disposed || revision != _revision) return;
    _log('Windows Settings caption: $error');
    _failedRevision = revision;
    if (_metrics != null) {
      _metrics = null;
      notifyListeners();
    }
  }

  Future<void> command(String command) async {
    if (_metrics == null || _disposed) return;
    try {
      await _channel.invokeMethod<void>('settingsWindowCommand', {
        'revision': _revision,
        'command': command,
      });
    } on PlatformException catch (error) {
      _log('Windows window command: ${error.message ?? error.code}');
    } on MissingPluginException {
      _log('Windows window command: missing runner handler');
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _active = false;
    _revision++;
    _channel.setMethodCallHandler(null);
    if (!_sending) unawaited(_drain());
    super.dispose();
  }
}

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
