import 'dart:convert';
import 'dart:io';

import 'package:sqlite3/sqlite3.dart';

import '../profile_lock.dart';
import 'layout_v8.dart';
import 'store_error.dart';

/// One forward migration step. It runs inside its own transaction, together
/// with the `user_version` bump.
typedef MigrationStep = void Function(Database db);

/// Forward-only host schema. Version 8 stores one layout per surface
/// (ADR 0021); version 9 adds preferences independent of layouts (ADR 0022).
///
/// C2: `working_set` holds the layout from before version 8. Nothing reads
/// or writes it after the version 8 step, which leaves it unchanged as the
/// way back if a conversion fault shows up later.
final List<MigrationStep> schemaMigrations = <MigrationStep>[
  (db) {
    db.execute('''
CREATE TABLE host_instance(
  id INTEGER PRIMARY KEY,
  host_pid INTEGER NOT NULL,
  host_started_at TEXT NOT NULL,
  desktop_pid INTEGER,
  desktop_started_at TEXT,
  os TEXT NOT NULL,
  opened_at TEXT NOT NULL,
  closed_cleanly INTEGER NOT NULL DEFAULT 0
)''');
    db.execute('''
CREATE TABLE unit(
  containment_id TEXT PRIMARY KEY,
  host_instance_id INTEGER NOT NULL REFERENCES host_instance(id),
  kind TEXT NOT NULL,
  target_path TEXT NOT NULL,
  target_identity TEXT NOT NULL,
  state TEXT NOT NULL CHECK (state IN ('pending','running','unresolved')),
  pid INTEGER,
  process_started_at TEXT,
  unresolved_reason TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
)''');
  },
  // v2 (design D3): workspaces and the personal working set. The v1 ledger
  // tables are untouched.
  (db) {
    db.execute('''
CREATE TABLE workspace(
  id TEXT PRIMARY KEY,
  path TEXT NOT NULL UNIQUE,
  identity TEXT NOT NULL,
  label TEXT NOT NULL,
  added_at TEXT NOT NULL
)''');
    db.execute('''
CREATE TABLE working_set(
  id TEXT PRIMARY KEY,
  kind TEXT NOT NULL CHECK (kind IN ('personal','project')),
  layout TEXT,
  layout_format INTEGER,
  revision INTEGER NOT NULL DEFAULT 0,
  updated_at TEXT NOT NULL
)''');
    db.execute(
      "INSERT INTO working_set(id, kind, layout, layout_format, revision,"
      " updated_at) VALUES ('personal', 'personal', NULL, NULL, 0,"
      " strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))",
    );
  },
  // v3 (host-terminals D6): user shell profiles and the settings table that
  // holds `default_profile`. Detected built-ins are never stored. The ledger
  // and layout tables are untouched.
  (db) {
    db.execute('''
CREATE TABLE shell_profile(
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  executable TEXT NOT NULL,
  args_json TEXT NOT NULL,
  cwd TEXT,
  env_json TEXT NOT NULL,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
)''');
    db.execute('''
CREATE TABLE setting(
  key TEXT PRIMARY KEY,
  value TEXT NOT NULL
)''');
  },
  // v4 (host-terminals D11, ADR 0011): tabs contain panes, layout format 2.
  // A stored format 1 layout is discarded by user decision, not converted and
  // not decoded. The working_set row and its revision stay, so later saves
  // remain revision-guarded; nothing else is touched.
  (db) {
    db.execute('UPDATE working_set SET layout = NULL, layout_format = NULL');
  },
  // v5 (agent sessions D7): argv profiles and native session references only.
  // Deliberately no profile/workspace foreign keys: removing either must not
  // mutate the immutable native session record. Built-ins remain memory-only.
  (db) {
    db.execute('''
CREATE TABLE runtime_profile(
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  runtime_kind TEXT NOT NULL,
  executable TEXT NOT NULL,
  args_json TEXT NOT NULL,
  env_json TEXT NOT NULL,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
)''');
    db.execute('''
CREATE TABLE agent_session(
  id TEXT PRIMARY KEY,
  runtime_kind TEXT NOT NULL,
  runtime_profile_id TEXT,
  adapter_name TEXT NOT NULL,
  adapter_version TEXT NOT NULL,
  native_session_id TEXT NOT NULL,
  role TEXT NOT NULL CHECK (role = 'coding'),
  target_host TEXT NOT NULL,
  target_path TEXT NOT NULL,
  target_identity TEXT NOT NULL,
  workspace_id TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
)''');
  },
  // v6 (app-exit-and-reopen D5): whether the desktop quit. NULL until the host
  // records a quit in `_finish`; every earlier row stays NULL (not quit).
  (db) {
    db.execute(
      'ALTER TABLE host_instance ADD COLUMN exit_kind TEXT '
      "CHECK (exit_kind IN ('quit'))",
    );
  },
  (db) {
    db.execute('ALTER TABLE agent_session ADD COLUMN omp_session_file TEXT');
    db.execute(
      'ALTER TABLE agent_session ADD COLUMN omp_history_unconfirmed TEXT',
    );
  },
  _v8Surfaces,
  // v9: only folders with Sessions hidden have a row, even without tabs.
  (db) {
    db.execute('CREATE TABLE frame_preference(workspace_id TEXT PRIMARY KEY)');
  },
  _v10RuntimeDefaults,
  _v11ProfileSettings,
];

