import 'dart:io';
import 'dart:ui' show AppExitResponse;

import 'package:desktop/main.dart';
import 'package:desktop/src/folder_picker.dart';
import 'package:desktop/src/host_link.dart';
import 'package:desktop/src/host_location.dart';
import 'package:desktop/src/launcher_link.dart';
import 'package:desktop/src/terminal/alacritty_surface.dart';
import 'package:desktop/src/theme/kumiko_theme.dart';
import 'package:desktop/src/workbench_controller.dart';
import 'package:desktop/src/workbench_page.dart';
import 'package:domain/domain.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_protocol/host_protocol.dart';
import 'package:integration_test/integration_test.dart';

/// Answers each Open folder with the next prepared path: no native dialog.
class _QueuePicker implements FolderPicker {
  _QueuePicker(this.paths);

  final List<String> paths;

  @override
  Future<String?> pickFolder() async =>
      paths.isEmpty ? null : paths.removeAt(0);
}

/// Pumps (letting real IO run) until [done] holds.
Future<void> _pumpUntil(WidgetTester tester, bool Function() done) async {
  for (var i = 0; i < 300 && !done(); i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
  }
  expect(done(), isTrue, reason: 'timed out waiting for the UI');
}

WorkbenchController _controller(WidgetTester tester) =>
    tester.widget<WorkbenchPage>(find.byType(WorkbenchPage)).controller;

const _withTerminals = {...workbenchCapabilities, Capability.terminal};

/// A shell in a new tab of the selected surface; returns the tab's id.
Future<String> _terminalTab(WidgetTester tester) async {
  final c = _controller(tester);
  final tabs = c.layout!.tabs.length;
  await c.launchTerminal();
  await _pumpUntil(tester, () => c.layout!.tabs.length == tabs + 1);
  await tester.pumpAndSettle();
  return c.layout!.tabs.last.id;
}

