import 'dart:convert';

import 'package:domain/domain.dart';
import 'package:host_protocol/host_protocol.dart';
import 'package:sqlite3/sqlite3.dart';

import 'ledger.dart';
import 'store/layout_v8.dart' show scratchSurface;
import 'store/store.dart';

/// Bytes a load answer may take, leaving room in the control message for the
/// JSON-RPC envelope around it (ADR 0021 decision 7).
const int loadAnswerBudget = maxControlMessage - 1024;

/// Why a surface is held back from a load (design D4).
const String heldBackReason =
    'the workbench is too large to load beside the workspace list';

const int _maxPreferenceBytes = 16 * 1024;

/// Workbench layouts, window state and panel preferences under one revision.
class WorkbenchStore {
  WorkbenchStore(this._store, this._ledger);

  final Store _store;
  final Ledger _ledger;

  T _guard<T>(T Function() body) {
    try {
      return body();
    } on SqliteException catch (e) {
      throw RpcException(ErrorCode.storeError, 'workbench store failed: $e');
    }
  }

  static String _rowId(String? workspace) => workspace ?? scratchSurface;

  static const _now = "strftime('%Y-%m-%dT%H:%M:%fZ', 'now')";

  ({String? selected, bool collapsed, String? notice, int revision}) _state() =>
      _guard(() {
        final r = _store.select('SELECT * FROM workbench_state').single;
        return (
          selected: r['selected'] as String?,
          collapsed: r['sidebar_collapsed'] == 1,
          notice: r['upgrade_notice'] as String?,
          revision: r['revision'] as int,
        );
      });

  /// The stored revision.
  int get revision => _state().revision;

  /// Reads panel preferences separately from the load answer. A caller that
  /// lost the race with a save must reload the snapshot too.
  List<String> hiddenPanels(int revision) => _guard(() {
    final stored = _state().revision;
    if (revision != stored) {
      throw staleRevision(stored, 'revision $revision does not match $stored');
    }
    return [
      for (final row in _store.select(
        'SELECT workspace_id FROM frame_preference ORDER BY workspace_id',
      ))
        row['workspace_id'] as String,
    ];
  });

  void _mark(String? workspace, String reason) => _guard(
    () => _store.execute('UPDATE surface SET unreadable = ? WHERE id = ?', [
      clampUtf8(reason, maxReasonBytes),
      _rowId(workspace),
    ]),
  );

  /// The load answer for [workspaces], given in list order.
  ///
  /// Surfaces are read Scratch first, then the workspaces in list order. A
  /// row already marked unreadable is not read again. A row that does not
  /// decode, holds a pane of another workspace, repeats an id already read or
  /// passes a limit together with those already read is marked with the
  /// reason and reported. When the answer would pass [loadAnswerBudget],
  /// readable surfaces are held back from the end of the load order, and
  /// marked, until it fits. No path is shortened and no record is dropped.
  WorkbenchLoadResult load(
    List<WorkspaceRecord> workspaces, {
    required int cleanupRevision,
  }) {
    final state = _state();
    final rows = _guard(
      () => {
        for (final r in _store.select(
          'SELECT id, layout, unreadable FROM surface',
        ))
          r['id'] as String: (
            layout: r['layout'] as String,
            unreadable: r['unreadable'] as String?,
          ),
      },
    );
    final order = <String?>[null, for (final w in workspaces) w.id];
    final reader = SurfaceReader();
    final readable = <String?, LayoutDocument>{};
    final unreadable = <String?, String>{};
    for (final w in order) {
      final row = rows[_rowId(w)];
      if (row == null) continue;
      if (row.unreadable case final reason?) {
        unreadable[w] = reason;
        continue;
      }
      try {
        // The answer carries each surface re-encoded, and the desktop
        // measures it that way: the stored text is read on its own, then
        // its canonical form is what counts against the shared bound.
        final alone = SurfaceReader().read(w, row.layout);
        readable[w] = reader.readJson(w, surfaceToJson(alone));
      } on LayoutInvalid catch (e) {
        _mark(w, e.reason);
        unreadable[w] = e.reason;
      }
    }

    final known = {for (final w in workspaces) w.id};
    final selected = state.selected != null && known.contains(state.selected)
        ? state.selected
        : null;
    final notice = state.notice == null
        ? null
        : {...jsonDecode(state.notice!) as Map<String, Object?>};
    if (notice?['unreadable'] case final String reason) {
      notice!['unreadable'] = clampUtf8(reason, maxReasonBytes);
    }

    WorkbenchDocument document() => WorkbenchDocument(
      surfaces: readable,
      selected: selected,
      sidebarCollapsed: state.collapsed,
    );

    WorkbenchLoadResult answer() => WorkbenchLoadResult(
      workbench: workbenchToJson(document()),
      unreadable: [
        for (final w in order)
          if (unreadable[w] case final reason?)
            UnreadableSurface(workspace: w, reason: reason),
      ],
      upgradeNotice: notice,
      revision: state.revision,
      workspaces: workspaces,
      cleanupRevision: cleanupRevision,
    );

    // The desktop saves back the whole snapshot it is given, so that
    // snapshot must fit the save bound as well as the answer its budget.
    bool fits(WorkbenchLoadResult r) =>
        utf8.encode(jsonEncode(r.workbench)).length <= maxWorkbenchBytes &&
        utf8.encode(jsonEncode(r.toJson())).length <= loadAnswerBudget;
    var result = answer();
    // Surfaces are marked only once the answer is known to fit, so a load
    // that cannot be answered leaves every row as it was.
    final held = <String?>[];
    while (readable.isNotEmpty && !fits(result)) {
      final last = order.lastWhere(readable.containsKey);
      readable.remove(last);
      unreadable[last] = heldBackReason;
      held.add(last);
      result = answer();
    }
    if (!fits(result)) {
      throw RpcException(
        ErrorCode.layoutInvalid,
        'the workspace list leaves no room for the workbench, even with '
        'every surface held back',
      );
    }
    for (final w in held) {
      _mark(w, heldBackReason);
    }
    return result;
  }

