import 'dart:convert';
import 'dart:io';

import 'package:desktop/main.dart';
import 'package:desktop/src/folder_picker.dart';
import 'package:desktop/src/host_link.dart';
import 'package:desktop/src/launcher_link.dart';
import 'package:desktop/src/terminal/alacritty_surface.dart';
import 'package:desktop/src/terminal/terminal_controller.dart';
import 'package:desktop/src/theme/kumiko_theme.dart';
import 'package:desktop/src/workbench_controller.dart';
import 'package:desktop/src/workbench_page.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_protocol/host_protocol.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import 'support/agent_harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(AlacrittySurface.init);
  const guard = Timeout(Duration(minutes: 3));

  testWidgets('E9 Git fails with a shell running', (tester) async {
    final h = _Projects(tester, fixtureLeadersOnly: !Platform.isWindows);
    addTearDown(h.dispose);
    final c = await h.openWideRepository();
    final id = c.selectedWorkspace!;
    final path = c.workspace(id)!.path;
    final chat = await h.newChat(tester);
    final saved = c.agents.linkOf(chat)!;
    final session = saved.sessionId!;
    final link = h.link! as SessionLink;
    AgentExitedParams? exit;
    AgentCloseFailedParams? failure;
    final exits = link.agentExits
        .where((event) => event.sessionId == session)
        .listen((event) => exit = event);
    final failures = link.agentCloseFailures
        .where((event) => event.sessionId == session)
        .listen((event) => failure = event);
    try {
      await link.closeAgent(session);
      await h.until(
        tester,
        () => exit != null || failure != null,
        'agent close settled',
      );
      expect(failure, isNull, reason: 'agent/closeFailed: ${failure?.reason}');
      expect(exit?.reason, AgentExitReason.closed);
    } finally {
      await exits.cancel();
      await failures.cancel();
    }
    await h.until(tester, () => saved.canContinue, 'saved chat released');
    final shell = await h.shell();
    await h.writeFrom(shell, h.workspace, 'before');

    // Go through the desktop's real connection, even if a disabled launcher
    // would otherwise prevent the host from seeing the request.
    final launches = [
      () => link.openTerminal(
        TerminalOpenParams(
          workspaceId: id,
          profileId: 'shell',
          cols: 80,
          rows: 24,
        ),
      ),
      () => link.startAgent(
        AgentStartParams(workspaceId: id, runtimeProfileId: 'fixture'),
      ),
      () => link.continueAgent(session),
    ];
    const refused = [
      ErrorCode.workspaceUnavailable,
      ErrorCode.workspaceUnavailable,
      ErrorCode.resumeUnavailable,
    ];
    final config = File(p.join(path, '.git', 'config'));
    final original = config.readAsBytesSync();
    final pending = <Future<String>>[];
    final connection = link.session.connection;
    // One fault per resolution. Wait for each acknowledgement before arming
    // the next, so all three launches have passed initial admission when the
    // recheck takes the fourth slot. No timeout or filesystem race is needed.
    Future<void> holdNext(Future<void> Function() start, int count) async {
      await connection.request(
        Method.testResolveFault,
        TestResolveFaultParams(path, hang: true).toJson(),
      );
      var finished = false;
      final done = start().whenComplete(() => finished = true);
      while (!finished) {
        final stats = await connection.request('test/agent.stats', {}) as Json;
        if ((stats['heldResolutions'] as Json)[path] == count) return;
      }
      await done;
      fail('Request $count finished without reaching the resolver barrier');
    }

    late Future<void> check;
    try {
      for (final launch in launches) {
        await holdNext(() {
          final reply = _outcome(launch());
          pending.add(reply);
          return reply;
        }, pending.length + 1);
      }
      await holdNext(() => check = c.checkAgain(id), 4);
      await h.writeFrom(shell, h.workspace, 'during');
      config.writeAsStringSync('\n[invalid\n', mode: FileMode.append);
    } finally {
      await connection.request(
        Method.testResolveRelease,
        TestResolveReleaseParams(path).toJson(),
      );
    }
    await check;
    await tester.pump();
    expect(c.workspace(id)!.availability, Availability.unavailable);
    expect(c.workspace(id)!.reason, isNotEmpty);
    expect(await Future.wait(pending), refused);
    expect(
      await Future.wait([for (final launch in launches) _outcome(launch())]),
      refused,
    );
    expect(h.agentUnits(), isEmpty);
    expect(c.agents.linkOf(chat)!.sessionId, session);
    expect(c.terminals.linkOf(shell.paneId), same(shell));
    await h.writeFrom(shell, h.workspace, 'after');

    config.writeAsBytesSync(original);
    await tester.tap(find.byKey(Key('check-$id')));
    await h.until(
      tester,
      () => c.workspace(id)!.availability == Availability.available,
      'Check again restored the folder',
    );
    expect(c.workspace(id)!.membership?.branch, 'frame');
    await h.endShell(shell);
    await h.quit(tester);
  }, timeout: guard);

  testWidgets('E10 Root and saved subfolder', (tester) async {
    final h = _Projects(tester);
    addTearDown(h.dispose);
    final c = await h.openWideRepository();
    final root = c.selectedWorkspace!;
    c.openView(workspaceOverviewKind);
    final overview = c.layout!.focusedPane!;
    final folder = Directory(p.join(h.workspace.path, 'packages', 'host'))
      ..createSync(recursive: true);
    h.picked = folder;
    await c.openFolder();
    await tester.pump();
    final child = c.selectedWorkspace!;
    expect(child, isNot(root));
    expect(c.layout!.tabs, isEmpty);
    final main = c.workspace(root)!.membership;
    final member = c.workspace(child)!.membership;
    expect(main?.kind, ProjectRowKind.main);
    expect(main!.branch, 'frame');
    expect(member?.kind, ProjectRowKind.folder);
    expect(member!.relativePath, 'packages/host');
    expect(member.checkout, main.checkout);
    expect(member.branch, main.branch);

    final chat = await h.newChat(tester);
    final session = c.agents.linkOf(chat)!.sessionId!;
    final target = (await h.link!.agentRecords([session])).records[session]!;
    expect(target.workspace, child);
    expect(target.targetPath, c.workspace(child)!.path);
    // The adapter process and its ACP session must both target the child.
    final reports = h.report
        .readAsLinesSync()
        .map((line) => jsonDecode(line) as Json)
        .toList();
    for (final field in ['cwd', 'newCwd']) {
      final actual =
          reports.singleWhere((r) => r.containsKey(field))[field] as String;
      expect(
        FileSystemEntity.identicalSync(actual, folder.path),
        isTrue,
        reason: field,
      );
    }
    final shell = await h.shell();
    await h.writeFrom(shell, folder, 'default');
    final override = Directory(p.join(h.root.path, 'override'))..createSync();
    await c.saveProfile(h.shellProfile('custom', cwd: override.path));
    final custom = await h.shell(profileId: 'custom');
    await h.writeFrom(custom, override, 'custom');

    await tester.tap(find.byKey(Key('ws-$root')));
    await tester.pump();
    expect(c.layout!.panes.single.id, overview);
    await tester.tap(find.byKey(Key('ws-$child')));
    await tester.pump();
    expect(
      c.layout!.panes.map((pane) => pane.id),
      unorderedEquals([chat, shell.paneId, custom.paneId]),
    );
    expect(c.agents.linkOf(chat)!.sessionId, session);
    expect(c.agents.linkOf(chat)!.canSend, isTrue);
    expect(c.terminals.linkOf(shell.paneId), same(shell));
    expect(c.terminals.linkOf(custom.paneId), same(custom));
    await h.writeFrom(shell, folder, 'returned');
    await h.endShell(custom);
    await h.endShell(shell);
    await h.quit(tester);
  }, timeout: guard);

  testWidgets('W18 Independent panel state', (tester) async {
    final h = _Projects(tester);
    addTearDown(h.dispose);
    final c = await h.openWideRepository();
    final a = c.selectedWorkspace!;
    final panel = find.byKey(const Key('sessions-panel'));
    expect(c.layout!.tabs, isEmpty);
    expect(panel, findsOneWidget);
    await h.tap('sessions-toggle');
    expect(panel, findsNothing);

    h.picked = Directory(p.join(h.root.path, 'other'))..createSync();
    await c.openFolder();
    await tester.pump();
    final b = c.selectedWorkspace!;
    expect(b, isNot(a));
    expect(panel, findsOneWidget);
    final chat = await h.newChat(tester);
    final session = c.agents.linkOf(chat)!.sessionId!;
    final shell = await h.shell();
    final terminal = shell.terminalId!;
    await h.writeFrom(shell, h.picked, 'before-switch');

    Future<void> switchFolders(WorkbenchController workbench) async {
      await h.tap('ws-$a');
      expect(workbench.selectedWorkspace, a);
      expect(workbench.layout!.tabs, isEmpty);
      expect(panel, findsNothing);
      await h.tap('ws-$b');
      expect(workbench.selectedWorkspace, b);
      expect(panel, findsOneWidget);
      expect(find.byKey(Key('session-$chat')), findsOneWidget);
      expect(workbench.agents.linkOf(chat)!.sessionId, session);
    }

    await switchFolders(c);
    expect(c.layout!.focusedPane, shell.paneId);
    expect(c.terminals.linkOf(shell.paneId)!.terminalId, terminal);
    await h.writeFrom(shell, h.picked, 'after-switch');
    await h.tap('session-$chat');
    expect(c.layout!.focusedPane, chat);
    expect(c.agents.linkOf(chat)!.sessionId, session);
    expect(c.agents.linkOf(chat)!.canSend, isTrue);
    await h.endShell(shell);
    await h.quit(tester);

    final reopened = await h.startWorkbench();
    await tester.pump();
    expect(reopened.selectedWorkspace, b);
    expect(reopened.layout!.focusedPane, chat);
    expect(panel, findsOneWidget);
    expect(find.byKey(Key('session-$chat')), findsOneWidget);
    await switchFolders(reopened);
    expect(reopened.layout!.focusedPane, chat);
    expect(h.agentUnits(), isEmpty);
    await h.quit(tester);
  }, timeout: guard);

  testWidgets('W19 Left, right and both hidden', (tester) async {
    final h = _Projects(tester);
    addTearDown(h.dispose);
    final c = await h.openWideRepository();
    final id = c.selectedWorkspace!;
    final row = find.byKey(Key('ws-$id'));
    final panel = find.byKey(const Key('sessions-panel'));
    expect(row, findsOneWidget);
    expect(panel, findsOneWidget);
    final chat = await h.newChat(tester);
    final session = c.agents.linkOf(chat)!.sessionId!;
    final shell = await h.shell();
    final terminal = shell.terminalId!;
    await h.writeFrom(shell, h.workspace, 'wide');
    final pane = find.byKey(Key('pane-${shell.paneId}'));
    final mounted = tester.element(pane);
    final tab = c.layout!.activeTab;

    double width({required bool left, required bool right}) {
      final workbench = h.controller(tester);
      expect(workbench.selectedWorkspace, id);
      expect(workbench.layout!.activeTab, tab);
      expect(workbench.layout!.focusedPane, shell.paneId);
      expect(workbench.agents.linkOf(chat)!.sessionId, session);
      expect(row, left ? findsOneWidget : findsNothing);
      expect(panel, right ? findsOneWidget : findsNothing);
      if (right) expect(find.byKey(Key('session-$chat')), findsOneWidget);
      if (workbench == c) {
        expect(tester.element(pane), same(mounted));
        expect(c.terminals.linkOf(shell.paneId)!.terminalId, terminal);
        expect(c.agents.linkOf(chat)!.canSend, isTrue);
      }
      return tester.getSize(pane).width;
    }

    final full = width(left: true, right: true);
    // Below 1040 px Sessions no longer fits beside the centre: it goes to
    // its rail and opens over the centre from there.
    await tester.binding.setSurfaceSize(const Size(1039, 800));
    await tester.pump();
    expect(find.byKey(const Key('sessions-strip')), findsOneWidget);
    width(left: true, right: false);
    await h.tap('sessions-toggle');
    expect(find.byKey(const Key('panel-float')), findsOneWidget);
    width(left: true, right: true);
    await h.writeFrom(shell, h.workspace, 'narrow');
    await tester.binding.setSurfaceSize(_wide);
    await tester.pump();
    expect(width(left: true, right: true), full);

    await h.tap('collapse');
    final leftHidden = width(left: false, right: true);
    expect(leftHidden, greaterThan(full));
    await h.tap('expand-sidebar');
    expect(width(left: true, right: true), full);
    await h.tap('sessions-toggle');
    final rightHidden = width(left: true, right: false);
    expect(rightHidden, greaterThan(full));
    await h.tap('collapse');
    final bothHidden = width(left: false, right: false);
    expect(bothHidden, greaterThan(leftHidden));
    expect(bothHidden, greaterThan(rightHidden));
    await h.writeFrom(shell, h.workspace, 'both-hidden');
    await h.endShell(shell);
    await h.quit(tester);

    await h.startWorkbench();
    await tester.pump();
    expect(width(left: false, right: false), bothHidden);
    await h.tap('sessions-toggle');
    expect(width(left: false, right: true), leftHidden);
    await h.tap('sessions-toggle');
    expect(width(left: false, right: false), bothHidden);
    await h.tap('expand-sidebar');
    expect(width(left: true, right: false), rightHidden);
    await h.tap('sessions-toggle');
    expect(width(left: true, right: true), full);
    await h.quit(tester);
  }, timeout: guard);

  testWidgets('S1 width restored on reopen', (tester) async {
    final h = _Projects(tester);
    addTearDown(h.dispose);
    await tester.binding.setSurfaceSize(_large);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final c = await h.openRepository();
    final a = c.selectedWorkspace!;
    h.picked = Directory(p.join(h.root.path, 'other'))..createSync();
    await c.openFolder();
    await tester.pump();
    final b = c.selectedWorkspace!;
    final panel = find.byKey(const Key('sessions-panel'));
    expect(tester.getSize(panel).width, 340);

    final edge = find.byKey(const Key('sessions-edge'));
    final gesture = await tester.startGesture(
      tester.getCenter(edge),
      kind: PointerDeviceKind.mouse,
    );
    await gesture.moveBy(const Offset(-80, 0));
    await tester.pump();
    await gesture.up();
    await tester.pump();
    expect(tester.getSize(panel).width, 420);
    // The quit flushes the pending save (design D1).
    await h.quit(tester);

    final reopened = await h.startWorkbench();
    await tester.pump();
    for (final folder in [b, a, b]) {
      await h.tap('ws-$folder');
      expect(reopened.selectedWorkspace, folder);
      expect(tester.getSize(panel).width, 420);
    }
    await h.quit(tester);
  }, timeout: guard);

  testWidgets('E19 Removed workspace was the sidebar selection', (
    tester,
  ) async {
    final h = _Projects(tester);
    addTearDown(h.dispose);
    final linked = Directory(p.join(h.root.path, 'linked'));
    final c = await h.openWideRepository(worktree: linked);
    final main = c.selectedWorkspace!;
    final note = File(p.join(linked.path, 'unsaved.txt'))
      ..writeAsStringSync('keep this work');

    // Leave history but no tab in the project, and a real tab in Scratch.
    final chat = await h.newChat(tester);
    final session = c.agents.linkOf(chat)!.sessionId!;
    await c.requestClose([chat], (_) async => true);
    await h.until(tester, () => c.layout!.tabs.isEmpty, 'chat closed');
    await tester.tap(find.byKey(const Key('scratch')));
    await tester.pump();
    final shell = await h.shell();
    final scratchTab = c.layout!.tabs.single.id;
    await h.endShell(shell);

    h.picked = linked;
    await tester.tap(find.byTooltip('Open folder'));
    await h.until(tester, () => c.selectedWorkspace != null, 'worktree opened');
    await tester.pumpAndSettle();
    final child = c.selectedWorkspace!;
    final member = c.workspace(child)!.membership!;
    expect(member.kind, ProjectRowKind.worktree);
    expect(member.group, c.workspace(main)!.membership!.group);
    expect(c.workspaces, hasLength(2));
    expect(c.layout!.tabs, isEmpty);

    final menu = find.byKey(Key('project-menu-$main'));
    expect(menu, findsOneWidget);
    await tester.tap(menu);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('remove-$main')));
    await tester.pumpAndSettle();
    expect(c.selectedWorkspace, child);
    expect(c.workspaces, hasLength(2));
    await tester.tap(find.byKey(const Key('confirm-forget')));
    await h.until(
      tester,
      () => c.workspaces.length != 2 || c.message != null,
      'project removal answered',
    );
    await tester.pumpAndSettle();

    void expectScratch(WorkbenchController workbench) {
      expect(workbench.workspaces, isEmpty, reason: workbench.message);
      expect(workbench.selectedWorkspace, isNull);
      expect(workbench.layout!.tabs.single.id, scratchTab);
      expect(find.byKey(Key('tab-$scratchTab')), findsOneWidget);
      expect(find.byKey(Key('ws-$main')), findsNothing);
      expect(find.byKey(Key('ws-$child')), findsNothing);
    }

    expectScratch(c);
    await h.quit(tester);
    final reopened = await h.startWorkbench();
    await tester.pump();
    expectScratch(reopened);
    expect(note.readAsStringSync(), 'keep this work');
    final history = await h.link!.agentRecords([session]);
    expect(history.records[session]!.known, isTrue);

    // Opening the main checkout from Scratch must not re-save its sibling.
    h.picked = h.workspace;
    await tester.tap(find.byKey(const Key('add-tab')));
    await tester.pumpAndSettle();
    expect(find.text('Workspace overview (needs a workspace)'), findsOneWidget);
    final open = find.byKey(const Key('open-folder'));
    await tester.ensureVisible(open);
    await tester.pumpAndSettle();
    await tester.tap(open);
    await h.until(
      tester,
      () => reopened.selectedWorkspace != null,
      'main checkout reopened',
    );
    final root = reopened.workspaces.single;
    expect(reopened.selectedWorkspace, root.id);
    expect(root.membership!.branch, 'frame');
    final pages = reopened.projectPages(root.membership!.repository!)!;
    await pages.load(0);
    expect(pages.error, isNull);
    final discovery = Iterable.generate(pages.itemCount, pages.entryAt)
        .whereType<ProjectListEntry>()
        .singleWhere((entry) => entry.branch == 'linked');
    expect(discovery.savedId, isNull);
    expect(discovery.reason, isNull);
    expect(
      FileSystemEntity.identicalSync(discovery.path!, linked.path),
      isTrue,
    );
    await h.quit(tester);
  }, timeout: guard);
}

