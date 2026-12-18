import 'dart:convert';
import 'dart:io';

import 'package:domain/domain.dart';
import 'package:host/src/ledger.dart';
import 'package:host/src/profile_lock.dart';
import 'package:host/src/store/store.dart';
import 'package:host/src/workbench_store.dart';
import 'package:host_protocol/host_protocol.dart';
import 'package:test/test.dart';

Map<String, Object?> snapshot({int tabs = 0, int padding = 0}) => {
  'selected': 'A',
  'sidebarCollapsed': false,
  'surfaces': [
    if (tabs > 0)
      {
        'workspace': 'A',
        'layout': {
          'format': 3,
          'activeTab': 't0',
          'recent': <String>[],
          'tabs': [
            for (var i = 0; i < tabs; i++)
              {
                'id': 't$i',
                'focusedPane': 'p$i',
                'root': {
                  'type': 'pane',
                  'id': 'p$i',
                  'kind': 'terminal',
                  'workspace': 'A',
                  'item': 'p$i',
                  'state': {
                    'pad':
                        'x' * (padding ~/ tabs + (i < padding % tabs ? 1 : 0)),
                  },
                },
              },
          ],
        },
      },
  ],
};

void main() {
  late Directory profile;
  late ProfileLock lock;
  late Store store;
  late Ledger ledger;
  late WorkbenchStore surfaces;
  late Set<String> known;

  void open() {
    store = Store.open(profile, lock);
    ledger = Ledger(store);
    surfaces = WorkbenchStore(store, ledger);
  }

  void addWorkspace(String id) {
    known.add(id);
    store.execute('INSERT INTO workspace VALUES (?, ?, ?, ?, ?)', [
      id,
      '/${known.length}',
      'identity-${known.length}',
      id,
      'x',
    ]);
  }

  setUp(() async {
    profile = Directory.systemTemp.createTempSync('kumiko_frame_');
    addTearDown(() => profile.deleteSync(recursive: true));
    lock = (await ProfileLock.tryAcquire(profile))!;
    addTearDown(lock.release);
    open();
    addTearDown(() => store.close());
    known = {};
    addWorkspace('A');
    addWorkspace('B');
  });

  WorkbenchLoadResult load() => surfaces.load([
    for (final id in known)
      WorkspaceRecord(
        id: id,
        path: '/$id',
        label: id,
        identity: 'identity-$id',
        availability: Availability.checking,
        seq: 0,
        cleanup: const WorkspaceCleanup(groups: 0),
      ),
  ], cleanupRevision: 0);

  int save(int revision, Map<String, Object?> document, List<String> hidden) =>
      surfaces.save(
        WorkbenchSaveParams(revision: revision, workbench: document),
        known,
        hiddenPanels: hidden,
      );

  Matcher refused(String reason) =>
      throwsA(isA<RpcException>().having((e) => e.reason, 'reason', reason));

  test('S4 Last tab closed', () {
    expect(surfaces.hiddenPanels(load().revision), isEmpty);
    save(1, snapshot(tabs: 1), ['A']);
    save(2, snapshot(), ['A']);
    store.close();
    open();

    final restored = load();
    expect(restored.revision, 2);
    expect(restored.workbench, snapshot());
    expect(store.select('SELECT * FROM surface'), isEmpty);
    expect(surfaces.hiddenPanels(restored.revision), ['A']);
  });

  test('S5 Stale snapshot', () {
    save(1, snapshot(), ['A']);
    final previous = load();
    final newer = snapshot(tabs: 1);
    save(2, newer, ['B']);
    for (final revision in [previous.revision, 3]) {
      expect(
        () => surfaces.hiddenPanels(revision),
        throwsA(
          isA<RpcException>()
              .having((e) => e.reason, 'reason', ErrorCode.staleRevision)
              .having(storedRevisionOf, 'stored revision', 2),
        ),
      );
    }
    expect(() => save(1, snapshot(), ['A']), refused(ErrorCode.staleRevision));
    final restored = load();
    expect(restored.revision, 2);
    expect(restored.workbench, newer);
    expect(surfaces.hiddenPanels(restored.revision), ['B']);
  });

  test(
    'a layout-only save preserves preferences; an empty set clears them',
    () {
      save(1, snapshot(), ['B']);
      surfaces.save(
        WorkbenchSaveParams(workbench: snapshot(), revision: 2),
        known,
      );
      expect(surfaces.hiddenPanels(2), ['B']);
      save(3, snapshot(), []);
      expect(surfaces.hiddenPanels(3), isEmpty);
    },
  );

  test('forgetting an unselected folder retires its preference revision', () {
    save(1, snapshot(), ['A', 'B']);
    ledger.inTransaction(() {
      surfaces.removeWorkspace('B');
      store.execute("DELETE FROM workspace WHERE id = 'B'");
    });
    known.remove('B');
    final restored = load();
    expect(restored.revision, 2);
    expect(restored.workbench['selected'], 'A');
    expect(surfaces.hiddenPanels(restored.revision), ['A']);
  });

  test('a failed preference insert rolls back tabs and preferences', () {
    final first = snapshot(tabs: 1);
    save(1, first, ['A']);
    expect(surfaces.hiddenPanels(1), ['A']);
    store.execute('''
CREATE TEMP TRIGGER fail_panel BEFORE INSERT ON frame_preference
BEGIN SELECT RAISE(ABORT, 'panel write failed'); END''');
    expect(() => save(2, snapshot(), ['B']), refused(ErrorCode.storeError));
    final restored = load();
    expect(restored.revision, 1);
    expect(restored.workbench, first);
    expect(surfaces.hiddenPanels(restored.revision), ['A']);
  });

  test('a full snapshot saves beside its panel preferences', () {
    final overhead = utf8.encode(jsonEncode(snapshot(tabs: 100))).length;
    final full = snapshot(tabs: 100, padding: maxWorkbenchBytes - overhead);
    expect(utf8.encode(jsonEncode(full)).length, maxWorkbenchBytes);
    save(1, full, ['A']);
    final restored = load();
    expect(restored.unreadable, isEmpty);
    expect(restored.workbench, full);
    expect(surfaces.hiddenPanels(restored.revision), ['A']);
  });

  test('invalid panel IDs reject the entire save', () {
    final first = snapshot(tabs: 1);
    save(1, first, ['A']);
    for (final ids in [
      ['B', 'B'],
      ['B', 'unknown'],
      ['scratch'],
    ]) {
      expect(() => save(2, snapshot(), ids), refused(ErrorCode.layoutInvalid));
    }
    expect(load().workbench, first);
    expect(surfaces.hiddenPanels(1), ['A']);
  });

  test('the panel set has a separate 16 KiB encoded byte limit', () {
    for (var i = 0; i < 62; i++) {
      addWorkspace('${'\u0001' * 42}ééééé${i.toString().padLeft(2, '0')}');
    }
    final ids = known.toList();
    expect(jsonEncode(ids).length, lessThan(16 * 1024));
    expect(utf8.encode(jsonEncode(ids)).length, greaterThan(16 * 1024));
    expect(() => save(1, snapshot(), ids), refused(ErrorCode.layoutInvalid));
    expect(load().revision, 0);
  });
}