/// Moves tab [moved] into a split of tab [into], to the right.
Future<void> _splitInto(WidgetTester tester, String into, String moved) async {
  await tester.tap(find.byKey(Key('tab-$into')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(Key('tab-menu-$moved')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(Key('move-split-right-$moved')));
  await tester.pumpAndSettle();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(AlacrittySurface.init);

  group('workbench reopen', () {
    late Directory profile;
    late Directory folders;
    late Directory home;
    HostLink? link;

    setUp(() {
      profile = Directory.systemTemp.createTempSync('kumiko_it_profile_');
      folders = Directory.systemTemp.createTempSync('kumiko_it_folders_');
      home = Directory.systemTemp.createTempSync('kumiko_it_home_');
    });

    tearDown(() async {
      await link?.quit();
      link = null;
      await Future<void>.delayed(const Duration(milliseconds: 500));
      for (final d in [profile, folders, home]) {
        try {
          d.deleteSync(recursive: true);
        } on FileSystemException {
          // Best effort: the host may still be releasing its log file.
        }
      }
    });

    /// One app launch on [profile]; the workbench is loaded when this returns.
    Future<void> launch(
      WidgetTester tester, [
      List<String> picks = const [],
      Set<String> capabilities = workbenchCapabilities,
    ]) async {
      // Wide enough for Projects beside the centre with a folder's Sessions
      // rail: the macOS runner's 800 px window shows only the Projects rail
      // once a folder is open (200 + 44 + 600 > 800).
      await tester.binding.setSurfaceSize(const Size(1440, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final os = HostOs.current;
      final hostPath = resolveHostExecutable(
        override: const String.fromEnvironment('KUMIKO_HOST'),
        appExecutable: Platform.resolvedExecutable,
        os: os,
      );
      final connect = launcherConnector(
        HostLauncher(
          executable: hostPath,
          profileDir: profile.path,
          capabilities: capabilities,
          // Scratch is created under the host's home: a test home keeps it
          // out of the real one.
          environment: {'USERPROFILE': home.path, 'HOME': home.path},
        ),
      );
      await tester.pumpWidget(
        KumikoApp(
          connector: () async => link = await connect(),
          hostPath: hostPath,
          onExit: () {},
          folderPicker: _QueuePicker([...picks]),
          surfaceFactory: AlacrittySurface.forTheme(latticeTheme),
        ),
      );
      await _pumpUntil(
        tester,
        () =>
            find.byType(WorkbenchPage).evaluate().isNotEmpty &&
            _controller(tester).layout != null &&
            (!capabilities.contains(Capability.terminal) ||
                _controller(tester).profiles != null),
      );
    }

    /// The app's exit path: the lifecycle listener's flush-then-shutdown, then
    /// the app is removed and the host is gone.
    Future<void> quit(WidgetTester tester) async {
      // A cancellable quit: with work running (or its activity unknown) the
      // exit dialog asks first; **Stop processes and close** ends it.
      AppExitResponse? response;
      final request = tester.binding.handleRequestAppExit().then(
        (r) => response = r,
      );
      for (var i = 0; i < 200 && response == null; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
        final stopAll = find.byKey(const Key('exit-stop-all'));
        if (stopAll.evaluate().isNotEmpty) {
          await tester.tap(stopAll);
          await tester.pump();
        }
      }
      expect(await request, AppExitResponse.exit);
      await tester.pumpWidget(const SizedBox());
      link = null;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 1000)),
      );
    }

    testWidgets(
      'fresh profile opens Scratch with no tab, the empty state and no prompt',
      (tester) async {
        await launch(tester);

        final layout = _controller(tester).layout!;
        expect(layout.tabs, isEmpty);
        expect(layout.activeTab, isNull);
        expect(_controller(tester).selectedWorkspace, isNull);

        expect(find.byKey(const Key('scratch')), findsOneWidget);
        expect(find.byKey(const Key('empty-state')), findsOneWidget);
        expect(find.text('Nothing open here yet.'), findsOneWidget);
        expect(find.byKey(const Key('new-terminal')), findsOneWidget);
        expect(find.byKey(const Key('add-tab')), findsOneWidget);
        expect(find.text('Open folder'), findsOneWidget);
        // No prompt: no dialog and no notice.
        expect(find.byType(Dialog), findsNothing);
        expect(find.byType(AlertDialog), findsNothing);
        expect(_controller(tester).restoreNotice, isNull);
        expect(_controller(tester).message, isNull);
      },
    );

    testWidgets(
      'quit and reopen restores tab order, a split tab with its direction '
      'and ratio, panes, the active tab and the focused pane',
      (tester) async {
        Directory('${folders.path}/alpha').createSync();

        await launch(tester, ['${folders.path}/alpha'], _withTerminals);
        final c = _controller(tester);

        Future<void> openFolder() async {
          final before = c.workspaces.length;
          await tester.tap(find.byTooltip('Open folder'));
          await _pumpUntil(tester, () => c.workspaces.length == before + 1);
        }

        // The overview of the selected workspace, in a new tab.
        Future<void> openOverview(int tabs) async {
          await tester.tap(find.byKey(const Key('add-tab')));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Workspace overview').last);
          await tester.pumpAndSettle();
          expect(c.layout!.tabs, hasLength(tabs));
        }

        // alpha's overview and a shell in two tabs; the shell moves into a
        // split of the overview's tab. Every pane of a tab belongs to its
        // surface's workspace.
        await openFolder();
        await openOverview(1);
        final alphaTab = c.layout!.tabs.single.id;
        final shellTab = await _terminalTab(tester);
        await _splitInto(tester, alphaTab, shellTab);
        expect(c.layout!.tabs, hasLength(1));
        final split = c.layout!.tabs.single.root as SplitNode;

        // A third tab, another shell, which stays after the split tab.
        await _terminalTab(tester);
        expect(c.layout!.tabs, hasLength(2));

        // A non-default ratio, by dragging the handle.
        await tester.tap(find.byKey(Key('tab-$alphaTab')));
        await tester.pumpAndSettle();
        await tester.drag(
          find.byKey(Key('split-handle-${split.id}')),
          const Offset(120, 0),
        );
        await tester.pumpAndSettle();

        // The active tab is the split tab (not the last), and its focused
        // pane is the second one.
        final second = split.second.id;
        await tester.tapAt(tester.getCenter(find.byKey(Key('pane-$second'))));
        await tester.pumpAndSettle();

        final before = c.layout!;
        final beforeSplit = before.tabs.first.root as SplitNode;
        expect(beforeSplit.direction, SplitDirection.horizontal);
        expect(beforeSplit.ratio, isNot(0.5));
        expect(before.activeTab, alphaTab);
        expect(before.focusedPane, second);
        expect(before.tabs, hasLength(2));
        expect(before.paneCount, 3);

        await quit(tester);

        await launch(tester, const [], _withTerminals);
        await _pumpUntil(
          tester,
          () => _controller(tester).workspaces.length == 1,
        );
        final after = _controller(tester).layout!;
        expect(_controller(tester).restoreNotice, isNull);

        expect(layoutToJson(after), layoutToJson(before));
        final afterSplit = after.tabs.first.root as SplitNode;
        expect(afterSplit.id, beforeSplit.id);
        expect(afterSplit.direction, SplitDirection.horizontal);
        expect(afterSplit.ratio, beforeSplit.ratio);
        expect(after.activeTab, alphaTab);
        expect(after.focusedPane, second);
        expect(
          [for (final t in after.tabs) t.id],
          [for (final t in before.tabs) t.id],
        );

        // And the UI shows them.
        expect(find.byKey(Key('tab-$alphaTab')), findsOneWidget);
        expect(find.byKey(Key('split-handle-${split.id}')), findsOneWidget);
        for (final p in after.tabs.first.panes) {
          expect(find.byKey(Key('pane-${p.id}')), findsOneWidget);
        }
        expect(find.byKey(Key('focused-pane-$second')), findsOneWidget);
      },
    );

    testWidgets(
      'quit and reopen restores A, B and Scratch with their tabs, splits and '
      'active tabs, and B selected',
      (tester) async {
        for (final n in ['alpha', 'bravo']) {
          Directory('${folders.path}/$n').createSync();
        }
        await launch(tester, [
          '${folders.path}/alpha',
          '${folders.path}/bravo',
        ], _withTerminals);
        final c = _controller(tester);
        expect(c.selectedWorkspace, isNull);

        Future<void> openFolder() async {
          final before = c.workspaces.length;
          await tester.tap(find.byTooltip('Open folder'));
          await _pumpUntil(tester, () => c.workspaces.length == before + 1);
          await tester.pumpAndSettle();
        }

        Future<void> openOverview() async {
          final tabs = c.layout!.tabs.length;
          await tester.tap(find.byKey(const Key('add-tab')));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Workspace overview').last);
          await tester.pumpAndSettle();
          expect(c.layout!.tabs, hasLength(tabs + 1));
        }

        // Scratch: a terminal tab split right.
        await tester.tap(find.byKey(const Key('new-terminal')));
        await _pumpUntil(tester, () => c.layout!.paneCount == 1);
        final shell = c.layout!.focusedPane!;
        await tester.tap(find.byKey(Key('split-right-$shell')));
        await _pumpUntil(tester, () => c.layout!.paneCount == 2);
        expect(c.layout!.tabs.single.root, isA<SplitNode>());

        // A: the overview with a shell split into its tab, then a second
        // shell tab; the split tab is active.
        await openFolder();
        final a = c.selectedWorkspace!;
        await openOverview();
        final aFirst = c.layout!.tabs.single.id;
        await _splitInto(tester, aFirst, await _terminalTab(tester));
        await _terminalTab(tester);
        await tester.tap(find.byKey(Key('tab-$aFirst')));
        await tester.pumpAndSettle();

        // B: the overview and a shell tab with the overview active; B stays
        // selected.
        await openFolder();
        final b = c.selectedWorkspace!;
        expect(b, isNot(a));
        await openOverview();
        final bFirst = c.layout!.tabs.single.id;
        await _terminalTab(tester);
        await tester.tap(find.byKey(Key('tab-$bFirst')));
        await tester.pumpAndSettle();

        final before = c.document!;
        expect(before.selected, b);
        expect(before.surface(null).tabs.single.root, isA<SplitNode>());
        expect(before.surface(a).tabs, hasLength(2));
        expect(before.surface(a).tabs.first.root, isA<SplitNode>());
        expect(before.surface(a).activeTab, aFirst);
        expect(before.surface(b).tabs, hasLength(2));
        expect(before.surface(b).activeTab, bFirst);
        final json = workbenchToJson(before);

        await quit(tester);

        await launch(tester, const [], _withTerminals);
        await _pumpUntil(
          tester,
          () => _controller(tester).workspaces.length == 2,
        );
        final reopened = _controller(tester);
        expect(reopened.restoreNotice, isNull);
        expect(workbenchToJson(reopened.document!), json);
        expect(reopened.selectedWorkspace, b);
        expect(find.byKey(Key('tab-$bFirst')), findsOneWidget);

        // Each surface shows its own tabs when selected.
        reopened.selectWorkspace(a);
        await tester.pumpAndSettle();
        expect(find.byKey(Key('tab-$aFirst')), findsOneWidget);
        expect(find.byKey(Key('tab-$bFirst')), findsNothing);
        reopened.selectScratch();
        await tester.pumpAndSettle();
        for (final p in reopened.layout!.panes) {
          expect(find.byKey(Key('pane-${p.id}')), findsOneWidget);
        }
        expect(find.byKey(Key('tab-$aFirst')), findsNothing);
      },
    );
  });
}
