import 'dart:convert';
import 'dart:io';

import 'package:domain/domain.dart';
import 'package:host/src/ledger.dart';
import 'package:host/src/profile_lock.dart';
import 'package:host/src/store/store.dart';
import 'package:host/src/workbench_store.dart';
import 'package:host_protocol/host_protocol.dart';
import 'package:test/test.dart';

typedef Json = Map<String, Object?>;

/// A pane bound to [ws] with [stateBytes] bytes of state.
Json pane(String id, String? ws, {int stateBytes = 0}) => {
  'type': 'pane',
  'id': id,
  'kind': 'terminal',
  'workspace': ws,
  'item': id,
  'state': {if (stateBytes > 0) 'pad': 'x' * stateBytes},
};

/// A tab holding [ids] as a chain of horizontal splits.
Json tab(String id, String? ws, List<String> ids, {int stateBytes = 0}) {
  Json node(int i) => i == ids.length - 1
      ? pane(ids[i], ws, stateBytes: stateBytes)
      : {
          'type': 'split',
          'id': '$id-s$i',
          'direction': 'horizontal',
          'ratio': 0.5,
          'first': pane(ids[i], ws, stateBytes: stateBytes),
          'second': node(i + 1),
        };
  return {'id': id, 'focusedPane': ids.first, 'root': node(0)};
}

/// A format 3 surface of [ws] with [panes] panes named `<prefix><n>`, in tabs
/// of at most 16 panes.
Json surface(String? ws, int panes, {String? prefix, int stateBytes = 0}) {
  final p = prefix ?? '${ws ?? 'scratch'}-';
  final tabs = <Json>[];
  for (var start = 0, t = 0; start < panes; start += 16, t++) {
    final ids = [for (var i = start; i < panes && i < start + 16; i++) '$p$i'];
    tabs.add(tab('${p}t$t', ws, ids, stateBytes: stateBytes));
  }
  return {
    'format': 3,
    'tabs': tabs,
    'activeTab': tabs.isEmpty ? null : tabs.first['id'],
    'recent': <String>[],
  };
}

Json workbench(Map<String?, Json> surfaces, {String? selected}) => {
  'selected': selected,
  'sidebarCollapsed': false,
  'surfaces': [
    for (final e in surfaces.entries) {'workspace': e.key, 'layout': e.value},
  ],
};

List<String> paneIdsOf(Json layout) {
  final ids = <String>[];
  void walk(Json n) {
    if (n['type'] == 'pane') {
      ids.add(n['id']! as String);
    } else {
      walk(n['first']! as Json);
      walk(n['second']! as Json);
    }
  }

  for (final t in (layout['tabs']! as List).cast<Json>()) {
    walk(t['root']! as Json);
  }
  return ids;
}

