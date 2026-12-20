import 'dart:async';
import 'dart:convert';

import 'package:domain/domain.dart';
import 'package:desktop/src/layout_geometry.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/semantics.dart' show SemanticsAction;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_protocol/host_protocol.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_host.dart';
import 'support/workbench_support.dart';

const _wide = Size(1440, 900);

/// The owner's small window: Sessions fits beside the centre (ADR 0023).
const _small = Size(1270, 710);
const _branch = 'feat/inspect-workspaces';
const _folder = 'packages/host';

WorkspaceRecord _main({
  String id = 'root',
  String name = 'engine',
  String? path,
  bool unborn = false,
}) => workspaceRecord(
  id,
  label: name,
  path: path ?? '/work/$name',
  membership: ProjectMembership(
    group: id,
    repository: id,
    checkout: 'main-$id',
    kind: ProjectRowKind.main,
    branch: 'trunk',
    commit: unborn ? null : 'abcdef012345',
    unborn: unborn,
  ),
);

WorkspaceRecord _child({String name = 'inspector', String? branch = _branch}) =>
    workspaceRecord(
      'child',
      label: name,
      path: '/work/engine-wt/$name',
      membership: ProjectMembership(
        group: 'root',
        repository: 'root',
        checkout: 'linked',
        kind: ProjectRowKind.worktree,
        branch: branch,
        commit: '4f2c91a47f6e',
      ),
    );

List<WorkspaceRecord> _tree() => [
  _main(),
  _child(),
  workspaceRecord(
    'folder',
    label: 'host',
    path: '/work/engine-wt/inspector/$_folder',
    membership: const ProjectMembership(
      group: 'root',
      repository: 'root',
      checkout: 'linked',
      kind: ProjectRowKind.folder,
      relativePath: _folder,
      branch: _branch,
      commit: '4f2c91a47f6e',
    ),
  ),
];

FakeHostLink _host({
  List<WorkspaceRecord>? rows,
  String? selected = 'root',
  List<LayoutTabNode> tabs = const [],
}) => linkWith(
  selected == null ? null : docOf(tabs, selected: selected),
  records: rows ?? _tree(),
  hello: helloResult(capabilities: {...terminalCapabilities, Capability.agent}),
);

typedef _Chat = ({String pane, String tab, String session});

Future<_Chat> _chat(WidgetTester tester, Rig rig, String id) async {
  rig.controller.selectWorkspace(id);
  await rig.controller.launchAgent();
  await flush(tester);
  final pane = rig.layout.focusedPane!;
  return (
    pane: pane,
    tab: rig.layout.activeTab!,
    session: rig.controller.agents.linkOf(pane)!.sessionId!,
  );
}

void _request(Rig rig, _Chat chat, [String id = 'approve']) =>
    rig.link.agentRequestSource.add(
      AgentPermissionRequestedParams(
        sessionId: chat.session,
        requestId: id,
        title: 'Run tests',
        options: const [
          AgentPermissionOption(
            optionId: 'yes',
            name: 'Allow',
            kind: 'allow_once',
          ),
        ],
      ),
    );

Future<void> _tap(WidgetTester tester, String id) async {
  expect(key(id), findsOneWidget);
  await tester.tap(key(id));
  await tester.pump();
}

Finder _header(Pattern text) =>
    inside('project-header', find.textContaining(text));

void _count(String id, int value) {
  if (value == 0) {
    expect(key(id), findsNothing);
  } else {
    expect(
      find.descendant(
        of: key(id),
        matching: find.text('$value'),
        matchRoot: true,
      ),
      findsOneWidget,
    );
  }
}

// Side panels (ADR 0023).

/// The tester of the running side panel test, set by [_panels].
late WidgetTester _panelTester;

double _width(String id) => _panelTester.getSize(key(id)).width;

double get _sidebarW => _width('sidebar');
double get _sessionsW => _width('sessions-panel');
double get _centreW => _width('central-area');

Future<Rig> _panels(
  WidgetTester tester,
  Size size, {
  PanelWidths? widths,
  String? selected = 'root',
  bool terminal = true,
  List<ProjectListEntry> discovery = const [],
}) async {
  _panelTester = tester;
  final host = _host(selected: selected)..panelWidths = widths;
  if (discovery.isNotEmpty) {
    host.projectListAnswers.add(
      ProjectListResult(generation: 1, entries: discovery),
    );
  }
  final rig = await pumpRig(tester, host, size: size);
  if (terminal) {
    await rig.controller.launchTerminal();
    await flush(tester);
  }
  await _settleSaves(tester);
  rig.link.saves.clear();
  return rig;
}

/// A chat in root whose composer has focus and holds typed text.
Future<({FocusNode prompt, String pane})> _typing(
  WidgetTester tester,
  Rig rig,
) async {
  final chat = await _chat(tester, rig, 'root');
  await tester.tap(key('agent-prompt-${chat.pane}'));
  await tester.pump();
  tester.testTextInput.enterText('draft');
  await tester.pump();
  final prompt = rig.controller.agents.linkOf(chat.pane)!.promptFocus;
  expect(FocusManager.instance.primaryFocus, prompt);
  return (prompt: prompt, pane: chat.pane);
}

String _draft(WidgetTester tester, String pane) =>
    tester.widget<TextField>(key('agent-prompt-$pane')).controller!.text;

/// A mouse click on [finder], with a frame between pointer down and up.
Future<void> _click(WidgetTester tester, Finder finder) =>
    _clickAt(tester, tester.getCenter(finder));

Future<void> _clickAt(WidgetTester tester, Offset at) async {
  final gesture = await tester.startGesture(at, kind: PointerDeviceKind.mouse);
  await tester.pump();
  await gesture.up();
  await tester.pump();
  await tester.pump();
}

/// The first fold toggle inside the floating panel.
Finder _floatFold() => find
    .descendant(
      of: key('panel-float'),
      matching: find.byWidgetPredicate((w) {
        final k = w.key;
        return k is ValueKey<String> && k.value.startsWith('fold-');
      }),
    )
    .first;

/// Where focus goes after a press on a panel target (D7, D8).
enum _After { composer, projectsRail, sessionsRail, centre }

typedef _Press = ({
  String name,
  Size size,
  PanelWidths? widths,
  Future<void> Function(WidgetTester tester, Rig rig)? before,
  Future<void> Function(WidgetTester tester, Rig rig) press,
  _After after,
});

final List<_Press> _presses = [
  (
    name: 'drag the Projects edge',
    size: const Size(1920, 900),
    widths: null,
    before: null,
    press: (tester, rig) async {
      final gesture = await _grab(tester, 'sidebar');
      await tester.pump();
      await gesture.moveBy(const Offset(40, 0));
      await tester.pump();
      await gesture.up();
      await tester.pump();
      await tester.pump();
      expect(_sidebarW, 312);
    },
    after: _After.composer,
  ),
  (
    name: 'drag the Sessions edge',
    size: const Size(1920, 900),
    widths: null,
    before: null,
    press: (tester, rig) async {
      final gesture = await _grab(tester, 'sessions');
      await tester.pump();
      await gesture.moveBy(const Offset(-40, 0));
      await tester.pump();
      await gesture.up();
      await tester.pump();
      await tester.pump();
      expect(_sessionsW, 380);
    },
    after: _After.composer,
  ),
  (
    name: 'double-click the Sessions edge',
    size: const Size(1920, 900),
    widths: const PanelWidths(sessions: 500),
    before: null,
    press: (tester, rig) async {
      await _click(tester, key('sessions-edge'));
      await tester.pump(kDoubleTapMinTime);
      await _click(tester, key('sessions-edge'));
      await tester.pump(kDoubleTapTimeout);
      expect(_sessionsW, 340);
    },
    after: _After.composer,
  ),
  (
    name: 'the Projects rail button floats Projects',
    size: const Size(800, 600),
    widths: null,
    before: null,
    press: (tester, rig) async {
      await _click(tester, key('expand-sidebar'));
      expect(key('panel-float'), findsOneWidget);
    },
    after: _After.composer,
  ),
  (
    name: 'the Projects rail button expands a collapsed sidebar',
    size: const Size(1920, 900),
    widths: null,
    before: (tester, rig) async {
      rig.controller.setSidebarCollapsed(true);
      await tester.pump();
    },
    press: (tester, rig) async {
      await _click(tester, key('expand-sidebar'));
      expect(rig.controller.document!.sidebarCollapsed, isFalse);
    },
    after: _After.composer,
  ),
  (
    name: 'the Sessions rail button floats Sessions',
    size: const Size(1024, 640),
    widths: null,
    before: null,
    press: (tester, rig) async {
      await _click(tester, key('sessions-toggle'));
      expect(key('panel-float'), findsOneWidget);
    },
    after: _After.composer,
  ),
  (
    name: 'the Sessions rail button again closes the float',
    size: const Size(1024, 640),
    widths: null,
    before: (tester, rig) async {
      await _click(tester, key('sessions-toggle'));
    },
    press: (tester, rig) async {
      await _click(tester, key('sessions-toggle'));
      expect(key('panel-float'), findsNothing);
    },
    after: _After.sessionsRail,
  ),
  (
    name: "drag the floating Sessions panel's edge",
    size: const Size(1024, 640),
    widths: null,
    before: (tester, rig) async {
      await _click(tester, key('sessions-toggle'));
    },
    press: (tester, rig) async {
      final gesture = await _grab(tester, 'sessions');
      await tester.pump();
      await gesture.moveBy(const Offset(-40, 0));
      await tester.pump();
      await gesture.up();
      await tester.pump();
      await tester.pump();
      expect(key('panel-float'), findsOneWidget);
    },
    after: _After.composer,
  ),
  (
    name: 'a fold toggle in the floating Projects panel',
    size: const Size(800, 600),
    widths: null,
    before: (tester, rig) async {
      await _click(tester, key('expand-sidebar'));
    },
    press: (tester, rig) async {
      await _click(tester, _floatFold());
      expect(key('panel-float'), findsOneWidget);
    },
    after: _After.composer,
  ),
  (
    name: "the floating Projects panel's collapse button",
    size: const Size(800, 600),
    widths: null,
    before: (tester, rig) async {
      await _click(tester, key('expand-sidebar'));
    },
    press: (tester, rig) async {
      await _click(
        tester,
        find.descendant(of: key('panel-float'), matching: key('collapse')),
      );
      expect(key('panel-float'), findsNothing);
    },
    after: _After.projectsRail,
  ),
  (
    name: 'a folder chosen in the floating Projects panel',
    size: const Size(800, 600),
    widths: null,
    before: (tester, rig) async {
      await _click(tester, key('expand-sidebar'));
    },
    press: (tester, rig) async {
      final composer = FocusManager.instance.primaryFocus;
      await _click(tester, key('ws-child'));
      expect(key('panel-float'), findsNothing);
      expect(rig.controller.selectedWorkspace, 'child');
      // child has no chat, so the choice puts focus on the centre (D7's
      // fallback), not the old composer or the rail.
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'centre');
      expect(FocusManager.instance.primaryFocus, isNot(composer));
      expect(_buttonFocus('expand-sidebar')!.hasFocus, isFalse);
      // The draft stays with root's chat.
      rig.controller.selectWorkspace('root');
      await tester.pump();
      await tester.pump();
    },
    after: _After.centre,
  ),
  (
    name: 'the chat chosen in the floating Sessions panel',
    size: const Size(1024, 640),
    widths: null,
    before: (tester, rig) async {
      await _click(tester, key('sessions-toggle'));
    },
    press: (tester, rig) async {
      await _click(tester, key('session-${rig.layout.focusedPane}'));
      expect(key('panel-float'), findsNothing);
    },
    after: _After.composer,
  ),
  (
    name: 'a press in the centre outside the float',
    size: const Size(1024, 640),
    widths: null,
    before: (tester, rig) async {
      await _click(tester, key('sessions-toggle'));
    },
    press: (tester, rig) async {
      // The tab strip's empty end, left of the float.
      final centre = tester.getRect(key('central-area'));
      final float = tester.getRect(key('panel-float'));
      await _clickAt(tester, Offset(float.left - 8, centre.top + 8));
      expect(key('panel-float'), findsNothing);
    },
    after: _After.composer,
  ),
  (
    name: "the Sessions panel's hide button",
    size: const Size(1920, 900),
    widths: null,
    before: null,
    press: (tester, rig) async {
      await _click(tester, key('sessions-toggle'));
      expect(key('sessions-panel'), findsNothing);
    },
    after: _After.composer,
  ),
  (
    name: 'the Panel button that shows Sessions again',
    size: const Size(1920, 900),
    widths: null,
    before: (tester, rig) async {
      await _click(tester, key('sessions-toggle'));
    },
    press: (tester, rig) async {
      await _click(tester, key('sessions-toggle'));
      expect(key('sessions-panel'), findsOneWidget);
    },
    after: _After.composer,
  ),
];

