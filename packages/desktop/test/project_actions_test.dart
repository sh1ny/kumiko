import 'dart:async';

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
  ),
);

Future<void> _menu(WidgetTester tester, String id) async {
  expect(key('project-menu-$id'), findsOneWidget);
  await tester.tap(key('project-menu-$id'));
  await tester.pumpAndSettle();
}

void main() {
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