Future<String> _outcome(Future<Object> request) async {
  try {
    await request;
    return 'launched';
  } on RpcException catch (error) {
    return error.reason;
  }
}

const _wide = Size(1440, 800);
const _large = Size(1920, 900);
const _fixtureLeadersOption = 'KUMIKO_TEST_PROJECT_FRAME_LEADERS';
const _shellStartupOverrides = {
  'ENV',
  'BASH_ENV',
  'SHELLOPTS',
  'BASHOPTS',
  'PROMPT_COMMAND',
  'PS0',
  'PS1',
  'PS2',
  'PS4',
};

class _Projects extends AgentHarness implements FolderPicker {
  _Projects(this.tester, {this.fixtureLeadersOnly = false})
    : super(Directory.systemTemp.createTempSync('kumiko-frame-'));

  final WidgetTester tester;
  final bool fixtureLeadersOnly;
  late Directory picked = workspace;
  File get report => File(p.join(root.path, 'launch.jsonl'));

  @override
  Future<String?> pickFolder() async => picked.path;

  // Live binding: each pump admits real host notifications and PTY output.
  // The only test deadline is the outer hang guard.
  @override
  Future<void> until(
    WidgetTester tester,
    bool Function() condition,
    String what,
  ) async {
    while (!condition()) {
      await tester.pump();
    }
  }