/// The centre's pane widget, to check it keeps its identity.
Element _surface(WidgetTester tester) => tester.element(key('surface-box-1'));

/// Grabs [side]'s edge with the mouse, at its centre.
Future<TestGesture> _grab(WidgetTester tester, String side) async {
  final finder = key('$side-edge');
  expect(finder, findsOneWidget);
  return tester.startGesture(
    tester.getCenter(finder),
    kind: PointerDeviceKind.mouse,
  );
}

/// Drags [side]'s edge by [dx] and releases.
Future<void> _drag(WidgetTester tester, String side, double dx) async {
  final gesture = await _grab(tester, side);
  await gesture.moveBy(Offset(dx, 0));
  await tester.pump();
  await gesture.up();
  await tester.pump();
}

/// Lets the saver send what is pending.
Future<void> _settleSaves(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 3));
  await tester.pump();
}

Future<void> _resize(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  await tester.pump();
  await tester.pump();
}

/// Whether keyboard focus is inside the widget keyed [id].
bool _focusInside(String id) {
  final target = _panelTester.element(key(id));
  final focused = FocusManager.instance.primaryFocus?.context;
  if (focused == null) return false;
  if (focused == target) return true;
  var found = false;
  focused.visitAncestorElements((e) {
    found = e == target;
    return !found;
  });
  return found;
}

FocusNode? _buttonFocus(String id) =>
    _panelTester.widget<IconButton>(key(id)).focusNode;

/// The focus node of the row or tile [finder] names: the node its
/// InkWell holds.
FocusNode _rowFocus(WidgetTester tester, Finder finder) {
  final ink = find.descendant(of: finder, matching: find.byType(InkWell)).first;
  final child = tester.widget<InkWell>(ink).child!;
  return Focus.of(
    tester.element(find.descendant(of: ink, matching: find.byWidget(child))),
  );
}

/// Gives [side]'s edge keyboard focus.
Future<void> _focusEdge(WidgetTester tester, String side) async {
  Focus.of(tester.element(key('$side-edge'))).requestFocus();
  await tester.pump();
}

