import 'dart:convert';
import 'dart:io';

import 'package:domain/domain.dart';
import 'package:host/src/ledger.dart';
import 'package:host/src/profile_lock.dart';
import 'package:host/src/store/store.dart';
import 'package:host/src/workbench_store.dart';
import 'package:host_protocol/host_protocol.dart';
import 'package:test/test.dart';

import 'frame_snapshot.dart';

void main() {
  late Directory profile;
  late ProfileLock lock;
  late Store store;
  late Ledger ledger;
  late WorkbenchStore surfaces;
  late Set<String> known;

  void open({List<MigrationStep>? migrations}) {
    store = Store.open(profile, lock, migrations: migrations);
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
    profile = Directory.systemTemp.createTempSync('kumiko_widths_');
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

  int save(
    int revision,
    Map<String, Object?> document, {
    List<String> hidden = const [],
    PanelWidths? widths,
  }) => surfaces.save(
    WorkbenchSaveParams(
      revision: revision,
      workbench: document,
      panelWidths: widths,
    ),
    known,
    hiddenPanels: hidden,
  );

  Map<String, String> settings() => {
    for (final row in store.select(
      "SELECT key, value FROM setting WHERE key LIKE 'workbench.%'",
    ))
      row['key'] as String: row['value'] as String,
  };

  test('PS1 widths saved and loaded at the revision', () {
    save(
      12,
      snapshot(),
      widths: const PanelWidths(sidebar: 360, sessions: 420),
    );
    store.close();
    open();
    final restored = load();
    expect(restored.revision, 12);
    expect(
      surfaces.preferences(restored.revision).panelWidths,
      const PanelWidths(sidebar: 360, sessions: 420),
    );
  });

  test('PS2 a reset clears one width', () {
    save(1, snapshot(), widths: const PanelWidths(sidebar: 360, sessions: 420));
    save(2, snapshot(), widths: const PanelWidths(sidebar: 360));
    expect(
      surfaces.preferences(2).panelWidths,
      const PanelWidths(sidebar: 360),
    );
    expect(settings().keys, ['workbench.sidebarWidth']);
  });

  test('PS3 a save without widths leaves the stored widths', () {
    save(1, snapshot(), widths: const PanelWidths(sidebar: 360, sessions: 420));
    save(2, snapshot(tabs: 1));
    expect(
      surfaces.preferences(2).panelWidths,
      const PanelWidths(sidebar: 360, sessions: 420),
    );
  });

  test('PS4 a stale snapshot stores no widths', () {
    save(5, snapshot(), widths: const PanelWidths(sidebar: 300));
    expect(
      () => save(5, snapshot(), widths: const PanelWidths(sidebar: 480)),
      throwsA(
        isA<RpcException>().having(
          (e) => e.reason,
          'reason',
          ErrorCode.staleRevision,
        ),
      ),
    );
    expect(
      surfaces.preferences(5).panelWidths,
      const PanelWidths(sidebar: 300),
    );
    expect(
      () => surfaces.preferences(4),
      throwsA(
        isA<RpcException>().having(
          (e) => e.reason,
          'reason',
          ErrorCode.staleRevision,
        ),
      ),
    );
  });

  test('PS6 widths add no holdback at the size limit', () {
    for (var i = 0; i < 62; i++) {
      addWorkspace('f${i.toString().padLeft(31, '0')}');
    }
    expect(known, hasLength(64));
    final hidden = known.toList();
    final overhead = utf8.encode(jsonEncode(snapshot(tabs: 100))).length;
    final full = snapshot(tabs: 100, padding: maxWorkbenchBytes - overhead);
    expect(utf8.encode(jsonEncode(full)).length, maxWorkbenchBytes);

    save(1, full, hidden: hidden);
    final without = load();
    save(
      2,
      full,
      hidden: hidden,
      widths: const PanelWidths(
        sidebar: double.maxFinite,
        sessions: double.maxFinite,
      ),
    );
    final withWidths = load();

    expect(withWidths.workbench, without.workbench);
    expect(withWidths.unreadable, without.unreadable);
    expect(withWidths.upgradeNotice, without.upgradeNotice);
    final preferences = surfaces.preferences(withWidths.revision);
    expect(preferences.hiddenPanels, unorderedEquals(hidden));
    expect(
      preferences.panelWidths,
      const PanelWidths(sidebar: double.maxFinite, sessions: double.maxFinite),
    );
  });

  test('PS7 the store stays at version 10 and the version-10 migration set '
      'opens it', () {
    // The host before this change (main with per-agent-default-profiles)
    // supports store version 10 and refuses a newer one. This checks the
    // schema side only: the store is reopened with the first ten migrations,
    // through the current reader code.
    const older = 10;
    expect(store.userVersion, older);
    save(1, snapshot(), widths: const PanelWidths(sidebar: 360, sessions: 420));
    // The widths are plain rows of the existing setting table: no new table,
    // column or store version for an older host to refuse.
    expect(store.userVersion, older);
    expect(settings(), {
      'workbench.sidebarWidth': '360.0',
      'workbench.sessionsWidth': '420.0',
    });
    store.close();
    open(migrations: schemaMigrations.sublist(0, older));
    expect(store.userVersion, older);
    expect(load().workbench, snapshot());
  });
}
