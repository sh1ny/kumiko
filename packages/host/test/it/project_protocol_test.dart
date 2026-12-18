import 'dart:convert';
import 'dart:io';

import 'package:domain/domain.dart';
import 'package:host/src/workbench_store.dart';
import 'package:host_protocol/host_protocol.dart';
import 'package:test/test.dart';

import '../store/frame_snapshot.dart';
import 'support/harness.dart';

int _bytes(Object value) => utf8.encode(jsonEncode(value)).length;

void main() {
  setUpAll(buildTestHost);

  late Directory profile;
  setUp(() => profile = tempDir('project_protocol_'));
  tearDown(() => deleteTree(profile));

  Future<Desktop> start({Set<String> capabilities = testCapabilities}) async {
    final desktop = await Desktop.start(
      profile,
      capabilities: capabilities,
      helloTimeout: const Duration(minutes: 2),
    );
    addTearDown(desktop.dispose);
    return desktop;
  }

  group('P2 Stale or incompatible peer', () {
    test('a version 2 peer cannot start a session', () async {
      final host = await RawHost.start(
        profile,
        versions: const VersionRange(2, 2),
      );
      addTearDown(host.dispose);
      expect(await failureReason(host.hello), ErrorCode.incompatibleVersion);
      expect(host.connection.negotiated, isNull);
    });

    test('workbench alone cannot read or change the frame', () async {
      final desktop = await start(capabilities: {Capability.workbench});
      final empty = workbenchToJson(const WorkbenchDocument.initial());
      expect(
        await failureReason(() => desktop.saveWorkbench(empty, 1)),
        ErrorCode.methodNotAvailable,
      );
      expect(
        await failureReason(desktop.loadWorkbench),
        ErrorCode.methodNotAvailable,
      );
      expect(
        await failureReason(() => desktop.preferences(0)),
        ErrorCode.methodNotAvailable,
      );
      expect(
        await failureReason(() => desktop.openWorkspace(profile.path)),
        ErrorCode.methodNotAvailable,
      );
      expect(LedgerView(profile).workspaces(), isEmpty);
    });

    test('an invalid discovery generation cannot change the tree', () async {
      final desktop = await start();
      final before = await desktop.loadWorkbench();
      expect(
        await failureReason(
          () => desktop.connection.request(Method.projectList, {
            'repository': 'r',
            'kind': 'worktrees',
            'generation': -1,
          }),
        ),
        ErrorCode.invalidParams,
      );
      final after = await desktop.loadWorkbench();
      expect(after.revision, before.revision);
      expect(after.workspaces, isEmpty);
      expect(after.workbench, before.workbench);
    });
  });

  test('P3 Preferences load separately', () async {
    // Escaped paths fill the space between the snapshot and control limits.
    final hidden = ['A', for (var i = 1; i < 30; i++) '$i'.padLeft(60, '0')];
    await withStore(profile, (store) {
      for (var i = 0; i < hidden.length; i++) {
        final path =
            '${'\u0001' * (maxPathBytes - 2)}${i.toString().padLeft(2, '0')}';
        store.execute('INSERT INTO workspace VALUES (?, ?, ?, ?, ?)', [
          hidden[i],
          path,
          'identity-$i',
          'folder-$i',
          'x',
        ]);
      }
    });
    final desktop = await start();
    final initial = await desktop.loadWorkbench();
    expect((await desktop.preferences(initial.revision)).hiddenPanels, isEmpty);
    // Leave room for sequence numbers to grow between loads, but not for
    // the preferences, even if they took up the entire envelope allowance.
    final padding =
        loadAnswerBudget -
        _bytes(initial.toJson()) +
        _bytes(initial.workbench) -
        _bytes(snapshot(tabs: 100)) -
        128;
    final full = snapshot(tabs: 100, padding: padding);
    expect(_bytes(full), lessThanOrEqualTo(maxWorkbenchBytes));
    final revision = initial.revision + 1;
    await desktop.saveWorkbench(full, revision, hiddenPanels: hidden);
    final reply =
        await desktop.connection.request(Method.workbenchLoad, {}) as Json;
    expect(reply, isNot(contains('hiddenPanels')));
    final size = _bytes(reply);
    expect(size, lessThanOrEqualTo(loadAnswerBudget));
    expect(size + _bytes(hidden), greaterThan(maxControlMessage));
    final loaded = WorkbenchLoadResult.fromJson(reply);
    expect(loaded.unreadable, isEmpty);
    expect(loaded.workbench, full);
    expect(loaded.revision, revision);

    await expectLater(
      desktop.preferences(initial.revision),
      throwsA(
        isA<RpcException>()
            .having((e) => e.reason, 'reason', ErrorCode.staleRevision)
            .having(storedRevisionOf, 'stored revision', revision),
      ),
    );
    final fresh = await desktop.loadWorkbench();
    expect(fresh.workbench, full);
    final preferences = await desktop.preferences(fresh.revision);
    expect(preferences.hiddenPanels, unorderedEquals(hidden));
    await desktop.saveWorkbench(snapshot(), fresh.revision + 1);
    final cleared = await desktop.loadWorkbench();
    expect(cleared.workbench, snapshot());
    expect((await desktop.preferences(cleared.revision)).hiddenPanels, isEmpty);
  }, timeout: const Timeout(Duration(minutes: 3)));
}
