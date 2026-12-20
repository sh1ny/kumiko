import 'dart:io';
import 'dart:ui' show AppExitResponse;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:host_protocol/host_protocol.dart';

import 'src/exit_coordinator.dart';
import 'src/folder_picker.dart';
import 'src/host_controller.dart';
import 'src/host_link.dart';
import 'src/host_location.dart';
import 'src/host_status_page.dart';
import 'src/launcher_link.dart';
import 'src/terminal/alacritty_surface.dart';
import 'src/terminal/terminal_surface.dart';
import 'src/theme/kumiko_theme.dart';
import 'src/theme/windows_caption.dart';
import 'src/workbench_controller.dart';
import 'src/workbench_page.dart';

/// Development only: `--dart-define=KUMIKO_HOST=<path>` replaces the bundled
/// host path.
const String _hostOverride = String.fromEnvironment('KUMIKO_HOST');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (Platform.isWindows) await configureWindowsCaption(latticeTheme);
  // Without the engine the app still runs; terminals are disabled.
  TerminalSurfaceFactory? surfaceFactory;
  try {
    await AlacrittySurface.init();
    surfaceFactory = AlacrittySurface.forTheme(latticeTheme);
  } on Object catch (e) {
    debugPrint('The terminal engine did not load: $e');
  }
  final os = HostOs.current;
  final hostPath = resolveHostExecutable(
    override: _hostOverride,
    appExecutable: Platform.resolvedExecutable,
    os: os,
  );
  final homeVariable = os == HostOs.windows ? 'USERPROFILE' : 'HOME';
  final profileDir = defaultProfileDir(
    os: os,
    env: Platform.environment,
    home: Platform.environment[homeVariable] ?? '',
  );
  final connector = profileDir == null
      ? noProfileDirConnector(homeVariable)
      : launcherConnector(
          HostLauncher(
            executable: hostPath,
            profileDir: profileDir,
            capabilities: {
              ...workbenchCapabilities,
              Capability.agent,
              Capability.codex,
              Capability.codexSessionSettings,
              Capability.omp,
              Capability.ompHistory,
              Capability.agentExtensionsV1,
              Capability.agentTranscriptV1,
              Capability.agentStreamOrder,
              Capability.lifecycle,
              if (surfaceFactory != null) Capability.terminal,
            },
          ),
        );
  runApp(
    KumikoApp(
      connector: connector,
      hostPath: hostPath,
      onExit: () => exit(0),
      surfaceFactory: surfaceFactory,
    ),
  );
}

/// The Kumiko desktop app: the host status window over a [HostConnector].
class KumikoApp extends StatefulWidget {
  const KumikoApp({
    super.key,
    required this.connector,
    required this.hostPath,
    required this.onExit,
    this.folderPicker = const FileSelectorFolderPicker(),
    this.surfaceFactory,
  });

  final HostConnector connector;
  final String hostPath;
  final VoidCallback onExit;
  final FolderPicker folderPicker;

  /// Makes a terminal's surface; null when the engine is not available.
  final TerminalSurfaceFactory? surfaceFactory;

  @override
  State<KumikoApp> createState() => _KumikoAppState();
}

class _KumikoAppState extends State<KumikoApp> {
  static const _windowsClose = MethodChannel('kumiko/windows_close');

  late final HostController _controller = HostController(
    connector: widget.connector,
    onExit: widget.onExit,
  );
  late final WorkbenchController _workbench = WorkbenchController(
    picker: widget.folderPicker,
    surfaceFactory: widget.surfaceFactory,
  );
  final GlobalKey<NavigatorState> _navigator = GlobalKey<NavigatorState>();
  late final ExitCoordinator _exit = ExitCoordinator(
    workbench: _workbench,
    navigatorKey: _navigator,
    quit: _controller.shutdown,
  );
  late final AppLifecycleListener _lifecycle;
  HostLink? _attached;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      // Asks when work is running or a draft is unsaved; otherwise flushes,
      // tells the host it is a quit and shuts it down (design D1).
      onExitRequested: _exit.requestExit,
    );
    if (Platform.isWindows) _windowsClose.setMethodCallHandler(_requestClose);
    _controller.addListener(_syncWorkbench);
    _controller.start();
  }

  Future<bool> _requestClose(MethodCall call) async {
    if (call.method != 'requestClose') throw MissingPluginException();
    final decision = await _exit.requestExit();
    return mounted && decision == AppExitResponse.exit;
  }

  /// Follows the host: the workbench attaches to each connected link and
  /// keeps its in-memory layout across a lost host.
  void _syncWorkbench() {
    final link = _controller.link;
    if (link == _attached) return;
    _attached = link;
    if (link == null) {
      _workbench.detach();
    } else {
      _workbench.attach(link);
    }
  }

  @override
  void dispose() {
    if (Platform.isWindows) _windowsClose.setMethodCallHandler(null);
    _lifecycle.dispose();
    _controller.removeListener(_syncWorkbench);
    _exit.dispose();
    _workbench.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navigator,
      title: 'Kumiko',
      theme: latticeMaterialTheme,
      home: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) {
          final connected = _controller.phase == HostPhase.connected;
          if (!connected && _workbench.document == null) {
            return HostStatusPage(
              controller: _controller,
              hostPath: widget.hostPath,
            );
          }
          return WorkbenchPage(
            controller: _workbench,
            cleanup: _controller.cleanup,
            restartHost: connected || _controller.phase == HostPhase.starting
                ? null
                : _controller.start,
            hostStatus: connected
                ? null
                : HostStatusPage(
                    controller: _controller,
                    hostPath: widget.hostPath,
                    embedded: true,
                  ),
          );
        },
      ),
    );
  }
}