  bool _keepParentVariable(String name) {
    final key = name.toUpperCase();
    return !key.startsWith('GIT_') &&
        key != _fixtureLeadersOption &&
        !(fixtureLeadersOnly &&
            (_shellStartupOverrides.contains(key) ||
                key.startsWith('BASH_FUNC_')));
  }

  late final _environment = {
    for (final entry in Platform.environment.entries)
      if (_keepParentVariable(entry.key)) entry.key: entry.value,
    'HOME': root.path,
    'USERPROFILE': root.path,
    'GIT_CONFIG_NOSYSTEM': '1',
    'GIT_CONFIG_GLOBAL': p.join(root.path, 'no-global-config'),
    'GIT_TERMINAL_PROMPT': '0',
  };

  /// Opens the repository in a window wide enough for Projects to show
  /// beside the centre. The macOS runner's 800 px window shows only its rail.
  Future<WorkbenchController> openWideRepository({Directory? worktree}) async {
    await tester.binding.setSurfaceSize(_wide);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    return openRepository(worktree: worktree);
  }

  Future<void> tap(String key) async {
    await tester.tap(find.byKey(Key(key)));
    await tester.pump();
  }

  Future<WorkbenchController> openRepository({Directory? worktree}) async {
    profile.createSync();
    workspace.createSync();
    for (final args in [
      ['init', '--template=', '--initial-branch=frame'],
      [
        '-c',
        'user.name=Frame',
        '-c',
        'user.email=frame@example.invalid',
        'commit',
        '--allow-empty',
        '-m',
        'fixture',
      ],
      if (worktree != null) ['worktree', 'add', '-b', 'linked', worktree.path],
    ]) {
      final result = await Process.run(
        'git',
        args,
        workingDirectory: workspace.path,
        environment: _environment,
        includeParentEnvironment: false,
      );
      expect(result.exitCode, 0, reason: '${result.stderr}');
    }
    final c = await startWorkbench();
    await c.saveProfile(shellProfile('shell'));
    await c.setDefaultProfile('shell');
    await c.saveRuntimeProfile(
      RuntimeProfile(
        id: 'fixture',
        name: 'Scripted ACP',
        runtimeKind: 'claude-code',
        executable: host,
        args: const ['--test-fixture', 'acp-agent'],
        env: {
          'KUMIKO_TEST_ACP_SCRIPT': jsonEncode({
            'reportLaunch': true,
            'reportFile': report.path,
            'agentCapabilities': {'loadSession': true},
          }),
        },
      ),
    );
    await c.setDefaultRuntimeProfile('fixture', 'claude-code');
    await c.openFolder();
    await tester.pump();
    expect(c.workspaces.single.availability, Availability.available);
    return c;
  }