void main() {
  late Directory profile;
  late ProfileLock lock;
  late Store store;
  late WorkbenchStore surfaces;

  setUp(() async {
    profile = Directory.systemTemp.createTempSync('kumiko_workbench_');
    lock = (await ProfileLock.tryAcquire(profile))!;
    store = Store.open(profile, lock);
    surfaces = WorkbenchStore(store, Ledger(store));
  });

  tearDown(() async {
    store.close();
    await lock.release();
    profile.deleteSync(recursive: true);
  });

  /// Writes workspace rows straight into the store, in list order.
  void addWorkspace(String id, {String? path}) => store.execute(
    'INSERT INTO workspace VALUES (?, ?, ?, ?, ?)',
    [id, path ?? '/$id', 'identity-$id', id, 'x'],
  );

  /// The workspace records a load answers with, in list order.
  List<WorkspaceRecord> records() => [
    for (final r in store.select(
      'SELECT id, path, label, identity FROM workspace ORDER BY rowid',
    ))
      WorkspaceRecord(
        id: r['id'] as String,
        path: r['path'] as String,
        label: r['label'] as String,
        identity: r['identity'] as String,
        availability: Availability.checking,
        seq: 0,
        cleanup: const WorkspaceCleanup(groups: 0),
      ),
  ];

  Set<String> known() => {for (final r in records()) r.id};

  /// Writes a surface row straight into the store.
  void storeSurface(String? ws, Object layout, {String? unreadable}) =>
      store.execute('INSERT OR REPLACE INTO surface VALUES (?, ?, ?, ?)', [
        ws ?? 'scratch',
        layout is String ? layout : jsonEncode(layout),
        unreadable,
        'x',
      ]);

  Map<String, ({String layout, String? unreadable})> rows() => {
    for (final r in store.select('SELECT * FROM surface'))
      r['id'] as String: (
        layout: r['layout'] as String,
        unreadable: r['unreadable'] as String?,
      ),
  };

  WorkbenchLoadResult load() => surfaces.load(records(), cleanupRevision: 1);

  Map<String?, Json> loaded(WorkbenchLoadResult r) => {
    for (final s in (r.workbench['surfaces']! as List).cast<Json>())
      s['workspace'] as String?: s['layout']! as Json,
  };

  Future<int> save(Json wb, int revision, {bool dismiss = false}) =>
      Future.sync(
        () => surfaces.save(
          WorkbenchSaveParams(
            workbench: wb,
            revision: revision,
            dismissNotice: dismiss,
          ),
          known(),
        ),
      );

  Future<RpcException> refused(Future<Object?> call) async {
    try {
      await call;
    } on RpcException catch (e) {
      return e;
    }
    fail('expected an RpcException');
  }

  int answerBytes(WorkbenchLoadResult r) =>
      utf8.encode(jsonEncode(r.toJson())).length;

  group('a workbench too large to load', () {
    // Each path holds 4,096 bytes, nearly all of a character JSON escapes as
    // six bytes.
    String longPath(int i) =>
        '${'\u0001' * (maxPathBytes - 3)}${i.toString().padLeft(3, '0')}';

    test('a store whose inherited workspace list leaves no room holds back '
        'surfaces from the end of the load order, kept and marked, with '
        'every path whole', () async {
      for (var i = 0; i < 30; i++) {
        addWorkspace('w$i', path: longPath(i));
      }
      // Four surfaces of about 90 KiB each, 360 KiB together.
      for (final w in ['w0', 'w1', 'w2', 'w3']) {
        storeSurface(w, surface(w, 20, stateBytes: 4000));
      }
      final before = rows();

      final answer = load();

      expect(answerBytes(answer), lessThanOrEqualTo(maxControlMessage - 1024));
      final held = [for (final u in answer.unreadable) u.workspace];
      expect(held, isNotEmpty);
      expect(held.last, 'w3', reason: 'the last in load order goes first');
      expect(
        loaded(answer).keys.toList(),
        ['w0', 'w1', 'w2', 'w3'].take(4 - held.length).toList(),
      );
      for (final w in held) {
        expect(rows()[w]!.layout, before[w]!.layout);
        expect(rows()[w]!.unreadable, contains('too large to load'));
      }
      final sent = WorkbenchLoadResult.fromJson(answer.toJson()).workspaces;
      expect(
        [for (final r in sent) r.path],
        [for (final r in records()) r.path],
      );
      expect(sent.first.path.length, maxPathBytes);
      // Held back once, it stays held back: the next load does not read it.
      expect([for (final u in load().unreadable) u.workspace], held);
    });

    test('when the held-back notices themselves do not fit, the load is '
        'refused and no surface is marked', () async {
      // A workspace list that fits alone, with less room left than three
      // held-back notices take.
      var n = 0;
      int room() => maxControlMessage - 1024 - answerBytes(load());
      while (room() > 20000) {
        addWorkspace('w$n', path: longPath(n));
        n++;
      }
      final left = room();
      expect(left, greaterThan(300));
      addWorkspace('pad', path: '\u0001' * ((left - 300) ~/ 6));
      expect(answerBytes(load()), lessThanOrEqualTo(maxControlMessage - 1024));
      for (final w in ['w0', 'w1', 'w2']) {
        storeSurface(w, surface(w, 20, stateBytes: 4000));
      }

      final e = await refused(Future.sync(load));

      expect(e.reason, ErrorCode.layoutInvalid);
      expect(e.message, contains('workspace list'));
      for (final w in ['w0', 'w1', 'w2']) {
        expect(rows()[w]!.unreadable, isNull, reason: w);
      }
    });

    test(
      "an upgrade notice's reason is sent within the reason limit",
      () async {
        store.execute('UPDATE workbench_state SET upgrade_notice = ?', [
          jsonEncode({
            'splitTabs': 0,
            'leftOut': 0,
            'unreadable': 'x' * (maxReasonBytes * 4),
          }),
        ]);
        final notice = load().upgradeNotice!;
        expect(
          utf8.encode(notice['unreadable']! as String).length,
          lessThanOrEqualTo(maxReasonBytes),
        );
      },
    );

    test('a folder opened later holds back the last stored surface that does '
        'not fit at the next load', () async {
      for (var i = 0; i < 26; i++) {
        addWorkspace('w$i', path: longPath(i));
      }
      for (final w in ['w0', 'w1', 'w2', 'w3']) {
        storeSurface(w, surface(w, 20, stateBytes: 4000));
      }
      final first = load();
      expect(first.unreadable, isEmpty);
      expect(loaded(first).length, 4);

      for (var i = 26; i < 32; i++) {
        addWorkspace('w$i', path: longPath(i));
      }
      final next = load();

      expect(answerBytes(next), lessThanOrEqualTo(maxControlMessage - 1024));
      expect(next.unreadable.map((u) => u.workspace), contains('w3'));
      expect(loaded(next).keys, contains('w0'));
      expect(next.workspaces.length, 32);
    });
  });

  test('a snapshot over 384 KiB is refused layout-invalid and the stored rows '
      'are unchanged', () async {
    addWorkspace('A');
    await save(workbench({'A': surface('A', 2)}), 1);
    final before = rows();

    final e = await refused(
      save(
        workbench({
          'A': surface('A', 40, stateBytes: 4000),
          null: surface(null, 60, stateBytes: 4000),
        }),
        2,
      ),
    );

    expect(e.reason, ErrorCode.layoutInvalid);
    expect(e.message, contains('$maxWorkbenchBytes'));
    expect(rows(), before);
    expect(load().revision, 1);
  });

  /// A Scratch layout of 100 panes that leave out their null workspace and
  /// item, padded so its canonical form is [canonical] bytes.
  Json strippedScratch(int canonical) {
    final layout = surface(null, 100, stateBytes: 3000);
    final panes = <Json>[];
    void strip(Json node) {
      if (node['type'] == 'pane') {
        node
          ..remove('workspace')
          ..remove('item');
        panes.add(node);
      } else {
        strip(node['first']! as Json);
        strip(node['second']! as Json);
      }
    }

    for (final t in (layout['tabs']! as List).cast<Json>()) {
      strip(t['root']! as Json);
    }
    int size() => utf8
        .encode(encodeSurface(surfaceFromJson(layout, workspace: null)))
        .length;
    var extra = canonical - size();
    for (final p in panes) {
      final state = p['state']! as Json;
      final add = extra < 1000 ? extra : 1000;
      state['pad'] = '${state['pad']}${'x' * add}';
      extra -= add;
    }
    expect(extra, 0);
    expect(size(), canonical);
    return layout;
  }

  test('a snapshot whose layouts fit as stored but whose whole snapshot '
      'does not is refused', () async {
    addWorkspace('A');
    final a = surface('A', 2);
    final aBytes = utf8
        .encode(encodeSurface(surfaceFromJson(a, workspace: 'A')))
        .length;
    // The canonical layouts together are 20 bytes under the bound; the
    // snapshot's own fields and surface wrappers take it over.
    final snapshot = workbench({
      null: strippedScratch(maxWorkbenchBytes - 20 - aBytes),
      'A': a,
    });
    expect(
      utf8.encode(jsonEncode(snapshot)).length,
      lessThan(maxWorkbenchBytes),
    );
    final whole = utf8
        .encode(encodeWorkbench(decodeWorkbench(jsonEncode(snapshot))))
        .length;
    expect(whole, greaterThan(maxWorkbenchBytes));

    final e = await refused(save(snapshot, 1));

    expect(e.reason, ErrorCode.layoutInvalid);
    expect(e.message, contains('$maxWorkbenchBytes'));
  });

  test('stored layouts that fit but whose whole snapshot does not hold the '
      'last surface back, so the desktop can save what it loads', () async {
    addWorkspace('A');
    final a = surface('A', 2);
    final aBytes = utf8
        .encode(encodeSurface(surfaceFromJson(a, workspace: 'A')))
        .length;
    storeSurface(null, strippedScratch(maxWorkbenchBytes - 20 - aBytes));
    storeSurface('A', a);

    final answer = load();

    expect([for (final u in answer.unreadable) u.workspace], ['A']);
    expect(rows()['A']!.unreadable, heldBackReason);
    final restored = workbenchFromJson(answer.workbench);
    expect(restored.surfaces.keys, [null]);
    expect(
      utf8.encode(encodeWorkbench(restored)).length,
      lessThanOrEqualTo(maxWorkbenchBytes),
    );
  });

  test('a snapshot that fits only because it leaves out null fields is '
      'refused, so every stored workbench loads again', () async {
    addWorkspace('A');
    await save(workbench({'A': surface('A', 2)}), 1);
    final before = rows();

    // Scratch panes with no workspace and no item: the stored form writes
    // both as null, about 30 bytes more for each of the 100 panes.
    final layout = surface(null, 100, stateBytes: 3000);
    final panes = <Json>[];
    void strip(Json node) {
      if (node['type'] == 'pane') {
        node
          ..remove('workspace')
          ..remove('item');
        panes.add(node);
      } else {
        strip(node['first']! as Json);
        strip(node['second']! as Json);
      }
    }

    for (final t in (layout['tabs']! as List).cast<Json>()) {
      strip(t['root']! as Json);
    }
    final snapshot = workbench({null: layout});
    final size = utf8.encode(jsonEncode(snapshot)).length;
    var extra = maxWorkbenchBytes - 500 - size;
    for (final p in panes) {
      final state = p['state']! as Json;
      final add = extra < 1000 ? extra : 1000;
      state['pad'] = '${state['pad']}${'x' * add}';
      extra -= add;
    }
    expect(extra, 0);
    expect(
      utf8.encode(jsonEncode(snapshot)).length,
      lessThan(maxWorkbenchBytes),
    );

    final e = await refused(save(snapshot, 2));

    expect(e.reason, ErrorCode.layoutInvalid);
    expect(e.message, contains('$maxWorkbenchBytes'));
    expect(rows(), before);
    expect(load().unreadable, isEmpty);
  });

  test(
    'a stored surface that fits only because it leaves out null fields '
    'is held unreadable, and the others load as the desktop reads them',
    () async {
      addWorkspace('A');
      storeSurface('A', surface('A', 2));
      // Scratch panes with no workspace and no item, stored just under the
      // bound; written back in full they pass it.
      final layout = surface(null, 100, stateBytes: 3000);
      final panes = <Json>[];
      void strip(Json node) {
        if (node['type'] == 'pane') {
          node
            ..remove('workspace')
            ..remove('item');
          panes.add(node);
        } else {
          strip(node['first']! as Json);
          strip(node['second']! as Json);
        }
      }

      for (final t in (layout['tabs']! as List).cast<Json>()) {
        strip(t['root']! as Json);
      }
      var extra =
          maxWorkbenchBytes - 200 - utf8.encode(jsonEncode(layout)).length;
      for (final p in panes) {
        final state = p['state']! as Json;
        final add = extra < 1000 ? extra : 1000;
        state['pad'] = '${state['pad']}${'x' * add}';
        extra -= add;
      }
      expect(extra, 0);
      storeSurface(null, layout);

      final answer = load();

      expect([for (final u in answer.unreadable) u.workspace], [null]);
      expect(loaded(answer).keys, ['A']);
      expect(rows()['scratch']!.unreadable, contains('$maxWorkbenchBytes'));
      // The desktop reads the answer with the same bound.
      expect(workbenchFromJson(answer.workbench).surfaces.keys, ['A']);
    },
  );

  group('an unreadable surface', () {
    setUp(() {
      addWorkspace('A');
      addWorkspace('B');
      storeSurface('A', '{"format":3,"tabs":"broken"}');
      storeSurface('B', surface('B', 1));
    });

    test('saves without A keep A\'s unreadable row, and the next load reports '
        'it again', () async {
      final first = load();
      expect(first.unreadable.single.workspace, 'A');
      expect(first.unreadable.single.reason, isNotEmpty);
      final marked = rows()['A']!;
      expect(marked.unreadable, isNotNull);

      await save(workbench({'B': surface('B', 2)}), 1);
      await save(workbench({'B': surface('B', 3)}), 2);

      expect(rows()['A'], marked);
      final next = load();
      expect(next.unreadable.single.workspace, 'A');
      expect(loaded(next).keys, ['B']);
    });

    test('a save holding a tab of A replaces A\'s unreadable row and clears '
        'its mark', () async {
      load();
      await save(workbench({'A': surface('A', 1), 'B': surface('B', 1)}), 1);

      expect(rows()['A']!.unreadable, isNull);
      final next = load();
      expect(next.unreadable, isEmpty);
      expect(paneIdsOf(loaded(next)['A']!), ['A-0']);
    });
  });

  group('stored surfaces that conflict', () {
    test('of two surfaces sharing a pane id the first in load order opens; '
        'the second is marked and kept, and later saves of the first '
        'succeed', () async {
      addWorkspace('A');
      addWorkspace('B');
      storeSurface('A', surface('A', 1, prefix: 'same-'));
      final b = surface('B', 1, prefix: 'same-');
      storeSurface('B', b);

      final answer = load();

      expect(paneIdsOf(loaded(answer)['A']!), ['same-0']);
      expect(answer.unreadable.single.workspace, 'B');
      expect(answer.unreadable.single.reason, contains('same-'));
      expect(rows()['B']!.layout, jsonEncode(b));
      expect(rows()['B']!.unreadable, isNotNull);
      expect(
        await save(workbench({'A': surface('A', 2, prefix: 'same-')}), 1),
        1,
      );
      expect(rows()['B']!.layout, jsonEncode(b));
    });

    test('a surface rejected for the pane limit stays out after the limit '
        'frees up (69, 60 and 59 panes)', () async {
      addWorkspace('A');
      addWorkspace('B');
      storeSurface(null, surface(null, 69));
      storeSurface('A', surface('A', 60));
      storeSurface('B', surface('B', 59));

      final first = load();
      expect(loaded(first).keys, unorderedEquals([null, 'B']));
      expect(first.unreadable.single.workspace, 'A');
      expect(first.unreadable.single.reason, contains('128 panes'));

      await save(workbench({null: surface(null, 9), 'B': surface('B', 59)}), 1);
      final next = load();

      expect(loaded(next).keys, unorderedEquals([null, 'B']));
      expect(next.unreadable.single.workspace, 'A');
      expect(paneIdsOf(jsonDecode(rows()['A']!.layout) as Json).length, 60);
    });

    test('a stored surface holding another workspace\'s pane is marked '
        'unreadable and its pane is in no surface', () async {
      addWorkspace('A');
      addWorkspace('B');
      storeSurface('A', surface('A', 1));
      storeSurface('B', surface('A', 1, prefix: 'stray-'));

      final answer = load();

      expect(answer.unreadable.single.workspace, 'B');
      expect(answer.unreadable.single.reason, contains('bound to A'));
      expect(rows()['B']!.unreadable, isNotNull);
      final all = [for (final s in loaded(answer).values) ...paneIdsOf(s)];
      expect(all, ['A-0']);
    });
  });

  test('a save whose surface for B holds a pane of A is refused '
      'layout-invalid and changes nothing', () async {
    addWorkspace('A');
    addWorkspace('B');
    await save(workbench({'A': surface('A', 1)}), 1);
    final before = rows();

    final e = await refused(
      save(
        workbench({
          'A': surface('A', 1),
          'B': surface('A', 1, prefix: 'moved-'),
        }),
        2,
      ),
    );

    expect(e.reason, ErrorCode.layoutInvalid);
    expect(e.message, contains('bound to A'));
    expect(rows(), before);
    expect(load().revision, 1);
  });

  test('an invalid stored layout of A opens A empty with a notice naming A '
      'and the reason, and B with its tabs', () async {
    addWorkspace('A');
    addWorkspace('B');
    final bad = surface('A', 1)..['activeTab'] = 'gone';
    storeSurface('A', bad);
    storeSurface('B', surface('B', 2));

    final answer = load();

    expect(loaded(answer).keys, ['B']);
    expect(paneIdsOf(loaded(answer)['B']!), ['B-0', 'B-1']);
    expect(answer.unreadable.single.workspace, 'A');
    expect(answer.unreadable.single.reason, contains('activeTab'));
    expect(answer.workspaces.map((w) => w.id), ['A', 'B']);
  });

  test('one save stores every surface, the window state and the revision, '
      'deletes omitted surfaces and clears a dismissed notice', () async {
    addWorkspace('A');
    store.execute(
      "UPDATE workbench_state SET upgrade_notice = '{\"splitTabs\":1}'",
    );
    expect(load().upgradeNotice, {'splitTabs': 1});

    await save(
      workbench({null: surface(null, 1), 'A': surface('A', 1)}, selected: 'A'),
      1,
    );
    var answer = load();
    expect(loaded(answer).keys, [null, 'A']);
    expect(answer.workbench['selected'], 'A');
    expect(answer.upgradeNotice, isNotNull);

    await save(workbench({'A': surface('A', 1)}), 2, dismiss: true);
    answer = load();
    expect(rows().keys, ['A']);
    expect(answer.workbench['selected'], isNull);
    expect(answer.upgradeNotice, isNull);
    expect(answer.revision, 2);

    final stale = await refused(save(workbench({}), 2));
    expect(stale.reason, ErrorCode.staleRevision);
    expect(storedRevisionOf(stale), 2);
  });

  test('a selection naming a removed workspace loads as Scratch', () async {
    addWorkspace('A');
    await save(workbench({}, selected: 'A'), 1);
    store.execute("DELETE FROM workspace WHERE id = 'A'");

    expect(load().workbench['selected'], isNull);
  });
}
