import 'dart:convert';

import 'package:domain/domain.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_protocol/host_protocol.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_host.dart';
import 'support/workbench_support.dart';

const _wide = Size(1440, 900);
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
    final rig = await pumpRig(tester, _host(), size: _wide);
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
    await _tap(tester, 'sessions-toggle');
    expect(key('sessions-strip'), findsOneWidget);
    expect(key('sessions-heading'), findsNothing);
    expect(key('sessions-panel'), findsOneWidget);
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
    final rig = await pumpRig(tester, _host(), size: _wide);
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
    final rig = await pumpRig(tester, _host(), size: _wide);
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
      tester.view.physicalSize = const Size(1439, 900);
      await tester.pump();
      expect(key('sessions-strip'), findsOneWidget);
      expect(key('sessions-heading'), findsNothing);
      expect(key('sessions-panel'), findsNothing);
      await _tap(tester, 'sessions-toggle');
      expect(key('sessions-panel'), findsOneWidget);
      expect(key('session-${chat.pane}'), findsOneWidget);
      expect(key('sessions-strip'), findsOneWidget);
      expect(key('sessions-heading'), findsNothing);
      if (!hidden) {
        await _tap(tester, 'sessions-toggle');
        expect(key('sessions-panel'), findsNothing);
      }
      tester.view.physicalSize = _wide;
      await tester.pump();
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
}