  Future<WorkbenchController> startWorkbench() async {
    final launcher = HostLauncher(
      executable: host,
      profileDir: profile.path,
      capabilities: const {
        ...workbenchCapabilities,
        Capability.terminal,
        Capability.agent,
        Capability.lifecycle,
        Capability.testFaults,
      },
      includeParentEnvironment: false,
      environment: {
        ..._environment,
        if (fixtureLeadersOnly) _fixtureLeadersOption: '1',
        'KUMIKO_TEST_RESOLVE_TIMEOUT_MS': '300000',
        'KUMIKO_TEST_RUNTIME_PATH': '',
        'KUMIKO_TEST_SHELL_PATH': '',
        'KUMIKO_TEST_QUALIFIED_ADAPTERS':
            '[["scripted-acp","test-only",["load","resume","settings"]]]',
      },
    );
    await tester.pumpWidget(
      KumikoApp(
        connector: () async => link = SessionLink(await launcher.start()),
        hostPath: host,
        onExit: () {},
        folderPicker: this,
        surfaceFactory: AlacrittySurface.forTheme(latticeTheme),
      ),
    );
    await until(
      tester,
      () =>
          find.byType(WorkbenchPage).evaluate().isNotEmpty &&
          controller(tester).layout != null,
      'workbench loaded',
    );
    return controller(tester);
  }

