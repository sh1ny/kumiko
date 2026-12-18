import 'dart:async';
import 'dart:convert';

import 'package:desktop/src/project_create_dialog.dart';
import 'package:desktop/src/project_forget_dialog.dart';
import 'package:desktop/src/theme/kumiko_theme.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_protocol/host_protocol.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_host.dart';
import 'support/workbench_support.dart';

WorkspaceRecord _checkout(String id) => workspaceRecord(
  id,
  membership: ProjectMembership(
    group: 'repo',
    repository: 'repo',
    checkout: 'checkout-$id',
    kind: id == 'root' ? ProjectRowKind.main : ProjectRowKind.worktree,
    branch: id,
    commit: id == 'root' ? 'abc1234567' : 'def1234567',
  ),
);

Future<void> _menu(WidgetTester tester, String id) async {
  expect(key('project-menu-$id'), findsOneWidget);
  await tester.tap(key('project-menu-$id'));
  await tester.pumpAndSettle();
}

const _destination = r'C:\work\root-wt\search';
const _tips = ProjectListResult(
  generation: 1,
  entries: [
    ProjectListEntry(handle: 'h-root', branch: 'root', commit: 'abc1234567'),
    ProjectListEntry(
      handle: 'h-linked',
      branch: 'linked',
      commit: 'def1234567',
    ),
    ProjectListEntry(
      handle: 'h-unused',
      branch: 'fix/unused',
      commit: 'fed1234567',
    ),
  ],
);

Future<Rig> _createRig(WidgetTester tester) async {
  final link = linkWith(
    docOf([], selected: 'root'),
    records: [_checkout('root'), _checkout('linked')],
    hello: helloResult(capabilities: terminalCapabilities),
  )..projectBranchAnswers.add(_tips);
  return pumpRig(tester, link, size: const Size(1024, 640));
}

Future<void> _newBranch(
  WidgetTester tester,
  FakeHostLink link,
  String branch, {
  String destination = _destination,
  String? branchError,
  String? destinationError,
}) async {
  link.projectPreviewAnswers.add(
    ProjectPreviewResult(
      generation: 1,
      destination: destination,
      branchError: branchError,
      destinationError: destinationError,
    ),
  );
  await tester.enterText(key('new-branch'), branch);
  // Advance the fake clock through the preview debounce.
  await tester.pump(const Duration(seconds: 1));
  await tester.pumpAndSettle();
  expect(link.projectPreviews.last.branch, branch);
}

bool _canCreate(WidgetTester tester) =>
    tester.widget<FilledButton>(key('create-and-open')).onPressed != null;