  /// Validates [params] against the [known] workspaces; the snapshot decoded.
  WorkbenchDocument validate(WorkbenchSaveParams params, Set<String> known) {
    final WorkbenchDocument document;
    try {
      // The size bound applies to the snapshot as received, re-encoded.
      document = decodeWorkbench(jsonEncode(params.workbench));
    } on LayoutInvalid catch (e) {
      throw RpcException(ErrorCode.layoutInvalid, e.reason);
    }
    // The rows are stored in their canonical form, which writes out fields
    // the snapshot may leave out, and a load hands the whole snapshot back
    // in that form for the desktop to save again: it must fit too.
    if (utf8.encode(encodeWorkbench(document)).length > maxWorkbenchBytes) {
      throw RpcException(
        ErrorCode.layoutInvalid,
        'the workbench exceeds $maxWorkbenchBytes bytes as stored',
      );
    }
    final unknown = document.boundWorkspaces.difference(known);
    if (unknown.isNotEmpty) {
      throw RpcException(
        ErrorCode.layoutInvalid,
        'unknown-workspace: a pane is bound to ${unknown.first}',
        {'detail': ErrorCode.unknownWorkspace, 'workspace': unknown.first},
      );
    }
    return document;
  }

  String _encodePanels(List<String> ids) {
    final encoded = jsonEncode(ids);
    if (utf8.encode(encoded).length > _maxPreferenceBytes) {
      throw RpcException(
        ErrorCode.layoutInvalid,
        'hiddenPanels exceeds $_maxPreferenceBytes bytes',
      );
    }
    // Check against the saved rows at commit, not an earlier list of folders.
    final count = _store.select(
      'SELECT COUNT(DISTINCT w.id) AS n FROM json_each(?) AS p '
      'JOIN workspace AS w ON w.id = p.value WHERE w.id <> ?',
      [encoded, scratchSurface],
    ).single['n'];
    if (count != ids.length) {
      throw RpcException(
        ErrorCode.layoutInvalid,
        'hiddenPanels must contain unique saved workspace IDs',
      );
    }
    return encoded;
  }

  /// Stores [document] at [revision] when it is above the stored one; call
  /// inside a transaction.
  ///
  /// Every surface of the snapshot replaces its row and clears its mark. A
  /// row the snapshot omits is deleted unless it is marked unreadable.
  /// Supplying [hiddenPanels] replaces the whole set, even when empty;
  /// omitting it leaves preferences unchanged.
  void write(
    WorkbenchDocument document,
    int revision, {
    required bool dismissNotice,
    List<String>? hiddenPanels,
  }) => _guard(() {
    final stored = _state().revision;
    if (revision <= stored) {
      throw staleRevision(stored, 'revision $revision is not above $stored');
    }
    final panels = hiddenPanels == null ? null : _encodePanels(hiddenPanels);
    final ids = [for (final w in document.surfaces.keys) _rowId(w)];
    _store.execute(
      'DELETE FROM surface WHERE unreadable IS NULL AND id NOT IN '
      '(SELECT value FROM json_each(?))',
      [jsonEncode(ids)],
    );
    for (final e in document.surfaces.entries) {
      _store.execute(
        'INSERT OR REPLACE INTO surface(id, layout, unreadable, updated_at) '
        'VALUES (?, ?, NULL, $_now)',
        [_rowId(e.key), encodeSurface(e.value)],
      );
    }
    if (panels != null) {
      _store.execute('DELETE FROM frame_preference');
      _store.execute(
        'INSERT INTO frame_preference(workspace_id) SELECT value FROM json_each(?)',
        [panels],
      );
    }
    _store.execute(
      'UPDATE workbench_state SET selected = ?, sidebar_collapsed = ?, '
      'revision = ?, updated_at = $_now'
      '${dismissNotice ? ', upgrade_notice = NULL' : ''}',
      [document.selected, document.sidebarCollapsed ? 1 : 0, revision],
    );
  });

  /// Validates and stores [params] in one transaction.
  int save(
    WorkbenchSaveParams params,
    Set<String> known, {
    List<String>? hiddenPanels,
  }) {
    final document = validate(params, known);
    _ledger.inTransaction(
      () => write(
        document,
        params.revision,
        dismissNotice: params.dismissNotice,
        hiddenPanels: hiddenPanels,
      ),
    );
    return params.revision;
  }

  /// Deletes the surface of workspace [id] before the workspace row goes:
  /// refused `workspace-in-use` when a readable surface of it is stored; an
  /// unreadable one is deleted. Clearing a selection or panel preference
  /// advances the revision once. Call inside a transaction.
  int removeWorkspace(String id) => _guard(() {
    final row = _store.select('SELECT unreadable FROM surface WHERE id = ?', [
      id,
    ]);
    if (row.isNotEmpty && row.single['unreadable'] == null) {
      throw RpcException(
        ErrorCode.workspaceInUse,
        'a pane is bound to this workspace',
      );
    }
    _store.execute('DELETE FROM surface WHERE id = ?', [id]);
    final removed = _store.select(
      'DELETE FROM frame_preference WHERE workspace_id = ? RETURNING workspace_id',
      [id],
    );
    final state = _state();
    if (state.selected != id && removed.isEmpty) return state.revision;
    final next = state.revision + 1;
    _store.execute(
      'UPDATE workbench_state SET selected = NULLIF(selected, ?), revision = ?, '
      'updated_at = $_now',
      [id, next],
    );
    return next;
  });
}