  ShellProfile shellProfile(String id, {String? cwd}) => ShellProfile(
    id: id,
    name: id,
    cwd: cwd,
    executable: Platform.isWindows
        ? p.join(Platform.environment['SystemRoot']!, 'System32', 'cmd.exe')
        : '/bin/sh',
    args: Platform.isWindows ? const ['/d', '/q'] : const ['-i'],
    env: {'FRAME_ROOT': root.path},
  );

  Future<TerminalLink> shell({String? profileId}) async {
    final c = controller(tester);
    final launch = await c.launchTerminal(profileId: profileId);
    expect(launch.kind, TerminalLaunchKind.opened, reason: launch.message);
    final terminal = c.terminals.linkOf(c.layout!.focusedPane!)!;
    await until(
      tester,
      () => terminal.status != TerminalStatus.starting,
      'shell started',
    );
    expect(terminal.status, TerminalStatus.live, reason: terminal.error);
    expect(terminal.workspaceId, c.selectedWorkspace);
    return terminal;
  }

  // A write acknowledgement does not mean the host has observed an idle
  // prompt. End the shell before requesting an exit without a confirmation.
  Future<void> endShell(TerminalLink shell) async {
    await link!.closeTerminal(shell.terminalId!);
    await until(
      tester,
      () => shell.status == TerminalStatus.ended || shell.closeFailure != null,
      'shell close settled',
    );
    expect(
      shell.closeFailure,
      isNull,
      reason: 'terminal/closeFailed: ${shell.closeFailure}',
    );
    await tester.pump();
  }

  // A relative write proves the actual shell cwd. The absolute acknowledgement
  // follows redirection close, so even a wrong cwd produces an immediate failure.
  Future<void> writeFrom(
    TerminalLink shell,
    Directory expected,
    String tag,
  ) async {
    final ack = File(p.join(root.path, '$tag.ack'));
    final home = Platform.isWindows ? '%FRAME_ROOT%' : r'$FRAME_ROOT';
    final surface = shell.surface as AlacrittySurface;
    final echo = fixtureLeadersOnly ? 'command echo' : 'echo';
    surface.engine.write(
      utf8.encode('$echo ok > $tag.out && $echo done > "$home/$tag.ack"\r'),
    );
    await until(tester, ack.existsSync, 'shell acknowledged $tag');
    expect(
      File(p.join(expected.path, '$tag.out')).readAsStringSync().trim(),
      'ok',
    );
  }
}