void main() {
  uiTest(
    'Git failure revalidates the chosen tip before an explicit correction',
    (tester) async {
      final rig = await _createRig(tester);
      final link = rig.link;
      await _menu(tester, 'linked');
      await tester.tap(find.text('New worktree from this branch…'));
      await tester.pumpAndSettle();
      await _newBranch(tester, link, 'feat/search');
      final gate = link.projectCreateGate = Completer<void>();
      link.projectCreateAnswers.add(
        const ProjectCreateResult(
          generation: 1,
          outcome: ProjectCreateOutcome.unknown,
          path: _destination,
          gitExitCode: 128,
          reason: 'fatal: permission denied',
        ),
      );
      await tester.tap(key('create-and-open'));
      await tester.pump();
      expect(link.projectCreates.single.base, 'h-linked');
      link.emitWorkspaceChanged(
        workspaceRecord(
          'root',
          seq: 2,
          generation: 2,
          membership: _checkout('root').membership,
        ),
      );
      await tester.pump();
      link.projectBranchAnswers.add(
        const ProjectListResult(
          generation: 2,
          entries: [
            ProjectListEntry(
              handle: 'h-new',
              branch: 'linked',
              commit: 'abc9000123',
            ),
          ],
        ),
      );
      link.projectPreviewAnswers.add(
        const ProjectPreviewResult(
          generation: 2,
          destination: _destination,
          branchError: 'The branch already exists.',
        ),
      );
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text("Git couldn't create the worktree."), findsOneWidget);
      expect(find.text('fatal: permission denied'), findsOneWidget);
      expect(tester.widget<TextField>(key('new-branch')).enabled, isTrue);
      expect(inside('start-from', find.text('abc9000')), findsOneWidget);
      expect(_canCreate(tester), isFalse);
      expect(link.projectCreates, hasLength(1));
      expect(link.projectPreviews.last.generation, 2);
      const corrected = r'C:\work\root-wt\retry';
      link.projectPreviewAnswers.add(
        const ProjectPreviewResult(generation: 2, destination: corrected),
      );
      await tester.enterText(key('new-branch'), 'feat/retry');
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text(corrected), findsOneWidget);
      expect(_canCreate(tester), isTrue);
      link.projectCreateAnswers.add(
        const ProjectCreateResult(
          generation: 2,
          outcome: ProjectCreateOutcome.refused,
          path: corrected,
          reason: 'Base changed.',
        ),
      );
      await tester.tap(key('create-and-open'));
      await tester.pumpAndSettle();
      expect(link.projectCreates.last.base, 'h-new');
      expect(link.projectCreates.last.branch, 'feat/retry');
      expect(link.projectCreates.last.generation, 2);
      expect(find.text('Base changed.'), findsOneWidget);
    },
  );

  uiTest('Discovery offers a local base and refresh without opening a folder', (
    tester,
  ) async {
    final rig = await _createRig(tester);
    final link = rig.link;
    final owner = rig.controller.workspace('root')!;
    final pages = rig.controller.projectPages('repo')!;
    await tester.pumpWidget(
      MaterialApp(
        theme: latticeMaterialTheme,
        home: Scaffold(
          body: WorktreeDialogHost(
            controller: rig.controller,
            child: Center(
              child: DiscoveryActions(
                controller: rig.controller,
                owner: owner,
                pages: pages,
                entry: const ProjectListEntry(
                  handle: 'discovered',
                  branch: 'fix/unused',
                  path: r'C:\work\root-wt\unused',
                  commit: 'fed1234567',
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await _menu(tester, 'discovered');
    expect(find.text('Open'), findsOneWidget);
    expect(find.text('Remove from Kumiko'), findsNothing);
    await tester.tap(find.text('New worktree from this branch…'));
    await tester.pumpAndSettle();
    expect(inside('start-from', find.text('fix/unused')), findsOneWidget);
    await tester.tap(key('cancel-creation'));
    await tester.pumpAndSettle();
    link.calls.clear();
    await _menu(tester, 'discovered');
    await tester.tap(find.text('Check again'));
    await tester.pumpAndSettle();
    expect(link.calls, contains('project/check root'));
    expect(link.projectOpens, isEmpty);
    expect(link.projectCreates, isEmpty);
    expect(rig.controller.selectedWorkspace, 'root');
  });

  uiTest('E24 Pick a base from a worktree', (tester) async {
    final rig = await _createRig(tester);
    final link = rig.link;
    await launch(tester);
    await _menu(tester, 'linked');
    final fromBranch = find.text('New worktree from this branch…');
    expect(fromBranch, findsOneWidget);
    await tester.tap(fromBranch);
    await tester.pumpAndSettle();
    expect(find.text('New worktree in root'), findsOneWidget);
    expect(inside('start-from', find.text('linked')), findsOneWidget);
    expect(inside('start-from', find.text('def1234')), findsOneWidget);
    expect(_canCreate(tester), isFalse);

    await tester.tap(key('start-from'));
    await tester.pumpAndSettle();
    expect(find.text('Filter local branches'), findsOneWidget);
    expect(inside('base-picker', find.text('fix/unused')), findsOneWidget);
    expect(inside('base-picker', find.text('fed1234')), findsOneWidget);
    expect(
      link.projectLists
          .where((p) => p.kind == ProjectListKind.localBranches)
          .single
          .repository,
      'repo',
    );
    await tester.enterText(key('filter-branches'), 'unused');
    await tester.pumpAndSettle();
    expect(inside('base-picker', find.text('linked')), findsNothing);
    await tester.tap(inside('base-picker', find.text('fix/unused')));
    await tester.pumpAndSettle();
    expect(inside('start-from', find.text('fix/unused')), findsOneWidget);

    const bad = "A branch name can't contain spaces.";
    await _newBranch(
      tester,
      link,
      'feat/session search',
      destination: r'C:\work\root-wt\session search',
      branchError: bad,
    );
    expect(find.text(bad), findsOneWidget);
    expect(_canCreate(tester), isFalse);
    await _newBranch(
      tester,
      link,
      'fix/unused',
      destination: r'C:\work\root-wt\unused',
      branchError: 'fix/unused already exists. Choose a new name.',
    );
    expect(find.textContaining('already exists'), findsOneWidget);
    expect(_canCreate(tester), isFalse);
    await _newBranch(
      tester,
      link,
      'feat/busy',
      destination: r'C:\work\root-wt\busy',
      destinationError: 'This folder already exists.',
    );
    expect(find.text('This folder already exists.'), findsOneWidget);
    expect(_canCreate(tester), isFalse);
    expect(link.projectCreates, isEmpty);

    await _newBranch(tester, link, 'feat/search');
    final path = tester.widget<Text>(find.text(_destination));
    expect(path.style!.fontFamily, latticeTheme.typography.monoFamily);
    expect(_canCreate(tester), isTrue);
    final gate = link.projectCreateGate = Completer<void>();
    link.projectCreateAnswers.add(
      const ProjectCreateResult(
        generation: 1,
        outcome: ProjectCreateOutcome.refused,
        path: _destination,
        reason: 'Git: permission denied',
      ),
    );
    await tester.tap(key('create-and-open'));
    await tester.pump();
    expect(link.projectCreates.single.base, 'h-unused');
    expect(link.projectCreates.single.destination, _destination);
    expect(link.projectCreates.single.branch, 'feat/search');
    expect(find.text('Creating…'), findsOneWidget);
    expect(tester.widget<TextField>(key('new-branch')).enabled, isFalse);
    expect(tester.widget<OutlinedButton>(key('start-from')).onPressed, isNull);
    expect(tester.widget<TextButton>(key('cancel-creation')).onPressed, isNull);
    await tester.tapAt(
      tester.getTopLeft(key('surface-box-1')) + const Offset(10, 10),
    );
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await tester.pump();
    expect(utf8.decode(link.terminals.values.single.written.single), 'key:A');
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.textContaining('Git: permission denied'), findsOneWidget);
    expect(find.text(_destination), findsWidgets);
    expect(tester.widget<TextField>(key('new-branch')).enabled, isTrue);
    expect(_canCreate(tester), isTrue);
    expect(rig.controller.selectedWorkspace, 'root');
    expect(link.projectCreates, hasLength(1));
    expect(link.opened, hasLength(1));
  });

  uiTest('P6 Lost creation result', (tester) async {
    final rig = await _createRig(tester);
    final link = rig.link;
    await _menu(tester, 'root');
    expect(find.text('New worktree…'), findsOneWidget);
    await tester.tap(find.text('New worktree…'));
    await tester.pumpAndSettle();
    await _newBranch(tester, link, 'feat/search');
    link.projectCreateAnswers.add(
      ConnectionClosedException(const CloseReason(CloseReason.inputClosed)),
    );
    await tester.tap(key('create-and-open'));
    await tester.pumpAndSettle();
    expect(
      find.text("Kumiko couldn't confirm the new worktree."),
      findsOneWidget,
    );
    expect(find.textContaining(_destination), findsWidgets);
    expect(find.text('Create and open'), findsNothing);
    expect(tester.widget<TextField>(key('new-branch')).enabled, isFalse);
    expect(rig.controller.selectedWorkspace, 'root');
    expect(link.projectCreates, hasLength(1));
    expect(link.opened, isEmpty);
    await tester.tap(inside('create-dialog', find.text('Close')));
    await tester.pumpAndSettle();
    rig.controller.detach();
    final next = linkWith(docOf([], selected: 'root'), records: link.records);
    await rig.controller.attach(next);
    await tester.pumpAndSettle();
    expect(next.projectCreates, isEmpty);
    expect(next.opened, isEmpty);
  });

  uiTest('E26 Cancel before writing from the project tree', (tester) async {
    final rig = await _createRig(tester);
    final link = rig.link;
    expect(find.text('New worktree'), findsOneWidget);
    await tester.tap(find.text('New worktree'));
    await tester.pumpAndSettle();
    expect(inside('start-from', find.text('root')), findsOneWidget);
    await _newBranch(tester, link, 'feat/search');
    expect(_canCreate(tester), isTrue);
    await tester.tap(key('cancel-creation'));
    await tester.pumpAndSettle();
    expect(key('create-dialog'), findsNothing);
    expect(link.projectCreates, isEmpty);
    expect(link.opened, isEmpty);
    expect(rig.controller.selectedWorkspace, 'root');
    expect(link.saves, isEmpty);
  });

  uiTest('Only the latest preview can authorize Create and open', (
    tester,
  ) async {
    final rig = await _createRig(tester);
    final link = rig.link;
    await tester.tap(find.text('New worktree'));
    await tester.pumpAndSettle();
    final gate = link.projectPreviewGate = Completer<void>();
    link.projectPreviewAnswers.add(
      const ProjectPreviewResult(
        generation: 1,
        destination: r'C:\work\root-wt\old',
      ),
    );
    await tester.enterText(key('new-branch'), 'old');
    await tester.pump(const Duration(seconds: 1));
    expect(link.projectPreviews.single.branch, 'old');
    await tester.enterText(key('new-branch'), 'feat/search');
    gate.complete();
    await tester.pump();
    expect(find.text(r'C:\work\root-wt\old'), findsNothing);
    expect(_canCreate(tester), isFalse);
    link.projectPreviewAnswers.add(
      const ProjectPreviewResult(generation: 1, destination: _destination),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text(_destination), findsOneWidget);
    expect(_canCreate(tester), isTrue);
    link.projectCreateAnswers.add(
      ProjectCreateResult(
        generation: 1,
        outcome: ProjectCreateOutcome.opened,
        path: _destination,
        opened: ProjectOpenResult(
          workspace: workspaceRecord(
            'search',
            path: _destination,
            membership: const ProjectMembership(
              group: 'repo',
              repository: 'repo',
              kind: ProjectRowKind.worktree,
              checkout: 'new',
              branch: 'feat/search',
              commit: 'abc1234567',
            ),
          ),
          existing: false,
          cleanupRevision: 1,
        ),
      ),
    );
    await tester.tap(key('create-and-open'));
    await tester.pumpAndSettle();
    expect(key('create-dialog'), findsNothing);
    expect(link.projectCreates.single.destination, _destination);
    expect(rig.controller.selectedWorkspace, 'search');
    expect(rig.layout.tabs, isEmpty);
    expect(link.opened, isEmpty);
  });

  uiTest('Created but not opened offers recovery, not another write', (
    tester,
  ) async {
    final rig = await _createRig(tester);
    final link = rig.link;
    await tester.tap(find.text('New worktree'));
    await tester.pumpAndSettle();
    await _newBranch(tester, link, 'feat/search');
    link.projectCreateAnswers.add(
      const ProjectCreateResult(
        generation: 1,
        outcome: ProjectCreateOutcome.createdNotOpened,
        path: _destination,
        reason: 'Could not save this folder.',
      ),
    );
    await tester.tap(key('create-and-open'));
    await tester.pumpAndSettle();
    expect(
      find.text('The worktree was created but not opened.'),
      findsOneWidget,
    );
    expect(find.textContaining('Could not save this folder.'), findsWidgets);
    expect(find.textContaining(_destination), findsWidgets);
    expect(find.text('Create and open'), findsNothing);
    expect(link.projectCreates, hasLength(1));
    expect(rig.controller.selectedWorkspace, 'root');
    expect(link.opened, isEmpty);
  });

  uiTest('a bare parent offers open but not worktree creation', (tester) async {
    final link =
        linkWith(docOf([], selected: 'linked'), records: [_checkout('linked')])
          ..projectListAnswers.add(
            const ProjectListResult(
              generation: 1,
              entries: [
                ProjectListEntry(
                  handle: 'bare',
                  path: '/work/repo.git',
                  main: true,
                  bare: true,
                ),
                ProjectListEntry(
                  handle: 'other',
                  path: '/work/other',
                  branch: 'other',
                  commit: 'abc1234567',
                ),
              ],
            ),
          );
    await pumpRig(tester, link);
    await tester.pumpAndSettle();
    expect(find.text('no main folder'), findsOneWidget);
    expect(find.text('New worktree'), findsNothing);
    for (final id in ['linked', 'other']) {
      await _menu(tester, id);
      expect(find.textContaining('New worktree'), findsNothing);
      expect(find.text('Check again'), findsOneWidget);
      if (id == 'other') expect(find.text('Open'), findsOneWidget);
      await tester.tapAt(Offset.zero);
      await tester.pumpAndSettle();
    }
  });

  uiTest('New worktree stays hidden without a starting commit', (tester) async {
    final link = linkWith(
      docOf([]),
      records: [
        workspaceRecord('plain'),
        workspaceRecord(
          'empty',
          membership: const ProjectMembership(
            group: 'empty',
            repository: 'repo',
            checkout: 'main',
            kind: ProjectRowKind.main,
            branch: 'main',
            unborn: true,
          ),
        ),
      ],
    );
    await pumpRig(tester, link);
    expect(find.text('New worktree'), findsNothing);
    for (final id in ['plain', 'empty']) {
      await _menu(tester, id);
      expect(find.textContaining('New worktree'), findsNothing);
      await tester.tapAt(Offset.zero);
      await tester.pumpAndSettle();
    }
  });

  uiTest('E21 Confirmation and cancellation', (tester) async {
    final link =
        linkWith(
            docOf([], selected: 'linked'),
            records: [
              _checkout('linked'),
              workspaceRecord('other'),
              _checkout('root'),
            ],
          )
          ..hiddenPanels = ['linked', 'other']
          ..unreadable = [
            const UnreadableSurface(workspace: 'linked', reason: 'damaged'),
            const UnreadableSurface(workspace: 'other', reason: 'damaged'),
          ];
    final rig = await pumpRig(tester, link);
    final controller = rig.controller;
    await _menu(tester, 'linked');
    expect(
      tester.widget<PopupMenuItem<VoidCallback>>(key('remove-linked')).enabled,
      isFalse,
    );
    expect(find.textContaining("Use root's menu"), findsOneWidget);
    await tester.tapAt(Offset.zero);
    await tester.pumpAndSettle();
    await _menu(tester, 'root');
    await tester.tap(key('remove-root'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('Remove root from Kumiko?'), findsOneWidget);
    expect(inside('forget-dialog', find.text('/work/root')), findsOneWidget);
    expect(inside('forget-dialog', find.text('/work/linked')), findsOneWidget);
    expect(inside('forget-dialog', find.text('/work/other')), findsNothing);
    expect(find.textContaining('panel settings'), findsOneWidget);
    expect(
      find.textContaining('files, branches and worktrees stay on disk'),
      findsOneWidget,
    );
    expect(find.textContaining('chat history is kept'), findsOneWidget);
    expect(
      inside(
        'forget-folder-linked',
        find.textContaining('unreadable saved copy'),
      ),
      findsOneWidget,
    );
    expect(
      inside(
        'forget-folder-root',
        find.textContaining('unreadable saved copy'),
      ),
      findsNothing,
    );
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(controller.selectedWorkspace, 'linked');
    expect(controller.workspaces.map((row) => row.id), [
      'linked',
      'other',
      'root',
    ]);
    expect(controller.panelHidden('linked'), isTrue);
    expect(controller.panelHidden('other'), isTrue);
    expect(link.hiddenPanels, ['linked', 'other']);
    expect(link.unreadable.map((u) => u.workspace), ['linked', 'other']);
    expect(link.projectForgets, isEmpty);
    expect(link.saves, isEmpty);

    await _menu(tester, 'root');
    await tester.tap(key('remove-root'));
    await tester.pumpAndSettle();
    await tester.tap(key('confirm-forget'));
    await tester.pumpAndSettle();
    final request = link.projectForgets.single;
    expect(request.ids, unorderedEquals(['root', 'linked']));
    expect(request.acknowledgedUnreadable, ['linked']);
    expect(controller.workspaces.map((row) => row.id), ['other']);
    expect(controller.selectedWorkspace, isNull);
    expect(link.hiddenPanels, ['other']);
    expect(link.unreadable.map((u) => u.workspace), ['other']);
  });

  uiTest('A launch begun after the dialog opened invalidates confirmation', (
    tester,
  ) async {
    final link = linkWith(
      docOf([], selected: 'linked'),
      records: [_checkout('root'), _checkout('linked')],
      hello: helloResult(capabilities: terminalCapabilities),
    );
    final rig = await pumpRig(tester, link);
    await _menu(tester, 'root');
    await tester.tap(key('remove-root'));
    await tester.pumpAndSettle();
    final gate = link.profileListGate = Completer<void>();
    final launch = rig.controller.launchTerminal();
    await tester.pump();
    await tester.tap(key('confirm-forget'));
    await tester.pumpAndSettle();
    expect(link.projectForgets, isEmpty);
    expect(rig.controller.selectedWorkspace, 'linked');
    expect(rig.controller.workspaces.map((row) => row.id), ['root', 'linked']);
    gate.complete();
    await launch;
    await tester.pump();
    expect(link.opened.single.workspaceId, 'linked');
  });

  uiTest('E23 Hidden child has tabs', (tester) async {
    final link = linkWith(
      docOf([
        tabOf('t1', paneOf('p1', ws: 'linked')),
        tabOf('t2', paneOf('p2', ws: 'linked')),
        tabOf('t3', paneOf('p3', ws: 'root')),
      ], selected: 'busy'),
      records: [_checkout('root'), _checkout('linked'), _checkout('busy')],
      hello: helloResult(capabilities: terminalCapabilities),
    );
    final rig = await pumpRig(tester, link);
    final controller = rig.controller;
    final gate = link.profileListGate = Completer<void>();
    final launching = controller.launchTerminal();
    await tester.pump();
    controller.selectWorkspace('root');
    await tester.pump();
    expect(key('fold-root'), findsOneWidget);
    await tester.tap(key('fold-root'));
    await tester.pumpAndSettle();
    expect(key('ws-linked'), findsNothing);
    expect(key('ws-busy'), findsNothing);
    await _menu(tester, 'root');
    expect(
      tester.widget<PopupMenuItem<VoidCallback>>(key('remove-root')).enabled,
      isFalse,
    );
    expect(inside('blocker-root', find.text('1 tab')), findsOneWidget);
    expect(
      inside('blocker-linked', find.text('2 tabs · folded')),
      findsOneWidget,
    );
    expect(
      inside('blocker-busy', find.text('1 pending launch · folded')),
      findsOneWidget,
    );
    await tester.tap(key('blocker-linked'));
    await tester.pumpAndSettle();
    expect(controller.selectedWorkspace, 'linked');
    expect(key('ws-linked'), findsOneWidget);
    expect(rig.layout.tabs.map((t) => t.id), ['t1', 't2']);
    await tester.tap(key('fold-root'));
    await tester.pumpAndSettle();
    await _menu(tester, 'root');
    await tester.tap(key('blocker-busy'));
    await tester.pumpAndSettle();
    expect(controller.selectedWorkspace, 'busy');
    expect(key('ws-busy'), findsOneWidget);
    expect(controller.workspaces.map((row) => row.id), [
      'root',
      'linked',
      'busy',
    ]);
    expect(link.projectForgets, isEmpty);
    gate.complete();
    await launching;
    await tester.pump();
    expect(link.opened.single.workspaceId, 'busy');
  });
}
