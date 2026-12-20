import 'dart:convert';
import 'dart:io';

import 'package:host/src/ledger.dart';
import 'package:host/src/profile_lock.dart';
import 'package:host/src/store/store.dart';
import 'package:host/src/store/store_error.dart';
import 'package:host/src/workbench_store.dart';
import 'package:host_protocol/host_protocol.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

void main() {
  late Directory profile;
  late ProfileLock lock;

  setUp(() async {
    profile = Directory.systemTemp.createTempSync('kumiko_store_');
    final acquired = await ProfileLock.tryAcquire(profile);
    lock = acquired!;
  });

  tearDown(() async {
    await lock.release();
    profile.deleteSync(recursive: true);
  });

  File dbFile() => File('${profile.path}${Platform.pathSeparator}kumiko.db');

  Set<String> names() => profile
      .listSync()
      .map((e) => e.uri.pathSegments.where((s) => s.isNotEmpty).last)
      .toSet();

  group('runtime_default migration', () {
    Store old(String id) =>
        Store.open(profile, lock, migrations: schemaMigrations.take(9).toList())
          ..execute("INSERT INTO setting VALUES ('default_runtime', ?)", [id]);

    void check(String id, List<Object?>? expected) {
      final store = Store.open(
        profile,
        lock,
        migrations: schemaMigrations.take(10).toList(),
      );
      addTearDown(store.close);
      expect(store.userVersion, 10);
      expect(
        store.select('SELECT * FROM runtime_default').map((row) => row.values),
        expected == null ? isEmpty : [expected],
      );
      expect(
        store
            .select("SELECT value FROM setting WHERE key = 'default_runtime'")
            .single['value'],
        id,
      );
    }

    test('Claude Code built-in was the default', () {
      old('builtin:claude-code').close();
      check('builtin:claude-code', [
        'claude-code',
        'builtin:claude-code',
        'Claude Code',
      ]);
    });

    test('A user Codex profile was the default', () {
      old('custom')
        ..execute(
          "INSERT INTO runtime_profile VALUES ('custom', 'Nightly', 'codex', 'cmd', '[]', '{}', 'a', 'a')",
        )
        ..close();
      check('custom', ['codex', 'custom', 'Nightly']);
    });

    test('The default profile was already removed', () {
      final store = old('gone');
      for (final (id, kind, updated) in [
        ('first', 'omp', 'b'),
        ('second', 'codex', 'b'),
        ('third', 'claude-code', 'a'),
      ]) {
        store.execute(
          'INSERT INTO agent_session(id, runtime_kind, runtime_profile_id, adapter_name, adapter_version, '
          'native_session_id, role, target_host, target_path, target_identity, created_at, updated_at) '
          "VALUES (?, ?, 'gone', 'adapter', '1', 'thread', 'coding', 'local', '/p', 'p', 'a', ?)",
          [id, kind, updated],
        );
      }
      store.close();
      check('gone', ['codex', 'gone', 'gone']);
    });

    test('Removed default with no trace of its kind', () {
      old('gone').close();
      check('gone', null);
    });

    test('Migration fails part way', () {
      old('builtin:omp').close();
      final migrate = schemaMigrations[9];
      final steps = schemaMigrations.take(9).toList()
        ..add((db) {
          migrate(db);
          db.execute('INSERT INTO missing_table VALUES (1)');
        });
      expect(
        () => Store.open(profile, lock, migrations: steps),
        throwsA(isA<StoreError>()),
      );
      final store = Store.open(
        profile,
        lock,
        migrations: schemaMigrations.take(9).toList(),
      );
      addTearDown(store.close);
      expect(store.userVersion, 9);
      expect(
        store.select(
          "SELECT name FROM sqlite_master WHERE name = 'runtime_default'",
        ),
        isEmpty,
      );
      expect(
        store
            .select("SELECT value FROM setting WHERE key = 'default_runtime'")
            .single['value'],
        'builtin:omp',
      );
    });
  });

  group('v11 runtime settings schema', () {
    final v10 = schemaMigrations.take(10).toList();
    const args =
        '["--mode","rpc","--approval-mode=never","--thinking",'
        '"high","--model","old","--provider","old","--preset","old",'
        '"--auto-approve","--plan-yolo"]';

    void seedV10() {
      Store.open(profile, lock, migrations: v10)
        ..execute(
          "INSERT INTO runtime_profile VALUES ('p', 'OMP work', 'omp', "
          "'omp', ?, '{\"PROFILE\":\"work\"}', 'created', 'updated')",
          [args],
        )
        ..execute("INSERT INTO runtime_default VALUES ('omp', 'p', 'OMP work')")
        ..execute('''
CREATE TRIGGER refuse_runtime_rewrite BEFORE UPDATE ON runtime_profile
BEGIN SELECT RAISE(ABORT, 'runtime profile rewritten'); END
''')
        ..execute('''
CREATE TRIGGER refuse_runtime_delete BEFORE DELETE ON runtime_profile
BEGIN SELECT RAISE(ABORT, 'runtime profile deleted'); END
''')
        ..close();
    }

    test('Upgrade keeps a profile\'s meaning', () {
      seedV10();
      final store = Store.open(profile, lock);
      addTearDown(store.close);
      expect(store.userVersion, 11);
      expect(store.select('SELECT * FROM runtime_profile').single.values, [
        'p',
        'OMP work',
        'omp',
        'omp',
        args,
        '{"PROFILE":"work"}',
        'created',
        'updated',
        null,
        null,
        null,
      ]);
      expect(store.select('SELECT * FROM runtime_default').single.values, [
        'omp',
        'p',
        'OMP work',
      ]);
      expect(
        store.select(
          "SELECT value FROM setting WHERE key = 'agents.permissions'",
        ),
        isEmpty,
      );
      final settingsColumns = store
          .select('PRAGMA table_info(runtime_profile)')
          .skip(8)
          .map((r) => (r['name'], r['type'], r['notnull']));
      expect(settingsColumns, [
        ('model', 'TEXT', 0),
        ('reasoning_effort', 'TEXT', 0),
        ('permissions', 'TEXT', 0),
      ]);
      expect(
        store
            .select('PRAGMA table_info(runtime_builtin_edit)')
            .map((r) => (r['name'], r['type'], r['notnull'], r['pk'])),
        [
          ('id', 'TEXT', 0, 1),
          ('runtime_kind', 'TEXT', 1, 0),
          ('edits_json', 'TEXT', 1, 0),
          ('updated_at', 'TEXT', 1, 0),
        ],
      );
      expect(store.select('SELECT * FROM runtime_builtin_edit'), isEmpty);
    });

    test(
      'v11 migration rolls back together with the version and new columns',
      () {
        seedV10();
        final migrate = schemaMigrations[10];
        expect(
          () => Store.open(
            profile,
            lock,
            migrations: [
              ...v10,
              (db) {
                migrate(db);
                db.execute('INSERT INTO missing_table VALUES (1)');
              },
            ],
          ),
          throwsA(isA<StoreError>()),
        );
        final store = Store.open(profile, lock, migrations: v10);
        addTearDown(store.close);
        expect(store.userVersion, 10);
        expect(
          store.select('PRAGMA table_info(runtime_profile)'),
          hasLength(8),
        );
        expect(
          store.select('PRAGMA table_info(runtime_builtin_edit)'),
          isEmpty,
        );
        expect(
          store.select('SELECT args_json FROM runtime_profile').single.values,
          [args],
        );
      },
    );
  });

  group('v5 runtime schema', () {
    List<MigrationStep> v4() => schemaMigrations.take(4).toList();

    void seedV4() {
      Store.open(profile, lock, migrations: v4())
        ..execute(
          "INSERT INTO host_instance VALUES (3, 1, 'a', NULL, NULL, 'x', 'a', 0)",
        )
        ..execute(
          "INSERT INTO unit VALUES ('c', 3, 'terminal', '/p', 'i', 'running', NULL, NULL, NULL, 'a', 'a')",
        )
        ..execute("INSERT INTO workspace VALUES ('w', '/p', 'i', 'label', 'a')")
        ..execute(
          "UPDATE working_set SET layout = '{\"format\":2}', layout_format = 2, revision = 7",
        )
        ..execute(
          "INSERT INTO shell_profile VALUES ('s', 'shell', 'sh', '[]', NULL, '{}', 'a', 'a')",
        )
        ..execute("INSERT INTO setting VALUES ('default_profile', 's')")
        ..close();
    }

    Map<String, List<List<Object?>>> oldRows(Store store) => {
      for (final table in [
        'host_instance',
        'unit',
        'workspace',
        'working_set',
        'shell_profile',
        'setting',
      ])
        table: [
          for (final row in store.select('SELECT * FROM $table ORDER BY 1'))
            row.values,
        ],
    };

    test('v4 migrates to v5 preserving every old row and exact new schema', () {
      seedV4();
      final old = Store.open(profile, lock, migrations: v4());
      final before = oldRows(old);
      old.close();
      final store = Store.open(
        profile,
        lock,
        migrations: schemaMigrations.take(5).toList(),
      );
      addTearDown(store.close);
      expect(store.userVersion, 5);
      expect(oldRows(store), before);
      expect(
        store
            .select("SELECT name FROM sqlite_master WHERE type='table'")
            .map((r) => r['name'])
            .toSet(),
        {...before.keys, 'runtime_profile', 'agent_session'},
      );
      expect(
        store
            .select('PRAGMA table_info(runtime_profile)')
            .map((r) => r['name']),
        [
          'id',
          'name',
          'runtime_kind',
          'executable',
          'args_json',
          'env_json',
          'created_at',
          'updated_at',
        ],
      );
      expect(
        store.select('PRAGMA table_info(agent_session)').map((r) => r['name']),
        [
          'id',
          'runtime_kind',
          'runtime_profile_id',
          'adapter_name',
          'adapter_version',
          'native_session_id',
          'role',
          'target_host',
          'target_path',
          'target_identity',
          'workspace_id',
          'created_at',
          'updated_at',
        ],
      );
      for (final table in ['runtime_profile', 'agent_session']) {
        expect(
          store
              .select('PRAGMA table_info($table)')
              .where((r) => r['pk'] == 1)
              .map((r) => r['name']),
          ['id'],
        );
      }
      expect(
        store
            .select('PRAGMA table_info(agent_session)')
            .where(
              (r) =>
                  r['name'] == 'runtime_profile_id' ||
                  r['name'] == 'workspace_id',
            )
            .map((r) => r['notnull']),
        [0, 0],
      );
    });

    test('v5 role check accepts coding only and profile deletion keeps native record', () {
      final store = Store.open(
        profile,
        lock,
        migrations: schemaMigrations.take(5).toList(),
      );
      addTearDown(store.close);
      store.execute(
        "INSERT INTO runtime_profile VALUES ('r', 'Claude', 'claude-code', 'node', '[]', '{}', 'a', 'a')",
      );
      void insert(String id, String role) => store.execute(
        'INSERT INTO agent_session VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
        [
          id,
          'claude-code',
          'r',
          'adapter',
          '0.99.1',
          'native',
          role,
          'local',
          '/p',
          'i',
          null,
          'a',
          'a',
        ],
      );
      insert('s', 'coding');
      final before = store.select('SELECT * FROM agent_session').single.values;
      expect(() => insert('bad', 'chat'), throwsA(isA<SqliteException>()));
      store.execute("DELETE FROM runtime_profile WHERE id = 'r'");
      expect(store.select('SELECT * FROM agent_session').single.values, before);
    });

    test('fault inside v5 rolls back schema data and user_version to v4', () {
      seedV4();
      final old = Store.open(profile, lock, migrations: v4());
      final before = oldRows(old);
      old.close();
      expect(
        () => Store.open(
          profile,
          lock,
          migrations: [
            ...v4(),
            (db) {
              schemaMigrations[4](db);
              db.execute("DELETE FROM shell_profile");
              throw StateError('injected v5 fault');
            },
          ],
        ),
        throwsA(
          isA<StoreMigrationFailed>()
              .having((e) => e.fromVersion, 'from', 4)
              .having((e) => e.toVersion, 'to', 5)
              .having(
                (e) => e.cause,
                'injected fault after the actual v5 step',
                isA<StateError>().having(
                  (e) => e.message,
                  'message',
                  'injected v5 fault',
                ),
              ),
        ),
      );
      final store = Store.open(profile, lock, migrations: v4());
      addTearDown(store.close);
      expect(store.userVersion, 4);
      expect(oldRows(store), before);
      expect(
        store.select(
          "SELECT name FROM sqlite_master WHERE name IN ('runtime_profile','agent_session')",
        ),
        isEmpty,
      );
    });

    test('v4-only reader refuses v5 with database bytes unchanged', () {
      Store.open(
        profile,
        lock,
        migrations: schemaMigrations.take(5).toList(),
      ).close();
      final before = dbFile().readAsBytesSync();
      expect(
        () => Store.open(profile, lock, migrations: v4()),
        throwsA(
          isA<StoreNewer>()
              .having((e) => e.storeVersion, 'store', 5)
              .having((e) => e.supportedVersion, 'supported', 4),
        ),
      );
      expect(dbFile().readAsBytesSync(), before);
    });
  });

  group('v6 exit kind', () {
    List<MigrationStep> v5() => schemaMigrations.take(5).toList();

    void seedV5() {
      Store.open(profile, lock, migrations: v5())
        ..execute(
          "INSERT INTO host_instance VALUES (3, 1, 'a', NULL, NULL, 'x', 'a', 1)",
        )
        ..execute(
          "INSERT INTO host_instance VALUES (4, 2, 'b', 9, 'c', 'y', 'b', 0)",
        )
        ..execute(
          "INSERT INTO unit VALUES ('c', 4, 'terminal', '/p', 'i', 'running', NULL, NULL, NULL, 'a', 'a')",
        )
        ..close();
    }

    List<List<Object?>> rows(Store store, String table) => [
      for (final r in store.select('SELECT * FROM $table ORDER BY 1')) r.values,
    ];

    test('v5 migrates to v6 keeping every row with a null exit kind', () {
      seedV5();
      final old = Store.open(profile, lock, migrations: v5());
      final before = rows(old, 'host_instance');
      final unitBefore = rows(old, 'unit');
      old.close();

      final store = Store.open(
        profile,
        lock,
        migrations: schemaMigrations.take(6).toList(),
      );
      addTearDown(store.close);

      expect(store.userVersion, 6);
      expect(
        store.select('PRAGMA table_info(host_instance)').map((r) => r['name']),
        [
          'id',
          'host_pid',
          'host_started_at',
          'desktop_pid',
          'desktop_started_at',
          'os',
          'opened_at',
          'closed_cleanly',
          'exit_kind',
        ],
      );
      final column = store
          .select('PRAGMA table_info(host_instance)')
          .singleWhere((r) => r['name'] == 'exit_kind');
      expect(column['type'], 'TEXT');
      expect(column['notnull'], 0);
      expect(column['dflt_value'], isNull);
      expect([
        for (final r in rows(store, 'host_instance')) r.sublist(0, 8),
      ], before);
      expect(
        rows(store, 'host_instance').map((r) => r.last),
        everyElement(isNull),
      );
      expect(rows(store, 'unit'), unitBefore);
    });

    test('exit kind accepts quit and null only', () {
      final store = Store.open(profile, lock);
      addTearDown(store.close);
      void insert(int id, String? kind) => store.execute(
        'INSERT INTO host_instance(id, host_pid, host_started_at, os, '
        'opened_at, closed_cleanly, exit_kind) '
        "VALUES (?, 1, 'a', 'x', 'a', 0, ?)",
        [id, kind],
      );
      insert(1, 'quit');
      insert(2, null);
      expect(() => insert(3, 'unexpected'), throwsA(isA<SqliteException>()));
      expect(() => insert(4, ''), throwsA(isA<SqliteException>()));
      expect(
        store
            .select('SELECT id, exit_kind FROM host_instance ORDER BY id')
            .map((r) => [r['id'], r['exit_kind']]),
        [
          [1, 'quit'],
          [2, null],
        ],
      );
    });

    test('fault inside v6 rolls back the column and user_version to v5', () {
      seedV5();
      final old = Store.open(profile, lock, migrations: v5());
      final before = rows(old, 'host_instance');
      old.close();

      expect(
        () => Store.open(
          profile,
          lock,
          migrations: [
            ...v5(),
            (db) {
              schemaMigrations[5](db);
              throw StateError('injected v6 fault');
            },
          ],
        ),
        throwsA(
          isA<StoreMigrationFailed>()
              .having((e) => e.fromVersion, 'from', 5)
              .having((e) => e.toVersion, 'to', 6)
              .having((e) => e.cause, 'cause', isA<StateError>()),
        ),
      );

      final store = Store.open(profile, lock, migrations: v5());
      addTearDown(store.close);
      expect(store.userVersion, 5);
      expect(rows(store, 'host_instance'), before);
      expect(
        store
            .select('PRAGMA table_info(host_instance)')
            .where((r) => r['name'] == 'exit_kind'),
        isEmpty,
      );
    });

    test('v5-only reader refuses v6 with database bytes unchanged', () {
      Store.open(
        profile,
        lock,
        migrations: schemaMigrations.take(6).toList(),
      ).close();
      final before = dbFile().readAsBytesSync();
      expect(
        () => Store.open(profile, lock, migrations: v5()),
        throwsA(
          isA<StoreNewer>()
              .having((e) => e.storeVersion, 'store', 6)
              .having((e) => e.supportedVersion, 'supported', 5),
        ),
      );
      expect(dbFile().readAsBytesSync(), before);
    });
  });

  test(
    'v6 OMP records migrate without inferring history and v6 refuses v7',
    () {
      final v6 = schemaMigrations.take(6).toList();
      final old = Store.open(profile, lock, migrations: v6);
      old.execute(
        "INSERT INTO agent_session VALUES ('old', 'omp', NULL, 'omp-rpc', "
        "'18.20.1', 'native', 'coding', 'local', '/old', 'identity', NULL, 'a', 'b')",
      );
      final before = old.select('SELECT * FROM agent_session').single.values;
      old.close();

      final migrated = Store.open(
        profile,
        lock,
        migrations: schemaMigrations.take(7).toList(),
      );
      try {
        expect(migrated.userVersion, 7);
        expect(migrated.select('SELECT * FROM agent_session').single.values, [
          ...before,
          null,
          null,
        ]);
        migrated.execute(
          'UPDATE agent_session SET omp_session_file = ? WHERE id = ?',
          ['/private/native.jsonl', 'old'],
        );
      } finally {
        migrated.close();
      }
      final bytesBeforeRefusal = dbFile().readAsBytesSync();
      expect(
        () => Store.open(profile, lock, migrations: v6),
        throwsA(isA<StoreNewer>().having((e) => e.storeVersion, 'version', 7)),
      );
      expect(dbFile().readAsBytesSync(), bytesBeforeRefusal);
      final reopened = Store.open(
        profile,
        lock,
        migrations: schemaMigrations.take(7).toList(),
      );
      addTearDown(reopened.close);
      expect(reopened.select('SELECT * FROM agent_session').single.values, [
        ...before,
        '/private/native.jsonl',
        null,
      ]);
    },
  );

  test('fresh store created at current version', () {
    final store = Store.open(profile, lock);
    addTearDown(store.close);

    expect(store.userVersion, currentSchemaVersion);
    expect(store.pragma('journal_mode'), 'wal');
    expect(store.pragma('synchronous'), 2); // FULL
    final tables = store
        .select("SELECT name FROM sqlite_master WHERE type='table'")
        .map((r) => r['name'] as String)
        .toSet();
    expect(
      tables,
      containsAll(<String>[
        'host_instance',
        'unit',
        'workspace',
        'working_set',
        'shell_profile',
        'setting',
      ]),
    );
    expect(dbFile().existsSync(), isTrue);
  });

  test('unit state CHECK rejects unknown states', () {
    final store = Store.open(profile, lock);
    addTearDown(store.close);
    store.execute(
      "INSERT INTO host_instance(id, host_pid, host_started_at, os, opened_at,"
      " closed_cleanly) VALUES (1, 1, 'a', 'x', 'a', 0)",
    );
    expect(
      () => store.execute(
        'INSERT INTO unit(containment_id, host_instance_id, kind, target_path,'
        " target_identity, state, created_at, updated_at)"
        " VALUES ('c', 1, 'k', 'p', 'i', 'bogus', 'a', 'a')",
      ),
      throwsA(isA<SqliteException>()),
    );
  });

  test('reopening an up-to-date store keeps its contents', () {
    var store = Store.open(profile, lock);
    store.execute(
      "INSERT INTO host_instance(id, host_pid, host_started_at, os, opened_at,"
      " closed_cleanly) VALUES (7, 1, 'a', 'x', 'a', 0)",
    );
    store.close();
    store = Store.open(profile, lock);
    addTearDown(store.close);
    expect(store.select('SELECT id FROM host_instance').single['id'], 7);
  });

  test('failing step rolls back version and contents', () {
    final v1 = <MigrationStep>[schemaMigrations.first];
    Store.open(profile, lock, migrations: v1).close();
    final before = _snapshot(dbFile());

    final steps = <MigrationStep>[
      ...v1,
      (db) {
        db.execute('CREATE TABLE half_done(x)');
        db.execute(
          "INSERT INTO host_instance(id, host_pid, host_started_at,"
          " os, opened_at, closed_cleanly) VALUES (9, 1, 'a', 'x', 'a', 0)",
        );
        throw StateError('boom');
      },
    ];

    expect(
      () => Store.open(profile, lock, migrations: steps),
      throwsA(
        isA<StoreMigrationFailed>()
            .having((e) => e.code, 'code', 'store-migration-failed')
            .having((e) => e.fromVersion, 'from', 1)
            .having((e) => e.toVersion, 'to', 2)
            .having((e) => e.cause, 'cause', isA<StateError>()),
      ),
    );

    final store = Store.open(profile, lock, migrations: v1);
    addTearDown(store.close);
    expect(store.userVersion, 1);
    expect(_snapshot(dbFile()), before);
    expect(
      store.select("SELECT name FROM sqlite_master WHERE name='half_done'"),
      isEmpty,
    );
  });

  test('failure in a later step keeps earlier completed steps', () {
    final steps = <MigrationStep>[
      ...schemaMigrations,
      (db) => db.execute('CREATE TABLE extra(x)'),
      (db) => throw StateError('boom'),
    ];
    expect(
      () => Store.open(profile, lock, migrations: steps),
      throwsA(
        isA<StoreMigrationFailed>()
            .having((e) => e.fromVersion, 'from', currentSchemaVersion + 1)
            .having((e) => e.toVersion, 'to', currentSchemaVersion + 2),
      ),
    );
    final db = sqlite3.open(dbFile().path);
    addTearDown(db.close);
    expect(
      db.select('PRAGMA user_version').single.values.first,
      currentSchemaVersion + 1,
    );
  });

  test('newer user_version is refused unchanged', () {
    final db = sqlite3.open(dbFile().path);
    db.execute('CREATE TABLE t(x)');
    db.execute('PRAGMA user_version = ${currentSchemaVersion + 1}');
    db.close();
    final before = dbFile().readAsBytesSync();
    final namesBefore = names();

    expect(
      () => Store.open(profile, lock),
      throwsA(
        isA<StoreNewer>()
            .having((e) => e.code, 'code', 'store-newer')
            .having((e) => e.storeVersion, 'store', currentSchemaVersion + 1)
            .having(
              (e) => e.supportedVersion,
              'supported',
              currentSchemaVersion,
            ),
      ),
    );

    expect(dbFile().readAsBytesSync(), before);
    expect(names(), namesBefore);
  });

  test('garbage file is left in place and reported with its path', () {
    final garbage = List<int>.generate(4096, (i) => (i * 31 + 7) & 0xff);
    dbFile().writeAsBytesSync(garbage);
    final namesBefore = names();

    expect(
      () => Store.open(profile, lock),
      throwsA(
        isA<StoreUnreadable>()
            .having((e) => e.code, 'code', 'store-unreadable')
            .having((e) => e.path, 'path', dbFile().path),
      ),
    );

    expect(dbFile().readAsBytesSync(), garbage);
    expect(names(), namesBefore);
  });

  test('v1 store with ledger rows migrates forward keeping every row', () {
    Store.open(
        profile,
        lock,
        migrations: <MigrationStep>[schemaMigrations.first],
      )
      ..execute(
        "INSERT INTO host_instance(id, host_pid, host_started_at, os,"
        " opened_at, closed_cleanly) VALUES (3, 1, 'a', 'x', 'a', 0)",
      )
      ..execute(
        'INSERT INTO unit(containment_id, host_instance_id, kind, target_path,'
        ' target_identity, state, created_at, updated_at)'
        " VALUES ('c1', 3, 'k', 'p', 'i', 'unresolved', 'a', 'a'),"
        " ('c2', 3, 'k', 'p', 'i', 'running', 'a', 'a')",
      )
      ..close();

    final store = Store.open(profile, lock);
    addTearDown(store.close);
    expect(store.userVersion, currentSchemaVersion);
    expect(
      store
          .select('SELECT containment_id FROM unit ORDER BY 1')
          .map((r) => r['containment_id']),
      ['c1', 'c2'],
    );
    expect(store.select('SELECT id FROM host_instance').single['id'], 3);

    final ws = store.select('SELECT * FROM working_set').single;
    expect(ws['id'], 'personal');
    expect(ws['kind'], 'personal');
    expect(ws['layout'], isNull);
    expect(ws['layout_format'], isNull);
    expect(ws['revision'], 0);
    expect(store.select('SELECT * FROM workspace'), isEmpty);
    expect(store.select('PRAGMA table_info(workspace)').map((r) => r['name']), [
      'id',
      'path',
      'identity',
      'label',
      'added_at',
    ]);
  });

  test('v2 store migrates to v3 keeping the ledger and the layout', () {
    final v2 = schemaMigrations.take(2).toList();
    Store.open(profile, lock, migrations: v2)
      ..execute(
        "INSERT INTO host_instance(id, host_pid, host_started_at, os,"
        " opened_at, closed_cleanly) VALUES (3, 1, 'a', 'x', 'a', 0)",
      )
      ..execute("INSERT INTO workspace VALUES ('w1', '/p', 'i', 'l', 'a')")
      ..execute("UPDATE working_set SET layout = '{}', revision = 4")
      ..close();

    final store = Store.open(
      profile,
      lock,
      migrations: schemaMigrations.take(3).toList(),
    );
    addTearDown(store.close);

    expect(store.userVersion, 3);
    expect(store.select('SELECT id FROM host_instance').single['id'], 3);
    expect(store.select('SELECT id FROM workspace').single['id'], 'w1');
    final ws = store.select('SELECT layout, revision FROM working_set').single;
    expect(ws['layout'], '{}');
    expect(ws['revision'], 4);
    expect(
      store.select('PRAGMA table_info(shell_profile)').map((r) => r['name']),
      [
        'id',
        'name',
        'executable',
        'args_json',
        'cwd',
        'env_json',
        'created_at',
        'updated_at',
      ],
    );
    final pk = store
        .select('PRAGMA table_info(shell_profile)')
        .where((r) => r['pk'] == 1)
        .map((r) => r['name']);
    expect(pk, ['id']);
    expect(store.select('PRAGMA table_info(setting)').map((r) => r['name']), [
      'key',
      'value',
    ]);
    expect(store.select('SELECT * FROM shell_profile'), isEmpty);
    expect(store.select('SELECT * FROM setting'), isEmpty);
  });

  group('v4 discards format 1 layouts', () {
    List<MigrationStep> upToV3() => schemaMigrations.take(3).toList();

    /// A v3 store holding every kind of record v4 must leave alone.
    void seedV3({String? layout, int? format, int revision = 0}) {
      Store.open(profile, lock, migrations: upToV3())
        ..execute(
          'INSERT INTO host_instance(id, host_pid, host_started_at, os,'
          " opened_at, closed_cleanly) VALUES (3, 1, 'a', 'x', 'a', 0)",
        )
        ..execute(
          'INSERT INTO unit(containment_id, host_instance_id, kind,'
          ' target_path, target_identity, state, created_at, updated_at)'
          " VALUES ('c1', 3, 'k', 'p', 'i', 'unresolved', 'a', 'a')",
        )
        ..execute("INSERT INTO workspace VALUES ('w1', '/p', 'i', 'l', 'a')")
        ..execute(
          "INSERT INTO shell_profile VALUES ('u1', 'n', '/bin/sh', '[]',"
          " NULL, '{}', 'a', 'a')",
        )
        ..execute("INSERT INTO setting VALUES ('default_profile', 'u1')")
        ..execute(
          'UPDATE working_set SET layout = ?, layout_format = ?, revision = ?',
          [layout, format, revision],
        )
        ..close();
    }

    Map<String, List<List<Object?>>> others(Store store) => {
      for (final table in [
        'host_instance',
        'unit',
        'workspace',
        'shell_profile',
        'setting',
      ])
        table: [
          for (final r in store.select('SELECT * FROM $table ORDER BY 1'))
            r.values,
        ],
    };

    test('a format 1 layout is discarded and the row and revision kept', () {
      seedV3(layout: '{"format":1,"root":{}}', format: 1, revision: 7);
      final before = Store.open(profile, lock, migrations: upToV3());
      final othersBefore = others(before);
      final updatedAt = before
          .select('SELECT updated_at FROM working_set')
          .single['updated_at'];
      before.close();

      final store = Store.open(
        profile,
        lock,
        migrations: schemaMigrations.take(4).toList(),
      );
      addTearDown(store.close);

      expect(store.userVersion, 4);
      final ws = store.select('SELECT * FROM working_set').single;
      expect(ws['id'], 'personal');
      expect(ws['kind'], 'personal');
      expect(ws['layout'], isNull);
      expect(ws['layout_format'], isNull);
      expect(ws['revision'], 7);
      expect(ws['updated_at'], updatedAt);
      expect(others(store), othersBefore);
    });

    test('a null layout migrates and nothing changes', () {
      seedV3(revision: 2);
      final before = Store.open(profile, lock, migrations: upToV3());
      final wsBefore = before.select('SELECT * FROM working_set').single.values;
      final othersBefore = others(before);
      before.close();

      final store = Store.open(
        profile,
        lock,
        migrations: schemaMigrations.take(4).toList(),
      );
      addTearDown(store.close);

      expect(store.userVersion, 4);
      expect(store.select('SELECT * FROM working_set').single.values, wsBefore);
      expect(others(store), othersBefore);
    });

    test('a step list ending at v3 refuses the v4 store unchanged', () {
      seedV3(layout: '{"format":1}', format: 1, revision: 1);
      Store.open(
        profile,
        lock,
        migrations: schemaMigrations.take(4).toList(),
      ).close();
      final before = dbFile().readAsBytesSync();

      expect(
        () => Store.open(profile, lock, migrations: upToV3()),
        throwsA(
          isA<StoreNewer>()
              .having((e) => e.storeVersion, 'store', 4)
              .having((e) => e.supportedVersion, 'supported', 3),
        ),
      );

      expect(dbFile().readAsBytesSync(), before);
    });

    test('a fault inside the v4 step rolls back; the next open migrates', () {
      seedV3(layout: '{"format":1,"root":{}}', format: 1, revision: 5);
      final faulty = <MigrationStep>[
        ...upToV3(),
        (db) {
          schemaMigrations[3](db);
          throw StateError('injected');
        },
      ];

      expect(
        () => Store.open(profile, lock, migrations: faulty),
        throwsA(
          isA<StoreMigrationFailed>()
              .having((e) => e.fromVersion, 'from', 3)
              .having((e) => e.toVersion, 'to', 4)
              .having((e) => e.cause, 'cause', isA<StateError>()),
        ),
      );

      final raw = sqlite3.open(dbFile().path);
      expect(raw.select('PRAGMA user_version').single.values.first, 3);
      final row = raw.select('SELECT * FROM working_set').single;
      expect(row['layout'], '{"format":1,"root":{}}');
      expect(row['layout_format'], 1);
      expect(row['revision'], 5);
      raw.close();

      final store = Store.open(
        profile,
        lock,
        migrations: schemaMigrations.take(4).toList(),
      );
      addTearDown(store.close);
      expect(store.userVersion, 4);
      final ws = store.select('SELECT * FROM working_set').single;
      expect(ws['layout'], isNull);
      expect(ws['layout_format'], isNull);
      expect(ws['revision'], 5);
    });
  });

  test('workspace path is unique and working_set kind is checked', () {
    final store = Store.open(profile, lock);
    addTearDown(store.close);
    store.execute("INSERT INTO workspace VALUES ('w1', '/p', 'i', 'l', 'a')");
    expect(
      () => store.execute(
        "INSERT INTO workspace VALUES ('w2', '/p', 'i2', 'l', 'a')",
      ),
      throwsA(isA<SqliteException>()),
    );
    expect(
      () => store.execute(
        'INSERT INTO working_set(id, kind, updated_at)'
        " VALUES ('x', 'bogus', 'a')",
      ),
      throwsA(isA<SqliteException>()),
    );
  });

  group('v8 one surface per workspace', () {
    List<MigrationStep> upToV7() => schemaMigrations.take(7).toList();

    /// A v7 store with workspaces A and B, a saved session of A and the
    /// working_set row holding [layout].
    void seedV7({String? layout, int revision = 0}) {
      Store.open(profile, lock, migrations: upToV7())
        ..execute("INSERT INTO workspace VALUES ('A', '/a', 'ia', 'a', 'x')")
        ..execute("INSERT INTO workspace VALUES ('B', '/b', 'ib', 'b', 'x')")
        ..execute(
          "INSERT INTO agent_session VALUES ('s1', 'claude', NULL, 'acp', "
          "'1', 'native', 'coding', 'local', '/a', 'ia', 'A', 'x', 'x', "
          'NULL, NULL)',
        )
        ..execute(
          'UPDATE working_set SET layout = ?, layout_format = ?, revision = ?',
          [layout, layout == null ? null : 2, revision],
        )
        ..close();
    }

    String v2(List<Object?> tabs, {String? selected, String? active}) =>
        jsonEncode({
          'format': 2,
          'tabs': tabs,
          'activeTab':
              active ?? (tabs.isEmpty ? null : (tabs.first! as Map)['id']),
          'recent': <String>[],
          'sidebar': {'collapsed': true, 'selected': selected},
        });

    Map<String, Object?> pane(String id, String? ws) => {
      'type': 'pane',
      'id': id,
      'kind': 'terminal',
      'workspace': ws,
      'item': id,
      'state': <String, Object?>{},
    };

    Map<String, Object?> tab(String id, Map<String, Object?> root) => {
      'id': id,
      'focusedPane': root['id'],
      'root': root,
    };

    List<List<Object?>> rows(Store s, String table) => [
      for (final r in s.select('SELECT * FROM $table ORDER BY 1')) r.values,
    ];

    test('v7 moves each tab to its surface, keeps the revision and the '
        'window state, and stores the notice', () {
      seedV7(
        layout: v2([
          tab('t1', pane('a1', 'A')),
          tab('t2', pane('b1', 'B')),
          tab('t3', pane('n1', null)),
        ], selected: 'A'),
        revision: 9,
      );
      final store = Store.open(profile, lock);
      addTearDown(store.close);
      expect(store.userVersion, currentSchemaVersion);
      final surfaces = {
        for (final r in store.select('SELECT * FROM surface'))
          r['id']: jsonDecode(r['layout'] as String),
      };
      expect(surfaces.keys, unorderedEquals(['A', 'B', 'scratch']));
      expect(
        store.select('SELECT unreadable FROM surface').map((r) => r.values),
        everyElement([null]),
      );
      final state = store.select('SELECT * FROM workbench_state').single;
      expect(state['id'], 1);
      expect(state['selected'], 'A');
      expect(state['sidebar_collapsed'], 1);
      expect(state['revision'], 9);
      expect(jsonDecode(state['upgrade_notice'] as String), {
        'splitTabs': 0,
        'leftOut': 0,
        'unreadable': null,
      });
    });

    test('v8 with no layout, or after v4 discarded format 1, leaves every '
        'surface empty, Scratch selected and no notice', () {
      seedV7();
      final store = Store.open(profile, lock);
      expect(store.userVersion, currentSchemaVersion);
      expect(rows(store, 'surface'), isEmpty);
      final state = store.select('SELECT * FROM workbench_state').single;
      expect(state['selected'], isNull);
      expect(state['upgrade_notice'], isNull);
      store.close();
    });

    test('a format 1 store upgrades through v8 to Scratch with no tabs and '
        'no notice, workspaces kept', () {
      Store.open(profile, lock, migrations: schemaMigrations.take(3).toList())
        ..execute("INSERT INTO workspace VALUES ('A', '/a', 'ia', 'a', 'x')")
        ..execute(
          "UPDATE working_set SET layout = '{\"format\":1}', "
          'layout_format = 1, revision = 4',
        )
        ..close();
      final store = Store.open(profile, lock);
      addTearDown(store.close);
      expect(store.userVersion, currentSchemaVersion);
      expect(rows(store, 'surface'), isEmpty);
      final state = store.select('SELECT * FROM workbench_state').single;
      expect(state['selected'], isNull);
      expect(state['upgrade_notice'], isNull);
      expect(state['revision'], 4);
      expect(store.select('SELECT id FROM workspace').single['id'], 'A');
    });

    test('an unreadable v7 layout upgrades to empty surfaces with the reason '
        'in the notice; workspaces and session records stay', () {
      seedV7(layout: '{"format":2,"tabs":"broken"}', revision: 3);
      final store = Store.open(profile, lock);
      addTearDown(store.close);
      expect(rows(store, 'surface'), isEmpty);
      final notice = jsonDecode(
        store
                .select('SELECT upgrade_notice FROM workbench_state')
                .single
                .values
                .first!
            as String,
      ) as Map;
      expect(notice['unreadable'], contains('tabs must be a list'));
      expect(rows(store, 'workspace').length, 2);
      expect(rows(store, 'agent_session').single.first, 's1');
    });

    test('the working_set row is byte-identical after the upgrade and after '
        'later saves, readable or not', () {
      for (final layout in [
        v2([tab('t1', pane('a1', 'A'))], selected: 'A'),
        '{"format":2,"tabs":"broken"}',
      ]) {
        for (final suffix in ['', '-wal', '-shm']) {
          final f = File('${dbFile().path}$suffix');
          if (f.existsSync()) f.deleteSync();
        }
        seedV7(layout: layout, revision: 2);
        final raw = sqlite3.open(dbFile().path);
        final before = raw.select('SELECT * FROM working_set').single.values;
        raw.close();

        final store = Store.open(profile, lock);
        expect(store.select('SELECT * FROM working_set').single.values, before);
        // Two later saves through the workbench store itself.
        final surfaces = WorkbenchStore(store, Ledger(store));
        for (final selected in ['B', 'A']) {
          final revision = surfaces.load([], cleanupRevision: 0).revision;
          surfaces.save(
            WorkbenchSaveParams(
              workbench: {
                'selected': selected,
                'sidebarCollapsed': false,
                'surfaces': [
                  {
                    'workspace': 'B',
                    'layout': {
                      'format': 3,
                      'tabs': [
                        {
                          'id': 'tb',
                          'focusedPane': 'pb',
                          'root': {
                            'type': 'pane',
                            'id': 'pb',
                            'kind': 'terminal',
                            'workspace': 'B',
                            'item': 'pb',
                            'state': <String, Object?>{},
                          },
                        },
                      ],
                      'activeTab': 'tb',
                      'recent': <String>[],
                    },
                  },
                ],
              },
              revision: revision + 1,
              dismissNotice: true,
            ),
            {'A', 'B'},
          );
          expect(
            store.select('SELECT * FROM working_set').single.values,
            before,
          );
        }
        expect(rows(store, 'surface').map((r) => r.first), contains('B'));
        store.close();
      }
    });

    test('a fault inside the v8 step rolls back to v7; the next open '
        'migrates', () {
      final layout = v2([tab('t1', pane('a1', 'A'))], selected: 'A');
      seedV7(layout: layout, revision: 5);
      final faulty = <MigrationStep>[
        ...upToV7(),
        (db) {
          schemaMigrations[7](db);
          throw StateError('injected');
        },
      ];
      expect(
        () => Store.open(profile, lock, migrations: faulty),
        throwsA(
          isA<StoreMigrationFailed>()
              .having((e) => e.fromVersion, 'from', 7)
              .having((e) => e.toVersion, 'to', 8),
        ),
      );
      final raw = sqlite3.open(dbFile().path);
      expect(raw.select('PRAGMA user_version').single.values.first, 7);
      expect(
        raw.select(
          "SELECT name FROM sqlite_master WHERE name IN "
          "('surface', 'workbench_state')",
        ),
        isEmpty,
      );
      expect(
        raw.select('SELECT layout FROM working_set').single['layout'],
        layout,
      );
      raw.close();

      final store = Store.open(profile, lock);
      addTearDown(store.close);
      expect(store.userVersion, currentSchemaVersion);
      expect(store.select('SELECT id FROM surface').single['id'], 'A');
    });
  });
}

List<int> _snapshot(File f) {
  // Contents-level snapshot: checkpoint-independent via logical dump.
  final db = sqlite3.open(f.path, mode: OpenMode.readOnly);
  try {
    final rows = db.select(
      "SELECT type, name, sql FROM sqlite_master ORDER BY name",
    );
    final v = db.select('PRAGMA user_version').single.values.first;
    return '$v|${rows.map((r) => r.values.join(",")).join(";")}'.codeUnits;
  } finally {
    db.close();
  }
}