/// Keep the existing profiles unset; missing agents.permissions reads as
/// fullAccess and does not need a row (profile-settings D2–D4).
void _v11ProfileSettings(Database db) {
  db.execute('ALTER TABLE runtime_profile ADD COLUMN model TEXT');
  db.execute('ALTER TABLE runtime_profile ADD COLUMN reasoning_effort TEXT');
  db.execute('ALTER TABLE runtime_profile ADD COLUMN permissions TEXT');
  db.execute('''
CREATE TABLE runtime_builtin_edit(
  id TEXT PRIMARY KEY,
  runtime_kind TEXT NOT NULL,
  edits_json TEXT NOT NULL,
  updated_at TEXT NOT NULL
)''');
}

/// Retains the old setting as historical data. There is no profile foreign
/// key: a removed profile stays named and is reported as missing.
void _v10RuntimeDefaults(Database db) {
  db.execute('''
CREATE TABLE runtime_default(
  runtime_kind TEXT PRIMARY KEY,
  profile_id TEXT NOT NULL,
  profile_name TEXT NOT NULL
)''');
  final legacy = db.select(
    "SELECT value FROM setting WHERE key = 'default_runtime'",
  );
  if (legacy.isEmpty) return;
  final id = legacy.single['value'] as String;
  final (kind, name) = switch (id) {
    'builtin:claude-code' => ('claude-code', 'Claude Code'),
    'builtin:codex' => ('codex', 'Codex'),
    'builtin:omp' => ('omp', 'OMP'),
    _ => _legacyRuntimeProfile(db, id),
  };
  if (kind == null) return;
  db.execute('INSERT INTO runtime_default VALUES (?, ?, ?)', [kind, id, name]);
}

(String?, String) _legacyRuntimeProfile(Database db, String id) {
  final profile = db.select(
    'SELECT runtime_kind, name FROM runtime_profile WHERE id = ?',
    [id],
  );
  if (profile.isNotEmpty) {
    final row = profile.single;
    return (row['runtime_kind'] as String, row['name'] as String);
  }
  final session = db.select(
    'SELECT runtime_kind FROM agent_session WHERE runtime_profile_id = ? '
    'ORDER BY updated_at DESC, rowid DESC LIMIT 1',
    [id],
  );
  return (
    session.isEmpty ? null : session.single['runtime_kind'] as String,
    id,
  );
}

