import 'dart:convert';
import 'dart:io';

import 'package:domain/domain.dart';
import 'package:host/src/profile_lock.dart';
import 'package:host/src/store/store.dart';
import 'package:host/src/store/store_error.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

typedef Json = Map<String, Object?>;

Json pane(String id, String? workspace, {String kind = 'terminal'}) => {
  'type': 'pane',
  'id': id,
  'kind': kind,
  'workspace': workspace,
  'item': id,
  'state': {'key': id},
};

Json split(String id, Json first, Json second) => {
  'type': 'split',
  'id': id,
  'direction': 'vertical',
  'ratio': 0.4,
  'first': first,
  'second': second,
};

Json tab(String id, Json root, String focus) => {
  'id': id,
  'focusedPane': focus,
  'root': root,
};

// Fill a valid v8 snapshot up to its byte limit without exceeding the state
// bound on any single pane. The marked, unreadable row is outside the snapshot.
Map<String?, Json> fullSnapshot() {
  Json surface(List<Json> tabs) => {
    'format': 3,
    'tabs': tabs,
    'activeTab': tabs.first['id'],
    'recent': <String>[],
  };

  final scratch = [for (var i = 0; i < 100; i++) pane('p$i', null)];
  final surfaces = {
    null: surface([
      for (final (i, node) in scratch.indexed) tab('t$i', node, 'p$i'),
    ]),
    'root': surface([
      tab('main', split('s', pane('a', 'root'), pane('b', 'root')), 'b'),
    ]),
    'missing': surface([
      tab('chat', pane('session', 'missing', kind: 'agent-chat'), 'session'),
    ]),
  };
  String snapshot() => jsonEncode({
    'selected': 'missing',
    'sidebarCollapsed': true,
    'surfaces': [
      for (final e in surfaces.entries) {'workspace': e.key, 'layout': e.value},
    ],
  });

  final extra = maxWorkbenchBytes - utf8.encode(snapshot()).length;
  for (final (i, node) in scratch.indexed) {
    final state = node['state']! as Json;
    final bytes =
        extra ~/ scratch.length + (i < extra % scratch.length ? 1 : 0);
    state['key'] = '${state['key']}${'x' * bytes}';
  }
  final canonical = encodeWorkbench(decodeWorkbench(snapshot()));
  expect(utf8.encode(canonical).length, maxWorkbenchBytes);
  return surfaces;
}