void main() {
  uiTest('W6 Hidden failure', (tester) async {
    final rig = await pumpRig(tester, _host(), size: _wide);
    final child = await _chat(tester, rig, 'child');
    await _tap(tester, 'ws-root');
    await _tap(tester, 'fold-root');
    rig.link.agentState(child.session, AgentState.running);
    await tester.pump();
    expect(key('hidden-working-root'), findsOneWidget);
    rig.link.agentState(child.session, AgentState.failed, 2);
    await tester.pump();
    expect(key('hidden-working-root'), findsNothing);
    expect(key('ws-child'), findsNothing);
    expect(key('ws-status-root'), findsNothing);
    expect(inside('sidebar', find.text('Failed')), findsNothing);
    await _tap(tester, 'fold-root');
    expect(inside('ws-status-child', find.text('Failed')), findsOneWidget);
    expect(key('ws-status-root'), findsNothing);
    expect(rig.controller.selectedWorkspace, 'root');
  });

  uiTest('W7 Fold the active child', (tester) async {
    final rig = await pumpRig(tester, _host(), size: _wide);
    final chat = await _chat(tester, rig, 'folder');
    await rig.controller.splitWithTerminal(
      chat.pane,
      SplitDirection.horizontal,
    );
    await flush(tester);
    final before = jsonOf(rig.controller.document!);
    final shell = rig.link.lastTerminal;
    final pane = rig.layout.focusedPane!;
    final surface = tester.element(key('surface-box-1'));
    await _tap(tester, 'fold-root');
    expect(key('ws-folder'), findsNothing);
    expect(key('selected-inside-root'), findsOneWidget);
    for (final name in ['engine', 'inspector', _folder, _branch]) {
      expect(_header(name), findsOneWidget);
    }
    expect(
      tester.getBottomLeft(key('project-header')).dy,
      lessThanOrEqualTo(tester.getTopLeft(key('tab-strip')).dy),
    );
    expect(key('focused-pane-$pane'), findsOneWidget);
    expect(key('session-${chat.pane}'), findsOneWidget);
    expect(jsonOf(rig.controller.document!), before);
    expect(rig.controller.agents.linkOf(chat.pane)!.sessionId, chat.session);
    expect(tester.element(key('surface-box-1')), same(surface));
    rig.surfaces.last.type(utf8.encode('pwd'));
    await tester.pump();
    expect(shell.written.single, utf8.encode('pwd'));
    expect(rig.link.closed, isEmpty);
    expect(rig.link.agentCloses, isEmpty);
  });

  uiTest('W8 First launch', (tester) async {
    final picker = FakePicker();
    final rig = await pumpRig(
      tester,
      _host(rows: [], selected: null),
      picker: picker,
      size: _wide,
    );
    expect(rig.controller.selectedWorkspace, isNull);
    expect(rig.layout.tabs, isEmpty);
    expect(_header('Scratch'), findsOneWidget);
    expect(_header(rig.controller.scratchPath!), findsOneWidget);
    expect(
      tester.getBottomLeft(find.text('Outside projects')).dy,
      lessThanOrEqualTo(tester.getTopLeft(key('scratch')).dy),
    );
    expect(
      tester.widget<FilledButton>(key('new-terminal')).onPressed,
      isNotNull,
    );
    for (final id in [
      for (final kind in ['claude-code', 'codex', 'omp']) 'new-agent-$kind',
      'header-branch',
      'sessions-toggle',
      'sessions-strip',
      'sessions-panel',
    ]) {
      expect(key(id), findsNothing);
    }
    for (final label in [
      'Claude Code',
      'Codex',
      'OMP',
      'New worktree',
      'Changes',
      'Files',
      'Planning',
      'Agents',
    ]) {
      expect(find.text(label), findsNothing);
    }
    await tester.tap(find.text('Open folder'));
    await flush(tester);
    expect(picker.calls, 1);
    expect(rig.link.agentStarts, isEmpty);
  });

  uiTest('W9 Unknown branch', (tester) async {
    final rig = await pumpRig(
      tester,
      _host(rows: [_main(), _child(branch: null)]),
      size: _wide,
    );
    expect(_header('trunk'), findsOneWidget);
    await _tap(tester, 'ws-child');
    expect(_header('trunk'), findsNothing);
    expect(_header('detached'), findsOneWidget);
    expect(_header('4f2c91a'), findsOneWidget);
    await _tap(tester, 'ws-root');
    rig.link.emitWorkspaceChanged(
      workspaceRecord(
        'root',
        label: 'engine',
        path: '/work/engine',
        availability: Availability.unavailable,
        reason: 'Git did not answer',
        seq: 2,
        generation: 2,
      ),
    );
    await flush(tester);
    expect(_header('trunk'), findsNothing);
    expect(_header('4f2c91a'), findsNothing);
    expect(
      _header(RegExp('not checked', caseSensitive: false)),
      findsOneWidget,
    );
    expect(find.textContaining('Git did not answer'), findsWidgets);
    expect(key('header-check-root'), findsOneWidget);
  });

  uiTest('W10 Empty unavailable folder', (tester) async {
    Future<void> checkLauncher({required bool enabled}) async {
      await tester.tap(key('add-tab'));
      await tester.pumpAndSettle();
      for (final id in [
        'launch-agent-chat',
        'launch-agent-profile',
        'launch-terminal',
        'launch-terminal-profile',
      ]) {
        expect(
          tester.widget<PopupMenuItem<String>>(key(id)).enabled,
          enabled,
          reason: id,
        );
      }
    }

    final host = _host(
      rows: [
        workspaceRecord(
          'root',
          availability: Availability.unavailable,
          reason: 'Git did not answer',
        ),
        workspaceRecord(
          'missing',
          availability: Availability.unavailable,
          reason: ErrorCode.targetUnavailable,
        ),
        workspaceRecord('ready'),
      ],
    );
    final rig = await pumpRig(tester, host, size: _wide);
    for (final row in host.records.take(2)) {
      await _tap(tester, 'ws-${row.id}');
      expect(rig.controller.selectedWorkspace, row.id);
      expect(
        tester.widget<FilledButton>(key('new-terminal')).onPressed,
        isNull,
      );
      expect(
        tester.widget<OutlinedButton>(key('new-agent-claude-code')).onPressed,
        isNull,
      );
      final missing = row.id == 'missing';
      expect(
        _header(missing ? 'folder not found' : 'repository not checked'),
        findsOneWidget,
      );
      final reason = missing ? 'not found' : row.reason!;
      expect(inside('empty-state', find.textContaining(reason)), findsWidgets);
      expect(key('header-check-${row.id}'), findsOneWidget);
      await checkLauncher(enabled: false);
      await tester.tapAt(Offset.zero);
      await tester.pumpAndSettle();
    }
    expect(host.opened, isEmpty);
    expect(host.agentStarts, isEmpty);
    await _tap(tester, 'ws-ready');
    expect(
      tester.widget<FilledButton>(key('new-terminal')).onPressed,
      isNotNull,
    );
    expect(
      tester.widget<OutlinedButton>(key('new-agent-claude-code')).onPressed,
      isNotNull,
    );
    await checkLauncher(enabled: true);
    await tester.tap(key('launch-agent-chat'));
    await tester.pumpAndSettle();
    expect(host.agentStarts.single.workspaceId, 'ready');
    await launch(tester);
    expect(host.opened, hasLength(1));
  });

  uiTest('W11 Plain, duplicate and unborn names', (tester) async {
    const plain = '/notes/tools';
    const nested = '/work/engine/modules/tools';
    await pumpRig(
      tester,
      _host(
        selected: 'notes',
        rows: [
          workspaceRecord('notes', path: plain, label: 'tools'),
          _main(),
          _main(id: 'nested', path: nested, name: 'tools'),
          _main(id: 'unborn', name: 'ledger', unborn: true),
        ],
      ),
      size: _wide,
    );
    expect(_header(plain), findsOneWidget);
    expect(_header('No repository'), findsOneWidget);
    expect(key('header-branch'), findsNothing);
    expect(key('fold-notes'), findsNothing);
    expect(inside('ws-notes', find.textContaining('notes')), findsOneWidget);
    expect(inside('ws-nested', find.textContaining('modules')), findsOneWidget);
    await _tap(tester, 'ws-nested');
    expect(_header(nested), findsOneWidget);
    expect(_header('inside engine'), findsOneWidget);
    expect(_header('trunk'), findsOneWidget);
    await _tap(tester, 'ws-unborn');
    expect(_header('trunk'), findsOneWidget);
    expect(_header('no commits'), findsOneWidget);
    expect(find.text('New worktree'), findsNWidgets(2));
    await _tap(tester, 'project-menu-unborn');
    await tester.pumpAndSettle();
    expect(find.textContaining('New worktree'), findsNWidgets(2));
  });

  uiTest('W12 Requests in several rows', (tester) async {
    final rig = await pumpRig(tester, _host(), size: _wide);
    final root = await _chat(tester, rig, 'root');
    final child = await _chat(tester, rig, 'child');
    final working = await _chat(tester, rig, 'folder');
    final folder = await _chat(tester, rig, 'folder');
    await _tap(tester, 'fold-child');
    await _tap(tester, 'fold-root');
    for (final chat in [root, child, folder]) {
      rig.link.agentState(chat.session, AgentState.waitingApproval);
      _request(rig, chat);
    }
    rig.link.agentState(working.session, AgentState.running);
    await tester.pump();
    _count('ws-waiting-root', 1);
    _count('hidden-waiting-root', 2);
    expect(key('hidden-working-root'), findsOneWidget);
    expect(_header('1 waiting'), findsOneWidget);
    expect(_header('1 agent working'), findsOneWidget);
    await _tap(tester, 'fold-root');
    _count('ws-waiting-child', 1);
    _count('hidden-waiting-child', 1);
    expect(key('hidden-working-child'), findsOneWidget);
    await _tap(tester, 'fold-child');
    for (final id in ['root', 'child', 'folder']) {
      _count('ws-waiting-$id', 1);
    }
    expect(key('ws-working-folder'), findsOneWidget);
    expect(key('hidden-waiting-root'), findsNothing);
    rig.controller.setSidebarCollapsed(true);
    await tester.pump();
    _count('expand-approval', 3);
    expect(rig.controller.selectedWorkspace, 'folder');
  });

  uiTest('W13 Host loss or chat failure', (tester) async {
    final rig = await pumpRig(tester, _host(), size: _wide);
    final failed = await _chat(tester, rig, 'child');
    final ended = await _chat(tester, rig, 'child');
    final lost = await _chat(tester, rig, 'child');
    for (final chat in [failed, ended, lost]) {
      rig.link.agentState(chat.session, AgentState.waitingApproval);
      _request(rig, chat);
    }
    await tester.pump();
    _count('ws-waiting-child', 3);
    expect(_header('3 waiting'), findsOneWidget);
    rig.link.agentState(failed.session, AgentState.failed, 2);
    await tester.pump();
    _count('ws-waiting-child', 2);
    expect(_header('2 waiting'), findsOneWidget);
    await _tap(tester, 'fold-root');
    _count('hidden-waiting-root', 2);
    rig.link.agentExit(ended.session, reason: AgentExitReason.ended);
    await flush(tester);
    _count('hidden-waiting-root', 1);
    expect(_header('1 waiting'), findsOneWidget);
    rig.controller.setSidebarCollapsed(true);
    await tester.pump();
    _count('expand-approval', 1);
    rig.controller.detach();
    await flush(tester);
    _count('expand-approval', 0);
    expect(key('header-waiting'), findsNothing);
    await _tap(tester, 'expand-sidebar');
    _count('hidden-waiting-root', 0);
    _count('ws-waiting-child', 0);
    expect(rig.link.agentReplies, isEmpty);
  });

  uiTest('W14 A request disappears', (tester) async {
    final rig = await pumpRig(tester, _host(), size: _wide);
    final chat = await _chat(tester, rig, 'folder');
    await _tap(tester, 'fold-root');
    rig.link.agentState(chat.session, AgentState.waitingApproval);
    _request(rig, chat, 'first');
    _request(rig, chat, 'second');
    await tester.pump();
    _count('hidden-waiting-root', 2);
    expect(_header('2 waiting'), findsOneWidget);
    final watched = {
      'header-working',
      'header-waiting',
      'project-header',
      'ws-status-watch-root',
      'hidden-waiting-root',
      'hidden-working-root',
      'expand-approval-watch',
      'session-${chat.pane}',
    };
    final rebuilt = <Key>[];
    final previous = debugOnRebuildDirtyWidget;
    debugOnRebuildDirtyWidget = (element, builtOnce) {
      previous?.call(element, builtOnce);
      final k = element.widget.key;
      if (k is ValueKey<String> && watched.contains(k.value)) {
        rebuilt.add(k);
      }
    };
    addTearDown(() => debugOnRebuildDirtyWidget = previous);

    Future<void> streamWithoutRebuild(String delta) async {
      rebuilt.clear();
      rig.link.agentEvent(
        chat.session,
        AgentEvent.text(AgentEventKind.agentText, delta),
      );
      await flush(tester);
      expect(
        rig.controller.agents.linkOf(chat.pane)!.transcript.plainText,
        contains(delta),
      );
      expect(rebuilt, isEmpty);
    }

    rig.link.agentResolvedSource.add(
      AgentPermissionResolvedParams(
        sessionId: chat.session,
        requestId: 'first',
        outcome: AgentPermissionOutcome.cancelled,
      ),
    );
    await tester.pump();
    _count('hidden-waiting-root', 1);
    expect(_header('1 waiting'), findsOneWidget);
    expect(rebuilt, contains(const Key('header-waiting')));
    await streamWithoutRebuild('waiting while folded');
    rig.controller.setSidebarCollapsed(true);
    await tester.pump();
    _count('expand-approval', 1);
    expect(key('expand-approval-watch'), findsOneWidget);
    await streamWithoutRebuild('waiting while collapsed');
    await rig.controller.agents.replyPermission(chat.pane, 'second', 'yes');
    rig.link.agentResolvedSource.add(
      AgentPermissionResolvedParams(
        sessionId: chat.session,
        requestId: 'second',
        outcome: AgentPermissionOutcome.selected,
        optionId: 'yes',
      ),
    );
    rig.link.agentState(chat.session, AgentState.running, 2);
    await flush(tester);
    _count('expand-approval', 0);
    expect(key('header-waiting'), findsNothing);
    expect(rig.link.agentReplies.single.requestId, 'second');
    await _tap(tester, 'expand-sidebar');
    _count('hidden-waiting-root', 0);
    expect(key('hidden-working-root'), findsOneWidget);
    expect(key('header-working'), findsOneWidget);
    await streamWithoutRebuild('working after answer');
  });

  uiTest('W15 Focus a split chat', (tester) async {
    final rig = await pumpRig(tester, _host(), size: _small);
    final other = await _chat(tester, rig, 'child');
    final left = await _chat(tester, rig, 'root');
    final right = await _chat(tester, rig, 'root');
    rig.controller.activateTab(left.tab);
    rig.controller.moveTabIntoSplit(right.tab, SplitDirection.horizontal);
    await rig.controller.launchTerminal();
    await flush(tester);
    expect(key('session-${other.pane}'), findsNothing);
    expect(key('session-${rig.layout.focusedPane}'), findsNothing);
    expect(
      rig.controller.paneTitle(rig.layout.pane(left.pane)!),
      rig.controller.paneTitle(rig.layout.pane(right.pane)!),
    );
    for (final (chat, position) in [(left, 'left'), (right, 'right')]) {
      final id = 'session-${chat.pane}';
      expect(inside(id, find.text('Claude Code · engine')), findsOneWidget);
      expect(
        inside(id, find.text('Claude Code · Tab 1 · $position')),
        findsOneWidget,
      );
      await _tap(tester, id);
      await tester.pump();
      expect(
        tester
            .widget<TextField>(key('agent-prompt-${chat.pane}'))
            .focusNode!
            .hasFocus,
        isTrue,
      );
      expect(rig.layout.activeTab, left.tab);
      expect(rig.layout.focusedPane, chat.pane);
      expect(key('focused-pane-${chat.pane}'), findsOneWidget);
      expect(tester.widget<Semantics>(key(id)).properties.selected, isTrue);
      expect(rig.controller.agents.linkOf(chat.pane)!.sessionId, chat.session);
    }
    expect(rig.layout.active!.panes.map((p) => p.id), [left.pane, right.pane]);
    expect(rig.link.agentStarts, hasLength(3));
    expect(rig.link.agentContinues, isEmpty);
    expect(rig.link.agentCloses, isEmpty);
  });

  uiTest('W16 Small window with mixed chat states', (tester) async {
    const project = 'engine-desktop-experiments-with-very-long-name';
    const checkout = 'very-long-branch-name-for-the-session-panel-rewrite';
    const branch = 'feat/$checkout';
    final host = _host(
      rows: [
        _main(name: project),
        _child(name: checkout, branch: branch),
      ],
      selected: 'child',
      tabs: [
        tabOf(
          'restored',
          paneOf(
            'missing',
            ws: 'child',
            kind: 'agent-chat',
            item: 'missing-item',
            state: {
              'sessionId': 'saved',
              'runtimeName': 'OMP',
              'runtimeKind': 'omp',
            },
          ),
        ),
      ],
    );
    host.agentRecordMap['saved'] = const AgentRecord(
      known: true,
      workspaceAvailable: true,
      workspace: 'child',
    );
    final rig = await pumpRig(tester, host, size: const Size(1024, 640));
    final ended = await _chat(tester, rig, 'child');
    host.agentExit(ended.session, reason: AgentExitReason.ended);
    await flush(tester);
    final waiting = await _chat(tester, rig, 'child');
    host.agentState(waiting.session, AgentState.waitingApproval);
    _request(rig, waiting);
    final live = await _chat(tester, rig, 'child');
    host.agentState(live.session, AgentState.running);
    await tester.pump();
    // 1024 px: Sessions does not fit beside the centre and opens from its
    // rail over it.
    expect(key('sessions-panel'), findsNothing);
    await _tap(tester, 'sessions-toggle');
    expect(key('sessions-strip'), findsOneWidget);
    expect(key('sessions-heading'), findsNothing);
    expect(inside('panel-float', key('sessions-panel')), findsOneWidget);
    expect(_header('1 waiting'), findsOneWidget);
    expect(_header('1 agent working'), findsOneWidget);
    // Text of different sizes can share a line; count overlapping bands,
    // not exact baselines. Only names may truncate, never activity.
    final lines = <double>[];
    for (final text in tester.renderObjectList<RenderParagraph>(
      inside('project-header', find.byType(RichText)),
    )) {
      final top = text.localToGlobal(Offset.zero).dy;
      final bottom = text.localToGlobal(Offset(0, text.size.height)).dy;
      if (!lines.any((y) => top <= y && y <= bottom)) {
        lines.add((top + bottom) / 2);
      }
    }
    expect(lines.length, inInclusiveRange(1, 2));
    for (final label in ['1 waiting', '1 agent working']) {
      final text = tester.renderObject<RenderParagraph>(_header(label));
      expect(text.didExceedMaxLines, isFalse, reason: label);
    }
    for (final (id, name) in [
      ('ws-root', project),
      ('ws-child', checkout),
      ('project-header', branch),
      ('tab-${live.tab}', rig.controller.tabTitle(rig.layout.active!)),
      (
        'session-${live.pane}',
        rig.controller.paneTitle(rig.layout.pane(live.pane)!),
      ),
    ]) {
      expect(
        inside(id, find.byTooltip(RegExp(RegExp.escape(name)))),
        findsWidgets,
      );
    }
    var y = 0.0;
    for (final (pane, status) in [
      ('missing', 'Unavailable'),
      (ended.pane, 'Ended'),
      (waiting.pane, 'Waiting for approval'),
      (live.pane, 'Running'),
    ]) {
      final id = 'session-$pane';
      expect(inside(id, find.text(status)), findsOneWidget);
      expect(
        inside(
          id,
          find.textContaining(pane == 'missing' ? 'OMP' : 'Claude Code'),
        ),
        findsWidgets,
      );
      final next = tester.getTopLeft(key(id)).dy;
      expect(next, greaterThan(y));
      y = next;
      expect(
        tester.widget<Semantics>(key(id)).properties.selected,
        pane == live.pane,
      );
    }
    expect(
      inside(
        'session-missing',
        find.textContaining(
          RegExp(
            'not installed|not available|not supported',
            caseSensitive: false,
          ),
        ),
      ),
      findsWidgets,
    );
    await _tap(tester, 'session-${ended.pane}');
    expect(rig.layout.focusedPane, ended.pane);
    expect(host.agentContinues, isEmpty);
    expect(host.agentStarts, hasLength(3));
  });

  uiTest('W17 Closed chat', (tester) async {
    final rig = await pumpRig(tester, _host(), size: _small);
    final first = await _chat(tester, rig, 'root');
    final second = await _chat(tester, rig, 'root');
    for (final chat in [first, second]) {
      rig.link.agentExit(chat.session, reason: AgentExitReason.ended);
    }
    await rig.controller.launchTerminal();
    await flush(tester);
    final terminal = rig.layout.focusedPane;
    for (final chat in [first, second]) {
      final row = key('session-${chat.pane}');
      expect(row, findsOneWidget);
      final gesture = await tester.startGesture(tester.getCenter(row));
      await rig.controller.requestClose([chat.pane], (_) async => true);
      expect(rig.layout.pane(chat.pane), isNull);
      await gesture.up();
      await tester.pump();
      expect(row, findsNothing);
      expect(rig.layout.focusedPane, terminal);
    }
    expect(
      inside('sessions-panel', find.text('No chats open here.')),
      findsOneWidget,
    );
    expect(rig.link.agentContinues, isEmpty);
    expect(rig.link.agentStarts, hasLength(2));
  });

  uiTest('W20 Width boundary', (tester) async {
    // With default widths Sessions fits beside the centre down to 1040 px:
    // Projects 200, Sessions 240 and the 600 px centre.
    const fits = Size(1040, 900);
    const rail = Size(1039, 900);
    final rig = await pumpRig(tester, _host(), size: fits);
    final chat = await _chat(tester, rig, 'child');
    await rig.controller.launchTerminal();
    await flush(tester);
    final terminal = rig.layout.focusedPane;
    final shell = rig.link.lastTerminal;
    final surface = tester.element(key('surface-box-1'));
    for (final hidden in [false, true]) {
      if (hidden) await _tap(tester, 'sessions-toggle');
      expect(key('sessions-heading'), hidden ? findsNothing : findsOneWidget);
      expect(key('sessions-strip'), findsNothing);
      tester.view.physicalSize = rail;
      await tester.pump();
      expect(key('sessions-strip'), findsOneWidget);
      expect(key('sessions-heading'), findsNothing);
      expect(key('sessions-panel'), findsNothing);
      await _tap(tester, 'sessions-toggle');
      expect(inside('panel-float', key('sessions-panel')), findsOneWidget);
      expect(key('session-${chat.pane}'), findsOneWidget);
      expect(key('sessions-strip'), findsOneWidget);
      expect(key('sessions-heading'), findsNothing);
      if (!hidden) {
        await _tap(tester, 'sessions-toggle');
        expect(key('sessions-panel'), findsNothing);
      }
      tester.view.physicalSize = fits;
      await tester.pump();
      expect(key('panel-float'), findsNothing);
      expect(key('sessions-strip'), findsNothing);
      expect(key('sessions-panel'), hidden ? findsNothing : findsOneWidget);
      expect(rig.controller.panelHidden('child'), hidden);
      expect(rig.controller.selectedWorkspace, 'child');
      expect(rig.layout.focusedPane, terminal);
      expect(tester.element(key('surface-box-1')), same(surface));
      expect(rig.controller.agents.linkOf(chat.pane)!.sessionId, chat.session);
    }
    await _tap(tester, 'ws-root');
    expect(key('sessions-panel'), findsOneWidget);
    await _tap(tester, 'ws-child');
    expect(key('sessions-panel'), findsNothing);
    await flush(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await tester.pump();
    expect(shell.written.single, utf8.encode('key:A'));
    expect(rig.link.closed, isEmpty);
    expect(rig.link.agentCloses, isEmpty);
  });

  uiTest('W21 No rail beside an open panel', (tester) async {
    final rig = await pumpRig(tester, _host(), size: const Size(1266, 710));
    await _chat(tester, rig, 'root');
    for (final hidden in [false, true]) {
      if (hidden) await _tap(tester, 'sessions-toggle');
      expect(key('sessions-panel'), hidden ? findsNothing : findsOneWidget);
      expect(key('sessions-strip'), findsNothing);
      expect(find.text('Panel'), hidden ? findsOneWidget : findsNothing);
    }
    await flush(tester);
  });

  group('small window', () {
    uiTest('G1 the owner small window', (tester) async {
      await _panels(tester, _small);
      expect((_sidebarW, _sessionsW, _centreW), (240, 292, 738));
      expect(key('sessions-strip'), findsNothing);
      await _settleSaves(tester);
    });

    uiTest('G3 both panels on rails', (tester) async {
      final rig = await _panels(tester, const Size(800, 600));
      expect(key('sidebar'), findsNothing);
      expect(key('expand-sidebar'), findsOneWidget);
      expect(key('sessions-strip'), findsOneWidget);
      expect(key('sessions-panel'), findsNothing);
      expect(_centreW, 712);
      expect(rig.controller.document!.sidebarCollapsed, isFalse);
      await _settleSaves(tester);
    });

    uiTest('G4 saved widths survive a small window', (tester) async {
      final rig = await _panels(
        tester,
        const Size(1920, 900),
        widths: const PanelWidths(sidebar: 400, sessions: 500),
      );
      final surface = _surface(tester);
      await _resize(tester, const Size(1100, 900));
      expect((_sidebarW, _sessionsW), (260, 240));
      await _resize(tester, const Size(1920, 900));
      expect((_sidebarW, _sessionsW), (400, 500));
      await _settleSaves(tester);
      expect(rig.link.saves, isEmpty);
      expect(_surface(tester), same(surface));
    });

    uiTest('G5 Scratch in a small window', (tester) async {
      final rig = await _panels(
        tester,
        const Size(820, 600),
        selected: null,
        terminal: false,
      );
      expect(rig.controller.selectedWorkspace, isNull);
      expect(key('sessions-strip'), findsNothing);
      expect(key('sessions-panel'), findsNothing);
      expect((_sidebarW, _centreW), (220, 600));
      await _settleSaves(tester);
    });
  });

  group('panel edges', () {
    uiTest('R1 drag the sidebar wider', (tester) async {
      final rig = await _panels(tester, const Size(1920, 900));
      final surface = _surface(tester);
      final pane = rig.layout.focusedPane;
      expect(_sidebarW, 272);
      final centre = _centreW;
      await _drag(tester, 'sidebar', 88);
      expect(_sidebarW, 360);
      expect(_centreW, centre - 88);
      expect(rig.controller.panelWidth(PanelSide.sidebar), 360);
      expect(rig.controller.selectedWorkspace, 'root');
      expect(rig.layout.focusedPane, pane);
      expect(_surface(tester), same(surface));
      await _settleSaves(tester);
      expect(rig.link.panelWidths?.sidebar, 360);
      await _settleSaves(tester);
    });

    uiTest('R3 drag stopped by the centre minimum', (tester) async {
      final rig = await _panels(
        tester,
        const Size(1440, 900),
        widths: const PanelWidths(sidebar: 272),
      );
      final surface = _surface(tester);
      await _drag(tester, 'sessions', -1000);
      expect(_sessionsW, 560);
      expect(rig.controller.panelWidth(PanelSide.sessions), 560);
      await _resize(tester, const Size(1300, 900));
      rig.controller.setPanelWidth(PanelSide.sessions, null);
      await tester.pump();
      await _drag(tester, 'sessions', -1000);
      expect(_sessionsW, 428);
      expect(_centreW, 600);
      expect(_surface(tester), same(surface));
      await _settleSaves(tester);
    });

    uiTest('R4 drag does not push the other panel', (tester) async {
      final rig = await _panels(
        tester,
        const Size(1300, 900),
        widths: const PanelWidths(sidebar: 272, sessions: 340),
      );
      final surface = _surface(tester);
      await _drag(tester, 'sidebar', 208);
      expect((_sidebarW, _sessionsW, _centreW), (360, 340, 600));
      rig.controller.setPanelWidth(PanelSide.sidebar, 272);
      await tester.pump();
      await _drag(tester, 'sessions', -400);
      expect((_sidebarW, _sessionsW, _centreW), (272, 428, 600));
      expect(_surface(tester), same(surface));
      await _settleSaves(tester);
    });

    uiTest('R5 squeezed panel grows back during a drag', (tester) async {
      final rig = await _panels(
        tester,
        const Size(1100, 900),
        widths: const PanelWidths(sidebar: 400, sessions: 500),
      );
      final surface = _surface(tester);
      expect((_sidebarW, _sessionsW), (260, 240));
      final gesture = await _grab(tester, 'sidebar');
      await gesture.moveBy(const Offset(-40, 0));
      await tester.pump();
      expect((_sidebarW, _sessionsW, _centreW), (220, 280, 600));
      // Going back never narrows Sessions again: Projects stops where
      // Sessions' widest width in this drag leaves the centre its minimum.
      await gesture.moveBy(const Offset(40, 0));
      await tester.pump();
      expect((_sidebarW, _sessionsW, _centreW), (220, 280, 600));
      // The tip says the pointer is at this drag's stop.
      expect(_tip('sidebar'), '220 px  max for this window');
      await gesture.moveBy(const Offset(-60, 0));
      await tester.pump();
      expect((_sidebarW, _sessionsW, _centreW), (200, 300, 600));
      await gesture.moveBy(const Offset(20, 0));
      await tester.pump();
      expect((_sidebarW, _sessionsW, _centreW), (200, 300, 600));
      await gesture.up();
      await tester.pump();
      expect(rig.controller.panelWidth(PanelSide.sidebar), 200);
      expect(rig.controller.panelWidth(PanelSide.sessions), 500);
      expect(_surface(tester), same(surface));
      await _settleSaves(tester);
    });

    uiTest('R6 drag below the minimum', (tester) async {
      final rig = await _panels(tester, const Size(1920, 900));
      final surface = _surface(tester);
      await _drag(tester, 'sidebar', -112);
      expect(_sidebarW, 200);
      expect(_surface(tester), same(surface));
      expect(rig.controller.document!.sidebarCollapsed, isFalse);
      expect(rig.controller.panelWidth(PanelSide.sidebar), 200);
      await _settleSaves(tester);
    });

    uiTest('R7 reset by double-click', (tester) async {
      final rig = await _panels(
        tester,
        const Size(1920, 900),
        widths: const PanelWidths(sessions: 500),
      );
      final surface = _surface(tester);
      expect(_sessionsW, 500);
      await tester.tap(key('sessions-edge'));
      await tester.pump(kDoubleTapMinTime);
      await tester.tap(key('sessions-edge'));
      await tester.pump(kDoubleTapTimeout);
      expect(_sessionsW, 340);
      expect(rig.controller.panelWidth(PanelSide.sessions), isNull);
      expect(_surface(tester), same(surface));
      await _settleSaves(tester);
    });
  });

  group('release to collapse', () {
    uiTest('C1 release to collapse Projects', (tester) async {
      final rig = await _panels(
        tester,
        const Size(1920, 900),
        widths: const PanelWidths(sidebar: 272),
      );
      final surface = _surface(tester);
      final gesture = await _grab(tester, 'sidebar');
      await gesture.moveBy(const Offset(-152, 0));
      await tester.pump();
      expect(key('sidebar-edge-line'), findsOneWidget);
      await gesture.up();
      await tester.pump();
      expect(rig.controller.document!.sidebarCollapsed, isTrue);
      expect(key('sidebar'), findsNothing);
      expect(rig.controller.panelWidth(PanelSide.sidebar), 272);
      await _tap(tester, 'expand-sidebar');
      expect(_sidebarW, 272);
      expect(_surface(tester), same(surface));
      await _settleSaves(tester);
    });

    uiTest('C2 release to hide Sessions', (tester) async {
      final rig = await _panels(tester, const Size(1920, 900));
      final surface = _surface(tester);
      await _drag(tester, 'sessions', 190);
      expect(rig.controller.panelHidden('root'), isTrue);
      expect(rig.controller.panelHidden('child'), isFalse);
      expect(key('sessions-panel'), findsNothing);
      expect(find.text('Panel'), findsOneWidget);
      expect(rig.controller.panelWidth(PanelSide.sessions), isNull);
      await tester.tap(find.text('Panel'));
      await tester.pump();
      expect(_sessionsW, 340);
      expect(_surface(tester), same(surface));
      await _settleSaves(tester);
    });

    uiTest('C3 release to close a floating panel', (tester) async {
      final rig = await _panels(tester, const Size(1024, 640));
      final surface = _surface(tester);
      await _tap(tester, 'sessions-toggle');
      expect(key('panel-float'), findsOneWidget);
      expect(_sessionsW, 292);
      await _drag(tester, 'sessions', 142);
      expect(key('panel-float'), findsNothing);
      expect(rig.controller.panelHidden('root'), isFalse);
      expect(rig.controller.panelWidth(PanelSide.sessions), isNull);
      await _settleSaves(tester);
      expect(rig.link.saves, isEmpty);
      expect(_surface(tester), same(surface));
      await _settleSaves(tester);
    });

    uiTest('hiding inline Sessions gives Projects its width back', (
      tester,
    ) async {
      final rig = await _panels(
        tester,
        const Size(1100, 900),
        widths: const PanelWidths(sidebar: 400, sessions: 500),
      );
      final surface = _surface(tester);
      expect((_sidebarW, _sessionsW), (260, 240));
      await _tap(tester, 'sessions-toggle');
      expect(rig.controller.panelHidden('root'), isTrue);
      expect(_sidebarW, 400);
      expect(_centreW, 1100 - 400);
      expect(_surface(tester), same(surface));
      await _settleSaves(tester);
    });

    uiTest("C4 release to close a preview's Sessions", (tester) async {
      final rig = await _panels(
        tester,
        const Size(1920, 900),
        discovery: const [
          ProjectListEntry(handle: 'checkout-linked', path: '/work/linked'),
        ],
      );
      final surface = _surface(tester);
      final pages = rig.controller.projectPages('root')!;
      await pages.load(0);
      rig.link.projectOpenAnswers.add(
        RpcException(ErrorCode.workspaceCap, 'At capacity'),
      );
      await rig.controller.openDiscovery(pages, pages.entryAt(0)!);
      await tester.pump();
      expect(rig.controller.notOpened, isNotNull);
      expect(key('sessions-panel'), findsOneWidget);
      await _drag(tester, 'sessions', 190);
      expect(key('sessions-panel'), findsNothing);
      expect(rig.controller.panelHidden('root'), isFalse);
      await _tap(tester, 'ws-root');
      expect(rig.controller.notOpened, isNull);
      expect(key('sessions-panel'), findsOneWidget);
      expect(_surface(tester), same(surface));
      await _settleSaves(tester);
    });

    uiTest('C5 Escape cancels a drag', (tester) async {
      final rig = await _panels(tester, const Size(1920, 900));
      final surface = _surface(tester);
      for (final dx in [128.0, -200.0]) {
        final gesture = await _grab(tester, 'sidebar');
        await gesture.moveBy(Offset(dx, 0));
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
        expect(_sidebarW, 272);
        await gesture.up();
        await tester.pump();
        expect(_sidebarW, 272);
      }
      expect(rig.controller.document!.sidebarCollapsed, isFalse);
      expect(rig.controller.panelWidth(PanelSide.sidebar), isNull);
      await _settleSaves(tester);
      expect(rig.link.saves, isEmpty);
      expect(_surface(tester), same(surface));
      await _settleSaves(tester);
    });

    for (final escape in [false, true]) {
      uiTest('C8 a drag from a typing composer gives it the keyboard back '
          '(${escape ? 'Escape' : 'release'})', (tester) async {
        final rig = await _panels(
          tester,
          const Size(1920, 900),
          terminal: false,
        );
        final chat = await _chat(tester, rig, 'root');
        final prompt = rig.controller.agents.linkOf(chat.pane)!.promptFocus;
        await tester.tap(key('agent-prompt-${chat.pane}'));
        await tester.pump();
        expect(FocusManager.instance.primaryFocus, prompt);
        final gesture = await _grab(tester, 'sidebar');
        // A frame between pointer down and the move: tap-outside handling
        // has run before the drag starts.
        await tester.pump();
        await gesture.moveBy(const Offset(60, 0));
        await tester.pump();
        expect(_sidebarW, 332);
        if (escape) {
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pump();
        }
        await gesture.up();
        await tester.pump();
        await tester.pump();
        expect(_sidebarW, escape ? 272 : 332);
        expect(FocusManager.instance.primaryFocus, prompt);
        // Text reaches only a field that holds the input connection.
        tester.testTextInput.enterText('a');
        await tester.pump();
        expect(
          tester
              .widget<TextField>(key('agent-prompt-${chat.pane}'))
              .controller
              ?.text,
          'a',
        );
        await _settleSaves(tester);
      });
    }

    group('a press on a panel target and a typing composer', () {
      for (final p in _presses) {
        uiTest(p.name, (tester) async {
          final rig = await _panels(
            tester,
            p.size,
            widths: p.widths,
            terminal: false,
          );
          final typing = await _typing(tester, rig);
          await p.before?.call(tester, rig);
          expect(FocusManager.instance.primaryFocus, typing.prompt);
          await p.press(tester, rig);
          final focus = FocusManager.instance.primaryFocus;
          switch (p.after) {
            case _After.composer:
              expect(focus, typing.prompt);
              expect(_draft(tester, typing.pane), 'draft');
              // Text reaches only a field that holds the input connection.
              tester.testTextInput.enterText('draft more');
              await tester.pump();
              expect(_draft(tester, typing.pane), 'draft more');
            case _After.projectsRail:
              expect(_buttonFocus('expand-sidebar')!.hasFocus, isTrue);
              expect(_draft(tester, typing.pane), 'draft');
            case _After.sessionsRail:
              expect(focus?.debugLabel, 'Sessions rail');
              expect(_draft(tester, typing.pane), 'draft');
            case _After.centre:
              expect(_draft(tester, typing.pane), 'draft');
          }
          await _settleSaves(tester);
        });
      }
    });

    uiTest('C6 panel removed mid-drag', (tester) async {
      final rig = await _panels(
        tester,
        const Size(1920, 900),
        widths: const PanelWidths(sessions: 400),
      );
      final surface = _surface(tester);
      final shell = rig.link.lastTerminal;
      final before = FocusManager.instance.primaryFocus;
      expect(_focusInside('central-area'), isTrue);
      final gesture = await _grab(tester, 'sessions');
      await gesture.moveBy(const Offset(-60, 0));
      await tester.pump();
      expect(_sessionsW, 460);
      expect(
        FocusManager.instance.primaryFocus,
        Focus.of(tester.element(key('sessions-edge'))),
      );
      await _resize(tester, const Size(1000, 900));
      expect(key('sessions-strip'), findsOneWidget);
      await gesture.moveBy(const Offset(-20, 0));
      await gesture.up();
      await tester.pump();
      await _resize(tester, const Size(1920, 900));
      expect(_sessionsW, 400);
      expect(rig.controller.panelWidth(PanelSide.sessions), 400);
      await _settleSaves(tester);
      expect(rig.link.saves, isEmpty);
      expect(_surface(tester), same(surface));
      // The drag took focus to the edge; with the edge gone, the terminal
      // that had it gets it back.
      expect(FocusManager.instance.primaryFocus, before);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
      await tester.pump();
      expect(shell.written.last, utf8.encode('key:A'));
      await _settleSaves(tester);
    });

    uiTest('C9 a float that closes mid-drag leaves Escape with the drag', (
      tester,
    ) async {
      final rig = await _panels(tester, const Size(1024, 640));
      await _tap(tester, 'sessions-toggle');
      expect(key('panel-float'), findsOneWidget);
      final gesture = await _grab(tester, 'sidebar');
      await gesture.moveBy(const Offset(20, 0));
      await tester.pump();
      final edge = Focus.of(tester.element(key('sidebar-edge')));
      expect(FocusManager.instance.primaryFocus, edge);
      // Sessions now fits beside the centre, so its float closes.
      await _resize(tester, const Size(1040, 640));
      await tester.pump();
      expect(key('panel-float'), findsNothing);
      expect(FocusManager.instance.primaryFocus, edge);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await gesture.up();
      await tester.pump();
      expect(rig.controller.panelWidth(PanelSide.sidebar), isNull);
      await _settleSaves(tester);
      expect(rig.link.saves, isEmpty);
    });

    uiTest('C7 floating edge replaced mid-drag', (tester) async {
      final rig = await _panels(tester, const Size(1024, 640));
      final surface = _surface(tester);
      await _tap(tester, 'sessions-toggle');
      final gesture = await _grab(tester, 'sessions');
      await gesture.moveBy(const Offset(-40, 0));
      await tester.pump();
      await _resize(tester, const Size(1040, 640));
      expect(key('panel-float'), findsNothing);
      expect((_sidebarW, _sessionsW), (200, 240));
      await gesture.moveBy(const Offset(-20, 0));
      await gesture.up();
      await tester.pump();
      expect(rig.controller.panelWidth(PanelSide.sessions), isNull);
      await _settleSaves(tester);
      expect(rig.link.saves, isEmpty);
      expect(_surface(tester), same(surface));
      await _settleSaves(tester);
    });
  });

  group('saved widths in the page', () {
    uiTest('S2 switching folders keeps the widths', (tester) async {
      final rig = await _panels(
        tester,
        const Size(1920, 900),
        widths: const PanelWidths(sidebar: 360, sessions: 300),
      );
      final centre = _centreW;
      final surface = _surface(tester);
      await _tap(tester, 'ws-child');
      expect(rig.controller.selectedWorkspace, 'child');
      expect((_sidebarW, _sessionsW, _centreW), (360, 300, centre));
      await _tap(tester, 'ws-root');
      expect((_sidebarW, _sessionsW, _centreW), (360, 300, centre));
      expect(_surface(tester), same(surface));
      await _settleSaves(tester);
    });

    uiTest('S3 layout from before this change', (tester) async {
      final rig = await _panels(tester, const Size(1920, 900));
      expect((_sidebarW, _sessionsW), (272, 340));
      expect(rig.controller.panelWidth(PanelSide.sidebar), isNull);
      expect(rig.controller.panelWidth(PanelSide.sessions), isNull);
      await _settleSaves(tester);
    });

    uiTest('S7 out-of-range saved width', (tester) async {
      final rig = await _panels(
        tester,
        const Size(1920, 900),
        widths: const PanelWidths(sidebar: 900),
      );
      expect(_sidebarW, 480);
      await _settleSaves(tester);
      expect(rig.controller.panelWidth(PanelSide.sidebar), 900);
      expect(rig.link.saves, isEmpty);
      await _settleSaves(tester);
    });
  });

  group('floating panels', () {
    uiTest('F1 open Sessions over the chat', (tester) async {
      final rig = await _panels(tester, const Size(1024, 640));
      final surface = _surface(tester);
      expect(_centreW, 740);
      await _tap(tester, 'sessions-toggle');
      expect(key('panel-float'), findsOneWidget);
      expect(_sessionsW, 292);
      expect(_centreW, 740);
      expect(
        tester.widget<IconButton>(key('sessions-toggle')).isSelected,
        isTrue,
      );
      expect(rig.controller.panelHidden('root'), isFalse);
      expect(_surface(tester), same(surface));
      await _settleSaves(tester);
      expect(rig.link.saves, isEmpty);
    });

    uiTest('F2 choose a chat from the floating panel', (tester) async {
      final rig = await _panels(tester, const Size(1024, 640));
      final first = await _chat(tester, rig, 'root');
      await _chat(tester, rig, 'root');
      await _tap(tester, 'sessions-toggle');
      await _tap(tester, 'session-${first.pane}');
      await tester.pump();
      expect(key('panel-float'), findsNothing);
      expect(rig.layout.focusedPane, first.pane);
      expect(
        tester
            .widget<TextField>(key('agent-prompt-${first.pane}'))
            .focusNode!
            .hasFocus,
        isTrue,
      );
      await _settleSaves(tester);
    });

    uiTest('F4 resize a floating panel', (tester) async {
      final rig = await _panels(tester, const Size(1024, 640));
      await _tap(tester, 'sessions-toggle');
      await _focusEdge(tester, 'sessions');
      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.pump();
      expect(_sessionsW, 560);
      expect(rig.controller.panelWidth(PanelSide.sessions), 560);
      await _resize(tester, const Size(800, 600));
      for (final (side, toggle, max) in [
        ('sidebar', 'expand-sidebar', 480.0),
        ('sessions', 'sessions-toggle', 552.0),
      ]) {
        rig.controller.setPanelWidth(PanelSide.values.byName(side), null);
        await _tap(tester, toggle);
        expect(key('panel-float'), findsOneWidget);
        await _focusEdge(tester, side);
        await tester.sendKeyEvent(LogicalKeyboardKey.end);
        await tester.pump();
        expect(tester.getSize(key('panel-float')).width, max);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
      }
      await _resize(tester, const Size(400, 600));
      await _tap(tester, 'sessions-toggle');
      await _focusEdge(tester, 'sessions');
      for (final k in [
        LogicalKeyboardKey.end,
        LogicalKeyboardKey.arrowLeft,
        LogicalKeyboardKey.arrowRight,
        LogicalKeyboardKey.home,
      ]) {
        await tester.sendKeyEvent(k);
        await tester.pump();
        expect(tester.getSize(key('panel-float')).width, 240);
      }
      await _settleSaves(tester);
    });

    uiTest('F5 open a collapsed sidebar that cannot expand', (tester) async {
      final rig = await _panels(tester, const Size(800, 600));
      rig.controller.setSidebarCollapsed(true);
      await tester.pump();
      await _tap(tester, 'expand-sidebar');
      expect(key('panel-float'), findsOneWidget);
      expect(inside('panel-float', key('sidebar')), findsOneWidget);
      expect(rig.controller.document!.sidebarCollapsed, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(key('panel-float'), findsNothing);
      await _resize(tester, const Size(1920, 900));
      expect(rig.controller.document!.sidebarCollapsed, isTrue);
      expect(key('sidebar'), findsNothing);
      await _settleSaves(tester);
    });

    uiTest('F6 expand a collapsed sidebar that fits', (tester) async {
      final rig = await _panels(tester, const Size(1920, 900));
      rig.controller.setSidebarCollapsed(true);
      await tester.pump();
      final centre = _centreW;
      await _tap(tester, 'expand-sidebar');
      expect(key('panel-float'), findsNothing);
      expect(_sidebarW, 272);
      expect(_centreW, centre - 272 + 44);
      expect(rig.controller.document!.sidebarCollapsed, isFalse);
      await _settleSaves(tester);
      expect(rig.link.saves.last.layout['sidebarCollapsed'], isFalse);
    });
  });

  group('floating panel close and focus', () {
    uiTest('H1 Escape closes the floating panel', (tester) async {
      final rig = await _panels(tester, const Size(800, 600));
      await _tap(tester, 'expand-sidebar');
      expect(key('panel-float'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(key('panel-float'), findsNothing);
      expect(_buttonFocus('expand-sidebar')!.hasFocus, isTrue);
      expect(rig.controller.selectedWorkspace, 'root');
      await _settleSaves(tester);
    });

    uiTest('H2 window grows while a panel floats', (tester) async {
      final rig = await _panels(tester, const Size(1024, 640));
      final shell = rig.link.lastTerminal;
      await _tap(tester, 'sessions-toggle');
      await _resize(tester, const Size(1920, 900));
      expect(key('panel-float'), findsNothing);
      expect(key('sessions-heading'), findsOneWidget);
      await flush(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
      await tester.pump();
      expect(shell.written.last, utf8.encode('key:A'));
      await _settleSaves(tester);
    });

    uiTest('H3 choose an empty folder from the floating sidebar', (
      tester,
    ) async {
      final rig = await _panels(tester, const Size(800, 600));
      await _tap(tester, 'expand-sidebar');
      await _tap(tester, 'ws-child');
      await tester.pump();
      expect(key('panel-float'), findsNothing);
      expect(rig.controller.selectedWorkspace, 'child');
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'centre');
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(_focusInside('central-area'), isTrue);
      await _settleSaves(tester);
    });

    for (final capacity in [false, true]) {
      uiTest('H9 a discovered folder that opens late from the floating sidebar '
          '(${capacity ? 'capacity preview' : 'empty folder'})', (
        tester,
      ) async {
        final rig = await _panels(
          tester,
          const Size(800, 600),
          discovery: const [
            ProjectListEntry(handle: 'checkout-new', path: '/work/new'),
          ],
        );
        await rig.controller.projectPages('root')!.load(0);
        await _tap(tester, 'expand-sidebar');
        expect(key('panel-float'), findsOneWidget);
        final gate = rig.link.projectOpenGate = Completer<void>();
        rig.link.projectOpenAnswers.add(
          capacity
              ? RpcException(ErrorCode.workspaceCap, 'At capacity')
              : ProjectOpenResult(
                  workspace: workspaceRecord(
                    'new',
                    membership: const ProjectMembership(
                      group: 'root',
                      repository: 'root',
                      checkout: 'checkout-new',
                      kind: ProjectRowKind.worktree,
                      branch: 'new',
                    ),
                  ),
                  existing: false,
                  cleanupRevision: 1,
                ),
        );
        await _tap(tester, 'discovery-checkout-new');
        // The host answers frames later.
        await tester.pump();
        await tester.pump();
        gate.complete();
        await flush(tester);
        expect(key('panel-float'), findsNothing);
        if (capacity) {
          expect(rig.controller.notOpened, isNotNull);
        } else {
          expect(rig.controller.selectedWorkspace, 'new');
        }
        expect(FocusManager.instance.primaryFocus?.debugLabel, 'centre');
        await _settleSaves(tester);
      });
    }

    uiTest("H4 window grows while an empty folder's Sessions floats", (
      tester,
    ) async {
      await _panels(
        tester,
        const Size(1024, 640),
        selected: 'child',
        terminal: false,
      );
      await _tap(tester, 'sessions-toggle');
      await _resize(tester, const Size(1920, 900));
      expect(key('panel-float'), findsNothing);
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'centre');
      await _settleSaves(tester);
    });

    uiTest('H5 window grows while a collapsed sidebar floats', (tester) async {
      for (final dragging in [false, true]) {
        final rig = await _panels(tester, const Size(800, 600));
        rig.controller.setSidebarCollapsed(true);
        await _settleSaves(tester);
        rig.link.saves.clear();
        await _tap(tester, 'expand-sidebar');
        TestGesture? gesture;
        if (dragging) {
          gesture = await _grab(tester, 'sidebar');
          await gesture.moveBy(const Offset(60, 0));
          await tester.pump();
        }
        await _resize(tester, const Size(1920, 900));
        expect(key('panel-float'), findsNothing);
        expect(key('sidebar'), findsNothing);
        expect(rig.controller.document!.sidebarCollapsed, isTrue);
        await tester.pump();
        expect(_buttonFocus('expand-sidebar')!.hasFocus, isTrue);
        if (gesture != null) {
          await gesture.up();
          await tester.pump();
        }
        expect(rig.controller.panelWidth(PanelSide.sidebar), isNull);
        await _settleSaves(tester);
        expect(rig.link.saves, isEmpty);
        await tester.pumpWidget(const SizedBox());
      }
    });

    uiTest('H6 Escape during a drag on a floating edge', (tester) async {
      final rig = await _panels(
        tester,
        const Size(1024, 640),
        widths: const PanelWidths(sessions: 340),
      );
      await _tap(tester, 'sessions-toggle');
      final gesture = await _grab(tester, 'sessions');
      await gesture.moveBy(const Offset(-80, 0));
      await tester.pump();
      expect(_sessionsW, 420);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(key('panel-float'), findsOneWidget);
      expect(_sessionsW, 340);
      await gesture.up();
      await tester.pump();
      expect(_sessionsW, 340);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(key('panel-float'), findsNothing);
      expect(_buttonFocus('sessions-toggle')!.hasFocus, isTrue);
      expect(rig.controller.panelWidth(PanelSide.sessions), 340);
      await _settleSaves(tester);
    });

    uiTest('H7 restart with a floating panel open', (tester) async {
      final rig = await _panels(tester, const Size(1024, 640));
      await _tap(tester, 'sessions-toggle');
      expect(key('panel-float'), findsOneWidget);
      await _settleSaves(tester);
      await tester.pumpWidget(const SizedBox());
      await pumpRig(tester, rig.link, size: const Size(1024, 640));
      expect(key('panel-float'), findsNothing);
      expect(key('sessions-strip'), findsOneWidget);
      expect(
        tester.widget<IconButton>(key('sessions-toggle')).isSelected,
        isFalse,
      );
      await _settleSaves(tester);
    });

    uiTest('H8 only one panel floats', (tester) async {
      await _panels(tester, const Size(800, 600));
      await _tap(tester, 'expand-sidebar');
      expect(inside('panel-float', key('sidebar')), findsOneWidget);
      await _tap(tester, 'sessions-toggle');
      expect(key('panel-float'), findsOneWidget);
      expect(inside('panel-float', key('sidebar')), findsNothing);
      expect(inside('panel-float', key('sessions-panel')), findsOneWidget);
      await _settleSaves(tester);
    });

    for (final frame in [true, false]) {
      final between = frame ? 'a frame' : 'no frame';
      uiTest('H10 click a tab while a panel floats, $between between down '
          'and up', (tester) async {
        final rig = await _panels(tester, const Size(1024, 640));
        final first = await _chat(tester, rig, 'root');
        final second = await _chat(tester, rig, 'root');
        expect(rig.layout.activeTab, second.tab);
        await _click(tester, key('sessions-toggle'));
        expect(key('panel-float'), findsOneWidget);
        if (frame) {
          await _click(tester, key('tab-${first.tab}'));
        } else {
          await tester.tap(
            key('tab-${first.tab}'),
            kind: PointerDeviceKind.mouse,
          );
          await tester.pump();
          await tester.pump();
        }
        // One click closes the float and switches the tab, and focus goes
        // where the tab switch puts it, not back to the rail button.
        expect(key('panel-float'), findsNothing);
        expect(rig.layout.activeTab, first.tab);
        expect(
          FocusManager.instance.primaryFocus,
          rig.controller.agents.linkOf(first.pane)!.promptFocus,
        );
        await _settleSaves(tester);
      });
    }

    uiTest('H11 click the focused terminal while a panel floats', (
      tester,
    ) async {
      final rig = await _panels(tester, const Size(1024, 640));
      final shell = rig.link.lastTerminal;
      final terminal = FocusManager.instance.primaryFocus;
      await _click(tester, key('sessions-toggle'));
      expect(key('panel-float'), findsOneWidget);
      expect(FocusManager.instance.primaryFocus, terminal);
      final box = tester.getRect(find.byKey(const ValueKey('surface-box-1')));
      await _clickAt(tester, Offset(box.left + 40, box.center.dy));
      expect(key('panel-float'), findsNothing);
      expect(FocusManager.instance.primaryFocus, terminal);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
      await tester.pump();
      expect(shell.written.last, utf8.encode('key:A'));
      await _settleSaves(tester);
    });

    uiTest('H12 click empty centre space after moving into the float', (
      tester,
    ) async {
      final rig = await _panels(tester, const Size(1024, 640), terminal: false);
      final typing = await _typing(tester, rig);
      await _click(tester, key('sessions-toggle'));
      expect(FocusManager.instance.primaryFocus, typing.prompt);
      // Focus moves into the float, as Tab would take it.
      final row = find.descendant(
        of: key('session-${typing.pane}'),
        matching: find.byType(Focus),
      );
      tester.widget<Focus>(row.first).focusNode!.requestFocus();
      await tester.pump();
      expect(_focusInside('panel-float'), isTrue);
      final centre = tester.getRect(key('central-area'));
      final float = tester.getRect(key('panel-float'));
      await _clickAt(tester, Offset(float.left - 8, centre.top + 8));
      expect(key('panel-float'), findsNothing);
      // Back where it was before the float opened, with the draft.
      expect(FocusManager.instance.primaryFocus, typing.prompt);
      expect(_draft(tester, typing.pane), 'draft');
      tester.testTextInput.enterText('draft more');
      await tester.pump();
      expect(_draft(tester, typing.pane), 'draft more');
      await _settleSaves(tester);
    });

    uiTest('H13 click empty centre space after moving to another control', (
      tester,
    ) async {
      final rig = await _panels(tester, const Size(1024, 640), terminal: false);
      final typing = await _typing(tester, rig);
      await _click(tester, key('sessions-toggle'));
      expect(FocusManager.instance.primaryFocus, typing.prompt);
      // The user moves focus to the Projects edge beside the centre, as
      // Tab would; it stays mounted when the float closes.
      await _focusEdge(tester, 'sidebar');
      final edge = Focus.of(tester.element(key('sidebar-edge')));
      expect(FocusManager.instance.primaryFocus, edge);
      final centre = tester.getRect(key('central-area'));
      final float = tester.getRect(key('panel-float'));
      await _clickAt(tester, Offset(float.left - 8, centre.top + 8));
      expect(key('panel-float'), findsNothing);
      // Focus stays where the user put it; the draft is untouched.
      expect(FocusManager.instance.primaryFocus, edge);
      expect(_draft(tester, typing.pane), 'draft');
      await _settleSaves(tester);
    });

    uiTest('H9 choose the current folder or Scratch again', (tester) async {
      for (final (selected, tile, wide) in [
        ('root', 'ws-root', 800.0),
        // Scratch has no Sessions, so Projects fits at 800.
        (null, 'scratch', 700.0),
      ]) {
        final rig = await _panels(
          tester,
          Size(wide, 600),
          selected: selected,
          terminal: false,
        );
        await _tap(tester, 'expand-sidebar');
        expect(key('panel-float'), findsOneWidget);
        await _tap(tester, tile);
        await tester.pump();
        expect(key('panel-float'), findsNothing);
        expect(rig.controller.selectedWorkspace, selected);
        expect(FocusManager.instance.primaryFocus?.debugLabel, 'centre');
        await _settleSaves(tester);
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  group('edge keys', () {
    uiTest('K1 step with arrow keys', (tester) async {
      final rig = await _panels(tester, const Size(1920, 900));
      final surface = _surface(tester);
      await _focusEdge(tester, 'sidebar');
      for (var i = 0; i < 2; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      }
      await tester.pump();
      expect(_sidebarW, 304);
      expect(rig.controller.panelWidth(PanelSide.sidebar), 304);
      await _settleSaves(tester);
      expect(rig.link.panelWidths?.sidebar, 304);
      expect(_surface(tester), same(surface));
    });

    uiTest('K6 Enter resets the default width', (tester) async {
      final rig = await _panels(
        tester,
        const Size(1920, 900),
        widths: const PanelWidths(sessions: 500),
      );
      expect(_sessionsW, 500);
      await _focusEdge(tester, 'sessions');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(_sessionsW, 340);
      expect(rig.controller.panelWidth(PanelSide.sessions), isNull);
      await _settleSaves(tester);
      expect(rig.link.panelWidths?.sessions, isNull);
      // A cleared width follows the window's default; a saved 340 would not.
      await _resize(tester, const Size(2560, 900));
      expect(_sessionsW, 400);
      await _settleSaves(tester);
    });

    uiTest('K8 an arrow straight after Enter steps from the default', (
      tester,
    ) async {
      final rig = await _panels(
        tester,
        const Size(1920, 900),
        widths: const PanelWidths(sessions: 500),
      );
      await _focusEdge(tester, 'sessions');
      // No frame between the keys, so the edge has not rebuilt at 340.
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(_sessionsW, 356);
      expect(rig.controller.panelWidth(PanelSide.sessions), 356);
      // Several keys before a frame each step from the last.
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(_sessionsW, 372);
      expect(rig.controller.panelWidth(PanelSide.sessions), 372);
      await _settleSaves(tester);
    });

    uiTest('K2 Tab reaches the edge', (tester) async {
      final rig = await _panels(tester, const Size(1920, 900));
      await _chat(tester, rig, 'root');
      final row = find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith('session-'),
      );
      Future<void> tab({bool back = false}) async {
        if (back) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        if (back) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.pump();
      }

      for (final floating in [false, true]) {
        if (floating) await _resize(tester, const Size(800, 600));
        for (final (side, panel, last, rail) in [
          ('sidebar', 'sidebar', key('scratch'), 'expand-sidebar'),
          ('sessions', 'sessions-panel', row, 'sessions-toggle'),
        ]) {
          if (floating) await _tap(tester, rail);
          final area = floating ? 'panel-float' : panel;
          final edge = Focus.of(tester.element(key('$side-edge')));
          // From the panel's bottom row, Tab visits every control left in
          // the panel and reaches the edge before it leaves the panel.
          _rowFocus(tester, inside(area, last).last).requestFocus();
          await tester.pump();
          var presses = 0;
          while (FocusManager.instance.primaryFocus != edge) {
            expect(_focusInside(area), isTrue, reason: '$side left early');
            expect(presses++, lessThan(40), reason: 'Tab never reached $side');
            await tab();
          }
          expect(key('$side-edge-line'), findsOneWidget);
          // The edge is the panel's last stop: Shift+Tab goes back into
          // the panel and Tab goes out of it.
          await tab(back: true);
          expect(_focusInside(area), isTrue);
          expect(FocusManager.instance.primaryFocus, isNot(edge));
          await tab();
          expect(FocusManager.instance.primaryFocus, edge);
          await tab();
          expect(_focusInside(area), isFalse);
          if (floating) {
            edge.requestFocus();
            await tester.pump();
            await tester.sendKeyEvent(LogicalKeyboardKey.escape);
            await tester.pump();
            expect(key('panel-float'), findsNothing);
          }
        }
      }
      await _settleSaves(tester);
    });

    uiTest('K3 Sessions grows to the left', (tester) async {
      final rig = await _panels(tester, const Size(1920, 900));
      await _focusEdge(tester, 'sessions');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(_sessionsW, 356);
      expect(rig.controller.panelWidth(PanelSide.sessions), 356);
      await _settleSaves(tester);
    });

    uiTest('K4 step past a limit', (tester) async {
      final rig = await _panels(
        tester,
        const Size(1920, 900),
        widths: const PanelWidths(sidebar: 200),
      );
      await _focusEdge(tester, 'sidebar');
      for (final k in [LogicalKeyboardKey.arrowLeft, LogicalKeyboardKey.home]) {
        await tester.sendKeyEvent(k);
        await tester.pump();
        expect(_sidebarW, 200);
        expect(rig.controller.document!.sidebarCollapsed, isFalse);
      }
      await _settleSaves(tester);
    });

    uiTest('K5 edge of a rail', (tester) async {
      final semantics = tester.ensureSemantics();
      await _panels(tester, const Size(1024, 640));
      expect(key('sessions-strip'), findsOneWidget);
      expect(key('sessions-edge'), findsNothing);
      expect(find.bySemanticsLabel('Resize Sessions'), findsNothing);
      expect(find.bySemanticsLabel('Resize Projects'), findsOneWidget);
      await _settleSaves(tester);
      semantics.dispose();
    });
    uiTest('K7 a step that cannot move the edge saves nothing', (tester) async {
      final semantics = tester.ensureSemantics();
      final rig = await _panels(
        tester,
        const Size(1100, 900),
        widths: const PanelWidths(sidebar: 400, sessions: 500),
      );
      expect(_sidebarW, 260);
      await _focusEdge(tester, 'sidebar');
      for (final k in [LogicalKeyboardKey.arrowRight, LogicalKeyboardKey.end]) {
        await tester.sendKeyEvent(k);
        await tester.pump();
      }
      tester.semantics.performAction(
        find.semantics.byLabel('Resize Projects'),
        SemanticsAction.increase,
      );
      await tester.pump();
      expect(_sidebarW, 260);
      expect(rig.controller.panelWidth(PanelSide.sidebar), 400);
      await _settleSaves(tester);
      expect(rig.link.saves, isEmpty);
      await _tap(tester, 'sessions-toggle');
      expect(_sidebarW, 400);
      await _settleSaves(tester);
      semantics.dispose();
    });
  });

  group('interrupted drags', () {
    uiTest('I3 a drag that cannot move the edge saves nothing', (tester) async {
      final rig = await _panels(
        tester,
        const Size(1100, 900),
        widths: const PanelWidths(sidebar: 400, sessions: 500),
      );
      expect(_sidebarW, 260);
      await _drag(tester, 'sidebar', 120);
      expect(_sidebarW, 260);
      expect(rig.controller.panelWidth(PanelSide.sidebar), 400);
      await _settleSaves(tester);
      expect(rig.link.saves, isEmpty);
      await _tap(tester, 'sessions-toggle');
      expect(_sidebarW, 400);
      await _settleSaves(tester);
    });

    uiTest('I5 a release before the next frame saves where it let go', (
      tester,
    ) async {
      final rig = await _panels(tester, const Size(1920, 900));
      final gesture = await _grab(tester, 'sidebar');
      await gesture.moveBy(const Offset(48, 0));
      await tester.pump();
      expect(_sidebarW, 320);
      // The last move and the release arrive in the same frame.
      await gesture.moveBy(const Offset(40, 0));
      await gesture.up();
      await tester.pump();
      expect(_sidebarW, 360);
      expect(rig.controller.panelWidth(PanelSide.sidebar), 360);
      await _settleSaves(tester);
    });

    uiTest('I1 a cancelled pointer saves nothing', (tester) async {
      final rig = await _panels(tester, const Size(1920, 900));
      for (final dx in [88.0, -150.0]) {
        // 272 + 88 resizes; 272 - 150 is past the collapse point.
        final gesture = await _grab(tester, 'sidebar');
        await gesture.moveBy(Offset(dx, 0));
        await tester.pump();
        expect(_sidebarW, isNot(272));
        await gesture.cancel();
        await tester.pump();
        expect(_sidebarW, 272);
        expect(rig.controller.panelWidth(PanelSide.sidebar), isNull);
        expect(rig.controller.document!.sidebarCollapsed, isFalse);
      }
      await _settleSaves(tester);
      expect(rig.link.saves, isEmpty);
    });

    uiTest('I2 Tab during a drag keeps Escape working', (tester) async {
      final rig = await _panels(tester, const Size(1920, 900));
      final edge = Focus.of(tester.element(key('sidebar-edge')));
      final gesture = await _grab(tester, 'sidebar');
      await gesture.moveBy(const Offset(88, 0));
      await tester.pump();
      expect(_sidebarW, 360);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(FocusManager.instance.primaryFocus, edge);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(_sidebarW, 272);
      await gesture.up();
      await tester.pump();
      expect(_sidebarW, 272);
      expect(rig.controller.panelWidth(PanelSide.sidebar), isNull);
      await _settleSaves(tester);
      expect(rig.link.saves, isEmpty);
    });

    uiTest('I4 the new-terminal chord during a drag keeps Escape working', (
      tester,
    ) async {
      final rig = await _panels(tester, const Size(1920, 900));
      final terminals = rig.link.terminals.length;
      final edge = Focus.of(tester.element(key('sidebar-edge')));
      final gesture = await _grab(tester, 'sidebar');
      await gesture.moveBy(const Offset(88, 0));
      await tester.pump();
      final mac = defaultTargetPlatform == TargetPlatform.macOS;
      final modifiers = mac
          ? [LogicalKeyboardKey.metaLeft]
          : [LogicalKeyboardKey.controlLeft, LogicalKeyboardKey.shiftLeft];
      for (final key in modifiers) {
        await tester.sendKeyDownEvent(key);
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.keyT);
      for (final key in modifiers.reversed) {
        await tester.sendKeyUpEvent(key);
      }
      await flush(tester);
      expect(rig.link.terminals.length, terminals);
      expect(FocusManager.instance.primaryFocus, edge);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await gesture.up();
      await tester.pump();
      expect(_sidebarW, 272);
      await _settleSaves(tester);
      expect(rig.link.saves, isEmpty);
    });
  });

  group('edge tip', () {
    uiTest('T1 a drag shows the live width, and the maximum when reached', (
      tester,
    ) async {
      await _panels(tester, const Size(1920, 900));
      final gesture = await _grab(tester, 'sidebar');
      expect(key('sidebar-edge-tip'), findsNothing);
      await gesture.moveBy(const Offset(88, 0));
      await tester.pump();
      expect(_tip('sidebar'), '360 px');
      await gesture.moveBy(const Offset(400, 0));
      await tester.pump();
      expect(_tip('sidebar'), '${_sidebarW.round()} px  max for this window');
      await gesture.up();
      await tester.pump();
      expect(key('sidebar-edge-tip'), findsNothing);
      await _settleSaves(tester);
    });

    uiTest('T2 past the collapse point the tip says what a release does', (
      tester,
    ) async {
      await _panels(tester, const Size(1920, 900));
      for (final (side, dx, says) in [
        ('sidebar', -150.0, 'Release to collapse Projects'),
        ('sessions', 250.0, 'Release to hide Sessions'),
      ]) {
        final gesture = await _grab(tester, side);
        await gesture.moveBy(Offset(dx, 0));
        await tester.pump();
        expect(_tip(side), says);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
        expect(key('$side-edge-tip'), findsNothing);
        await gesture.up();
        await tester.pump();
      }
      await _resize(tester, const Size(1024, 640));
      await _tap(tester, 'sessions-toggle');
      final gesture = await _grab(tester, 'sessions');
      await gesture.moveBy(const Offset(300, 0));
      await tester.pump();
      expect(_tip('sessions'), 'Release to close Sessions');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await gesture.up();
      await tester.pump();
      await _settleSaves(tester);
    });

    uiTest('T3 a focused edge shows its width and keys', (tester) async {
      await _panels(tester, const Size(1920, 900));
      final edge = Focus.of(tester.element(key('sidebar-edge')));
      edge.requestFocus();
      // The focus change lands after the frame; the tip shows on the next.
      await tester.pump();
      await tester.pump();
      expect(_tip('sidebar'), '272 px  ← → 16 px · Home End · Enter resets');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(_tip('sidebar'), startsWith('288 px'));
      edge.unfocus();
      await tester.pump();
      await tester.pump();
      expect(key('sidebar-edge-tip'), findsNothing);
      await _settleSaves(tester);
    });

    uiTest('T4 the tip stays inside a small window', (tester) async {
      await _panels(tester, const Size(400, 640));
      await _tap(tester, 'sessions-toggle');
      expect(key('panel-float'), findsOneWidget);
      final edge = Focus.of(tester.element(key('sessions-edge')));
      edge.requestFocus();
      await tester.pump();
      await tester.pump();
      void inside(String says) {
        expect(_tip('sessions'), startsWith(says));
        final tip = tester.getRect(key('sessions-edge-tip'));
        expect(tip.left, greaterThanOrEqualTo(0), reason: says);
        expect(tip.right, lessThanOrEqualTo(400), reason: says);
      }

      inside('240 px');
      final gesture = await _grab(tester, 'sessions');
      await gesture.moveBy(const Offset(300, 0));
      await tester.pump();
      inside('Release to close Sessions');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await gesture.up();
      await tester.pump();
      await _settleSaves(tester);
    });
  });
}

/// The text of [side]'s edge tip.
String _tip(String side) {
  final tip = find.descendant(
    of: key('$side-edge-tip'),
    matching: find.byType(RichText),
  );
  expect(tip, findsOneWidget);
  return _panelTester.widget<RichText>(tip).text.toPlainText();
}