/// v8 (project-surfaces D1, D5, D6): one `surface` row per workspace or
/// Scratch with a tab, and the single `workbench_state` row. The format 2
/// layout is converted by [convertLayoutToSurfaces]; `working_set` is left
/// unchanged.
void _v8Surfaces(Database db) {
  final old = db
      .select("SELECT layout, revision FROM working_set WHERE id = 'personal'")
      .single;
  final workspaces = [
    for (final r in db.select('SELECT id FROM workspace ORDER BY rowid'))
      r['id'] as String,
  ];
  final converted = convertLayoutToSurfaces(
    old['layout'] as String?,
    workspaces,
  );
  db.execute('''
CREATE TABLE surface(
  id TEXT PRIMARY KEY,
  layout TEXT NOT NULL,
  unreadable TEXT,
  updated_at TEXT NOT NULL
)''');
  db.execute('''
CREATE TABLE workbench_state(
  id INTEGER PRIMARY KEY CHECK (id = 1),
  selected TEXT,
  sidebar_collapsed INTEGER NOT NULL CHECK (sidebar_collapsed IN (0, 1)),
  upgrade_notice TEXT,
  revision INTEGER NOT NULL,
  updated_at TEXT NOT NULL
)''');
  const now = "strftime('%Y-%m-%dT%H:%M:%fZ', 'now')";
  for (final e in converted.surfaces.entries) {
    db.execute(
      'INSERT INTO surface(id, layout, unreadable, updated_at) '
      'VALUES (?, ?, NULL, $now)',
      [e.key, jsonEncode(e.value)],
    );
  }
  db.execute(
    'INSERT INTO workbench_state(id, selected, sidebar_collapsed, '
    'upgrade_notice, revision, updated_at) VALUES (1, ?, ?, ?, ?, $now)',
    [
      converted.selected,
      converted.sidebarCollapsed ? 1 : 0,
      converted.notice == null ? null : jsonEncode(converted.notice!.toJson()),
      old['revision'] as int,
    ],
  );
}

int get currentSchemaVersion => schemaMigrations.length;

/// The host's local SQLite store (ADR 0003, ADR 0008).
class Store {
  Store._(this._db);

  final Database _db;

  /// Opens `<profile>/kumiko.db`, migrating it forward. Requires a held
  /// [lock]; an existing store is never reset, truncated or downgraded.
  static Store open(
    Directory profile,
    ProfileLock lock, {
    List<MigrationStep>? migrations,
  }) {
    if (!lock.isHeld || lock.profile.path != profile.path) {
      throw ArgumentError('the profile lock must be held for this profile');
    }
    final steps = migrations ?? schemaMigrations;
    final path = '${profile.path}${Platform.pathSeparator}kumiko.db';

    // Check an existing file read-only first: nothing here writes to it.
    if (File(path).existsSync()) {
      final version = _readVersion(path);
      if (version > steps.length) {
        throw StoreNewer(storeVersion: version, supportedVersion: steps.length);
      }
    }

    final Database db;
    try {
      db = sqlite3.open(path);
    } on SqliteException catch (e) {
      throw StoreUnreadable(path: path, cause: e);
    }
    try {
      db.execute('PRAGMA journal_mode = WAL');
      db.execute('PRAGMA synchronous = FULL');
      _migrate(db, steps);
    } on StoreError {
      db.close();
      rethrow;
    } on SqliteException catch (e) {
      db.close();
      throw StoreUnreadable(path: path, cause: e);
    } catch (_) {
      db.close();
      rethrow;
    }
    return Store._(db);
  }

  static int _readVersion(String path) {
    Database? db;
    try {
      db = sqlite3.open(path, mode: OpenMode.readOnly);
      return db.select('PRAGMA user_version').single.values.first! as int;
    } on SqliteException catch (e) {
      throw StoreUnreadable(path: path, cause: e);
    } finally {
      db?.close();
    }
  }

  static void _migrate(Database db, List<MigrationStep> steps) {
    var version = db.select('PRAGMA user_version').single.values.first! as int;
    while (version < steps.length) {
      final to = version + 1;
      db.execute('BEGIN IMMEDIATE');
      try {
        steps[version](db);
        db.execute('PRAGMA user_version = $to');
        db.execute('COMMIT');
      } catch (e) {
        try {
          db.execute('ROLLBACK');
        } on SqliteException {
          // Transaction already gone; nothing to roll back.
        }
        throw StoreMigrationFailed(
          fromVersion: version,
          toVersion: to,
          cause: e,
        );
      }
      version = to;
    }
  }

  int get userVersion =>
      _db.select('PRAGMA user_version').single.values.first! as int;

  /// Value of a PRAGMA, for diagnostics and tests.
  Object? pragma(String name) => _db.select('PRAGMA $name').single.values.first;

  ResultSet select(String sql, [List<Object?> parameters = const []]) =>
      _db.select(sql, parameters);

  void execute(String sql, [List<Object?> parameters = const []]) =>
      _db.execute(sql, parameters);

  void close() => _db.close();
}