void main() {
  late Directory profile;
  late ProfileLock lock;
  late File file;

  setUp(() async {
    profile = Directory.systemTemp.createTempSync('kumiko_frame_');
    file = File(p.join(profile.path, 'kumiko.db'));
    lock = (await ProfileLock.tryAcquire(profile))!;
  });

  tearDown(() async {
    await lock.release();
    profile.deleteSync(recursive: true);
  });

  T withStore<T>(T Function(Store) body, {List<MigrationStep>? steps}) {
    final store = Store.open(
      profile,
      lock,
      migrations: steps ?? schemaMigrations.take(9).toList(),
    );
    try {
      return body(store);
    } finally {
      store.close();
    }
  }

  void seedFolders(Store store) {
    final root = Directory(p.join(profile.path, 'root'))..createSync();
    Directory(p.join(root.path, 'child')).createSync();
    for (final e in {
      'root': root.path,
      'child': p.join(root.path, 'child'),
      'missing': p.join(profile.path, 'missing'),
    }.entries) {
      store.execute('INSERT INTO workspace VALUES (?, ?, ?, ?, ?)', [
        e.key,
        e.value,
        'identity-${e.key}',
        e.key,
        'then',
      ]);
    }
    store.execute(
      "INSERT INTO agent_session VALUES ('session', 'claude', NULL, 'acp', "
      "'1', 'native', 'coding', 'local', ?, 'identity-missing', 'missing', "
      "'then', 'then', NULL, NULL)",
      [p.join(profile.path, 'missing')],
    );
  }

  void seedMixedTab() {
    withStore((store) {
      seedFolders(store);
      final layout = jsonEncode({
        'format': 2,
        'tabs': [
          tab(
            'mixed',
            split(
              'outer',
              split(
                'dirs',
                pane('a', 'root'),
                pane('b', 'child', kind: 'future'),
              ),
              split(
                'rest',
                pane('session', 'missing', kind: 'agent-chat'),
                pane('d', null),
              ),
            ),
            'b',
          ),
          tab('orphan', pane('gone', 'forgotten'), 'gone'),
        ],
        'activeTab': 'mixed',
        'recent': ['b', 'd'],
        'sidebar': {'collapsed': true, 'selected': 'child'},
      });
      store.execute(
        'UPDATE working_set SET layout = ?, layout_format = 2, revision = 17',
        [layout],
      );
    }, steps: schemaMigrations.take(7).toList());
  }

  Map<String, List<List<Object?>>> rows(ResultSet Function(String) select) => {
    for (final table in [
      'workspace',
      'working_set',
      'agent_session',
      'surface',
      'workbench_state',
    ])
      table: [
        for (final r in select('SELECT * FROM $table ORDER BY 1')) r.values,
      ],
  };

  Map<String, List<List<Object?>>> snapshot(Store store) => rows(store.select);

  void expectV9(Store store) {
    final columns = store.select('PRAGMA table_info(frame_preference)');
    expect(columns.map((r) => (r['name'], r['type'], r['pk'])), [
      ('workspace_id', 'TEXT', 1),
    ]);
    expect(store.userVersion, 9);
    expect(store.select('SELECT * FROM frame_preference'), isEmpty);
  }

  test('S1 Existing surfaces', () {
    final v8 = schemaMigrations.take(8).toList();
    final before = withStore((store) {
      seedFolders(store);
      for (final e in fullSnapshot().entries) {
        store.execute('INSERT INTO surface VALUES (?, ?, NULL, ?)', [
          e.key ?? 'scratch',
          jsonEncode(e.value),
          'then',
        ]);
      }
      store.execute(
        "INSERT INTO workspace VALUES ('bad', ?, 'ib', 'bad', 'then')",
        [p.join(profile.path, 'bad')],
      );
      store.execute(
        "INSERT INTO surface VALUES ('bad', '{broken', 'cannot decode', 'then')",
      );
      store.execute(
        "UPDATE working_set SET layout = 'old unreadable copy', "
        'layout_format = 2, revision = 4',
      );
      store.execute(
        "UPDATE workbench_state SET selected = 'missing', sidebar_collapsed = 1, "
        'upgrade_notice = ?, revision = 23',
        ['{"splitTabs":1,"leftOut":2,"unreadable":null}'],
      );
      return snapshot(store);
    }, steps: v8);

    withStore((store) {
      expectV9(store);
      expect(snapshot(store), before);
    });
    final bytes = file.readAsBytesSync();
    expect(
      () => withStore(snapshot, steps: v8),
      throwsA(
        isA<StoreNewer>()
            .having((e) => e.storeVersion, 'store', 9)
            .having((e) => e.supportedVersion, 'supported', 8),
      ),
    );
    expect(file.readAsBytesSync(), bytes);
    expect(withStore(snapshot), before);
  });

  test('S2 Earlier mixed tab', () {
    seedMixedTab();
    final migrated = withStore((store) {
      expectV9(store);
      final state = store.select('SELECT * FROM workbench_state').single;
      expect(state['selected'], 'child');
      expect(state['sidebar_collapsed'], 1);
      expect(state['revision'], 17);
      expect(jsonDecode(state['upgrade_notice']! as String), {
        'splitTabs': 1,
        'leftOut': 1,
        'unreadable': null,
      });
      final roots = <String, Object?>{};
      for (final row in store.select('SELECT * FROM surface')) {
        final layout = jsonDecode(row['layout']! as String) as Json;
        expect(layout['format'], 3);
        final only = (layout['tabs']! as List<Object?>).single! as Json;
        expect(only['focusedPane'], (only['root']! as Json)['id']);
        expect(layout['activeTab'], only['id']);
        roots[row['id']! as String] = only['root'];
      }
      expect(roots, {
        'root': pane('a', 'root'),
        'child': pane('b', 'child', kind: 'future'),
        'missing': pane('session', 'missing', kind: 'agent-chat'),
        'scratch': pane('d', null),
      });
      return snapshot(store);
    });
    expect(withStore(snapshot), migrated);
  });

  test('S3 Interrupted upgrade', () {
    seedMixedTab();
    final fault = StateError('injected after creating preferences');
    var reachedCommit = false;
    Map<String, List<List<Object?>>>? committed;
    for (final interrupt in [false, true]) {
      final steps = <MigrationStep>[
        ...schemaMigrations.take(8),
        for (final step in schemaMigrations.skip(8).take(1))
          (db) {
            committed ??= rows(db.select);
            step(db);
            db.execute("INSERT INTO frame_preference VALUES ('root')");
            if (!interrupt) throw fault;
            // Veto SQLite's commit after both the DDL and user_version bump.
            // SQLite rolls back the transaction before Store sees the failure.
            db.commitFilter = () {
              reachedCommit = true;
              return false;
            };
          },
      ];
      expect(
        () => withStore(snapshot, steps: steps),
        throwsA(
          isA<StoreMigrationFailed>()
              .having((e) => e.fromVersion, 'from', 8)
              .having((e) => e.toVersion, 'to', 9)
              .having(
                (e) => e.cause,
                'cause',
                interrupt ? isA<SqliteException>() : same(fault),
              ),
        ),
      );
      expect(reachedCommit, interrupt);
      final raw = sqlite3.open(file.path, mode: OpenMode.readOnly);
      try {
        expect(raw.select('PRAGMA user_version').single.values.single, 8);
        expect(raw.select('PRAGMA table_info(frame_preference)'), isEmpty);
        expect(rows(raw.select), committed);
      } finally {
        raw.close();
      }
    }
    withStore((store) {
      expectV9(store);
      expect(snapshot(store), committed);
    });
  });
}
