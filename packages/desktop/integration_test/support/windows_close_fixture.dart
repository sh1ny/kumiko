import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:desktop/src/folder_picker.dart';
import 'package:desktop/src/terminal/alacritty_surface.dart';
import 'package:desktop/src/theme/kumiko_theme.dart';
import 'package:desktop/src/theme/windows_caption.dart';
import 'package:desktop/src/workbench_page.dart';
import 'package:host_protocol/host_protocol.dart';
import 'package:material_ui/material_ui.dart';

import 'agent_harness.dart';
import 'windows_close_records.dart';
import 'windows_test_window.dart';

Future<void> main(List<String> args) async {
  final openPicker = args.length == 3 && args.last == '--open-picker';
  final settingsCaption = args.length == 3 && args.last == '--settings-caption';
  if (!Platform.isWindows ||
      (args.length != 2 && !openPicker && !settingsCaption)) {
    throw ArgumentError(
      'Expected a listener port, scratch root and optional fixture flag',
    );
  }
  await _runFixture(
    int.parse(args[0]),
    Directory(args[1]),
    openPicker,
    settingsCaption,
  );
}

Future<void> _runFixture(
  int port,
  Directory root,
  bool openPicker,
  bool settingsCaption,
) async {
  WidgetsFlutterBinding.ensureInitialized();
  await configureWindowsCaption(latticeTheme);
  final channel = await Socket.connect(InternetAddress.loopbackIPv4, port);
  final harness = AgentHarness(root);
  final start = channel
      .cast<List<int>>()
      .transform(utf8.decoder)
      .transform(const LineSplitter())
      .first;
  Future<void> report(String event) async {
    channel.writeln(event);
    await channel.flush();
  }

  Socket? busyChild;
  try {
    await AlacrittySurface.init();
    final windows = ownedTopLevelWindows(pid);
    final window = windows.entries
        .singleWhere((entry) => entry.value == runnerWindowClass)
        .key;
    runApp(
      harness.app(
        afterHostQuit: () async {
          _check(
            windowExists(window),
            'Window must still exist after host quit',
          );
          _check(
            readCloseRecords(root).exitKind == 'quit',
            'Host did not record its coordinated quit',
          );
          await report('host quit before window destruction');
        },
      ),
    );
    final workbench = await _afterFrame(() {
      final page = _find<WorkbenchPage>();
      return page?.controller.layout == null ? null : page!.controller;
    });
    if (settingsCaption) {
      final originalTitle = windowTitle(window);
      _find<IconButton>(value: const Key('open-settings'))!.onPressed!();
      await _afterFrame(() => _element(const Key('settings-page')));
      // The reply also fences earlier appearance requests on the runner.
      await configureWindowsCaption(latticeTheme);
      _check(
        windowTitle(window) == 'Kumiko — Settings',
        'Settings opened without an applied Windows caption',
      );
      await WidgetsBinding.instance.endOfFrame;
      final edges = await settingsClientEdges(window);
      _check(
        edges == 'True:10,11,15,17',
        'Restored client does not paint all pixels with live resize edges: $edges',
      );
      final sharedHits = await captionHits(window);
      await doubleClickCaption(window);
      _check(windowMaximized(window), 'Caption double-click did not maximize');
      await doubleClickCaption(window);
      _check(!windowMaximized(window), 'Caption double-click did not restore');
      _check(
        sharedHits == '1:1,2:-1,1:1,9:-1,1:1',
        'Unexpected Settings parent:child input zones: $sharedHits',
      );
      for (final name in ['minimize', 'maximize', 'close']) {
        final control = _find<IconButton>(value: Key('settings-window-$name'));
        _check(control?.onPressed != null, 'Missing caption action: $name');
      }
      _find<IconButton>(value: const Key('settings-caption-gear'))!
          .onPressed!();
      await _afterFrame(
        () => _element(const Key('settings-page')) == null ? true : null,
      );
      await configureWindowsCaption(latticeTheme);
      _check(windowTitle(window) == originalTitle, 'Caption was not restored');
      final normalHits = await captionHits(window);
      _check(
        normalHits == '1:1,1:1,1:1,1:1,1:1',
        'Settings input zones survived restoration: $normalHits',
      );
      await report('settings caption restored');
      final size = (await windowOuterBounds(window))
          .split(',')
          .map(int.parse)
          .toList();
      _find<IconButton>(value: const Key('open-settings'))!.onPressed!();
      await _afterFrame(() => _element(const Key('settings-window-maximize')));
      try {
        final resized = await resizeCaptionWindow(window, 190, size[3]);
        await _afterFrame(
          () => _element(const Key('settings-window-maximize')) == null
              ? true
              : null,
        );
        _check(
          windowTitle(window) == originalTitle,
          'Geometry failure kept custom chrome at $resized',
        );
        _check(
          _element(const Key('close-settings')) != null,
          'Geometry failure removed Settings navigation',
        );
      } finally {
        await resizeCaptionWindow(window, size[2], size[3]);
      }
      _find<OutlinedButton>(value: const Key('close-settings'))!.onPressed!();
      await _afterFrame(
        () => _element(const Key('settings-page')) == null ? true : null,
      );
    }
    if (openPicker) {
      final picking = const FileSelectorFolderPicker().pickFolder();
      final picker = await _afterFrame(() => nativeFolderPicker(window));
      cancelNativeFolderPicker(picker);
      _check(
        await picking == null,
        'Expected to cancel the fixture folder picker',
      );
      // Windows shells can differ. Ensure the same competing-window condition
      // on machines whose shell does not retain a WorkerW after the dialog.
      if (ownedTopLevelWindows(pid).length < 2) createAuxiliaryWindow();
      _check(
        ownedTopLevelWindows(pid).length >= 2,
        'Expected an auxiliary top-level window',
      );
    }
    await harness.configureWorkbench(workbench);
    if (settingsCaption) {
      final originalTitle = windowTitle(window);
      _find<IconButton>(value: const Key('open-settings'))!.onPressed!();
      final maximize = await _afterFrame(
        () => _find<IconButton>(value: const Key('settings-window-maximize')),
      );
      maximize.onPressed!();
      await _afterFrame(() => windowMaximized(window) ? true : null);
      final maximizedBounds = await windowOuterBounds(window);
      final start = await _afterFrame(
        () => _find<OutlinedButton>(
          value: const Key('runtime-start-fixture-profile'),
        ),
      );
      _check(start.onPressed != null, 'Fixture profile cannot start');
      start.onPressed!();
      await _afterFrame(
        () => windowTitle(window) == originalTitle ? true : null,
      );
      _check(windowMaximized(window), 'Settings Start unmaximized the window');
      _check(
        await windowOuterBounds(window) == maximizedBounds,
        'Settings Start moved the maximized window',
      );
      await report('starting restored the maximized frame');
    } else {
      _check(
        (await workbench.launchAgent()).kind.name == 'opened',
        'Scripted agent did not open',
      );
    }
    final pane = await _afterFrame(() => workbench.layout?.focusedPane);
    final agents = workbench.agents;
    final link = await _afterFrame(() {
      final link = agents.linkOf(pane);
      return link?.canSend == true ? link : null;
    });
    link.promptFocus.requestFocus();
    await _afterFrame(() => link.promptFocus.hasFocus ? true : null);
    await agents.send(pane, 'make the fixture change');
    await _afterFrame(
      () => link.statusLabel == 'Waiting for approval' ? true : null,
    );
    final originalUnits = harness.agentUnits();
    _check(originalUnits.length == 1, 'Expected one pending agent unit');
    String? busyPane;
    TextEditingController? profileName;
    if (settingsCaption) {
      final ready = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final attached = ready.first;
      try {
        final script =
            '\$connection=[Net.Sockets.TcpClient]::new("127.0.0.1",${ready.port});'
            'try { [void]\$connection.GetStream().ReadByte() }'
            'finally { \$connection.Dispose() }';
        final encoded = base64Encode([
          for (final unit in script.codeUnits) ...[unit & 255, unit >> 8],
        ]);
        final profile = await harness.link!.saveProfile(
          ShellProfile(
            id: 'caption-busy-fixture',
            name: 'Caption busy fixture',
            executable: Platform.environment['ComSpec']!,
            args: [
              '/d',
              '/q',
              '/k',
              'powershell.exe',
              '-NoProfile',
              '-EncodedCommand',
              encoded,
            ],
            cwd: root.path,
          ),
        );
        final terminal = await workbench.launchTerminal(profileId: profile.id);
        _check(
          terminal.kind.name == 'opened',
          'Busy fixture shell did not open',
        );
        busyPane = workbench.layout!.focusedPane!;
        busyChild = await attached;
      } finally {
        await ready.close();
      }
      _find<IconButton>(value: const Key('open-settings'))!.onPressed!();
      await _afterFrame(() => _element(const Key('settings-window-maximize')));
      final minimize = _find<IconButton>(
        value: const Key('settings-window-minimize'),
      )!;
      final caption = _find<WorkbenchPage>()!.windowsCaption!;
      Future<void> waitForMinimized(bool minimized, VoidCallback act) async {
        final observed = Completer<void>();
        void changed() {
          if (caption.metrics?.minimized == minimized &&
              !observed.isCompleted) {
            observed.complete();
          }
        }

        caption.addListener(changed);
        try {
          act();
          await observed.future;
          _check(
            windowMinimized(window) == minimized,
            'Wrong native window state',
          );
        } finally {
          caption.removeListener(changed);
        }
      }

      await waitForMinimized(true, minimize.onPressed!);
      _check(
        await settingsPluginSizeKind(window) == '1',
        'Flutter did not observe Settings minimize',
      );
      await waitForMinimized(false, () => postWindowRestore(window));
      _check(
        await settingsPluginSizeKind(window) ==
            (windowMaximized(window) ? '2' : '0'),
        'Flutter did not observe Settings restore',
      );
      final edit = await _afterFrame(
        () =>
            _find<TextButton>(value: const Key('runtime-edit-fixture-profile')),
      );
      edit.onPressed!();
      profileName = await _afterFrame(
        () =>
            _find<TextField>(value: const Key('runtime-profile-name'))
                ?.controller,
      );
      profileName.text = 'Pending Windows caption draft';
    }
    await report(
      'ready ${jsonEncode({'window': window, 'classes': ownedTopLevelWindows(pid).values.join(', ')})}',
    );
    _check(await start == 'close', 'Missing parent ready acknowledgement');

    if (settingsCaption) {
      _find<IconButton>(value: const Key('settings-window-close'))!
          .onPressed!();
    } else {
      postTitleBarClose(window);
    }
    final warning = await _afterFrame(_warning);
    _check(
      _find<Text>(value: const Key('exit-host-lost')) == null,
      'Host was lost',
    );
    _check(
      _element(Key('exit-item-$pane')) != null,
      'Warning omitted the agent',
    );
    if (busyPane != null) {
      _check(
        _element(Key('exit-item-$busyPane')) != null,
        'Warning omitted busy shell',
      );
    }
    _check(
      link.statusLabel == 'Waiting for approval',
      'Permission was no longer pending',
    );
    await report('affected work shown');
    if (settingsCaption) {
      final maximizeKey = const Key('settings-window-maximize');
      final original = windowMaximized(window);
      _find<IconButton>(value: maximizeKey)!.onPressed!();
      await _afterFrame(() {
        final expected = original ? 'Maximize' : 'Restore';
        final icon = _find<IconButton>(value: maximizeKey)?.icon;
        return windowMaximized(window) != original &&
                icon is Icon &&
                icon.semanticLabel == expected
            ? true
            : null;
      });
      _check(
        identical(_warning(), warning),
        'Window action replaced the dialog',
      );
      _find<IconButton>(value: maximizeKey)!.onPressed!();
      await _afterFrame(
        () => windowMaximized(window) == original ? true : null,
      );
      await report('window commands worked over the quit dialog');
    }

    final cancel = _find<TextButton>(value: const Key('exit-cancel'))!;
    final focus = cancel.focusNode!;
    await _afterFrame(() => focus.hasFocus ? true : null);
    focus.unfocus();
    await _afterFrame(() => !focus.hasFocus ? true : null);
    postWindowClose(window);
    await _afterFrame(() => focus.hasFocus ? true : null);
    _check(
      identical(_warning(), warning),
      'Repeated Close replaced the warning',
    );
    _check(windowExists(window), 'Repeated Close destroyed the window');
    _check(
      link.statusLabel == 'Waiting for approval',
      'Repeated Close ended the pending turn',
    );
    await report('repeat focused the same warning');

    cancel.onPressed!();
    await _afterFrame(() => _warning() == null ? true : null);
    final remainingUnits = harness.agentUnits();
    _check(
      remainingUnits.length == 1 &&
          remainingUnits.single == originalUnits.single,
      'Cancel did not preserve the agent unit',
    );
    _check(
      link.statusLabel == 'Waiting for approval',
      'Cancel ended the pending turn',
    );
    if (profileName != null) {
      final editor = _find<TextField>(value: const Key('runtime-profile-name'));
      _check(
        identical(editor?.controller, profileName) &&
            profileName.text == 'Pending Windows caption draft',
        'Cancel did not preserve the Settings draft',
      );
    }
    await report('cancel preserved the unit');
    postTitleBarClose(window);
    final reopenedWarning = await _afterFrame(_warning);
    _check(
      !identical(reopenedWarning, warning),
      'New Close did not open a fresh warning',
    );
    _check(
      _element(Key('exit-item-$pane')) != null,
      'Fresh warning omitted the agent',
    );
    await report('new warning shown');
    _find<FilledButton>(value: const Key('exit-stop-all'))!.onPressed!();
    // The native runner, not the fixture, must destroy the window and exit.
  } catch (error, stack) {
    await report('fixture error: $error');
    debugPrintStack(stackTrace: stack);
    try {
      await harness.link?.quit();
    } on Object catch (cleanupError) {
      await report('fixture cleanup error: $cleanupError');
    }
    await channel.close();
    exit(1);
  } finally {
    busyChild?.destroy();
  }
}

void _check(bool condition, String message) {
  if (!condition) throw StateError(message);
}

Element? _warning() {
  final dialog = _element(const Key('exit-dialog'));
  return (dialog?.widget as AlertDialog?)?.title is Text &&
          ((dialog!.widget as AlertDialog).title! as Text).data ==
              'Quit Kumiko?'
      ? dialog
      : null;
}

T? _find<T extends Widget>({Key? value}) =>
    _walk(
          WidgetsBinding.instance.rootElement,
          (w) => w is T && (value == null || w.key == value),
        )?.widget
        as T?;

Element? _element(Key key) =>
    _walk(WidgetsBinding.instance.rootElement, (w) => w.key == key);

Element? _walk(Element? root, bool Function(Widget) matches) {
  if (root == null) return null;
  if (matches(root.widget)) return root;
  Element? found;
  root.visitChildren((child) => found ??= _walk(child, matches));
  return found;
}

Future<T> _afterFrame<T extends Object>(T? Function() value) async {
  while (true) {
    await WidgetsBinding.instance.endOfFrame;
    final result = value();
    if (result != null) return result;
  }
}
