/// The whole workbench: one surface per workspace plus Scratch, the sidebar
/// selection and the sidebar state (ADR 0021, design D7).
library;

import 'dart:convert';

import 'bounds.dart';
import 'codec.dart';
import 'model.dart';
import 'operations.dart';

/// Either the new workbench or a refusal (workbench unchanged).
final class WorkbenchResult {
  const WorkbenchResult.ok(
    WorkbenchDocument this.document, {
    this.tabId,
    this.paneId,
  }) : refusal = null;
  const WorkbenchResult.refused(LayoutRefusal this.refusal)
    : document = null,
      tabId = null,
      paneId = null;

  final WorkbenchDocument? document;
  final LayoutRefusal? refusal;

  /// The tab opened, focused or moved, when the operation involved one.
  final String? tabId;

  /// The pane opened, focused or moved, when the operation involved one.
  final String? paneId;

  bool get isOk => document != null;
}

/// Every surface of the workbench, keyed by workspace id, with null for
/// Scratch, plus the sidebar selection and state.
///
/// A pane lives in the surface of the workspace it is bound to, and in
/// Scratch when it is bound to none. Every operation on a pane or tab finds
/// its surface by id and changes that surface only; none moves a pane to
/// another surface and none changes the selection.
///
/// Tab, split and pane ids are unique across all surfaces, because terminals
/// and chats are keyed by pane id (C11). The pane limit counts every surface
/// together (design D4).
final class WorkbenchDocument {
  /// [surfaces] holds only surfaces that have a tab.
  WorkbenchDocument({
    required Map<String?, LayoutDocument> surfaces,
    required this.selected,
    required this.sidebarCollapsed,
  }) : surfaces = Map.unmodifiable({
         for (final e in surfaces.entries)
           if (e.value.tabs.isNotEmpty) e.key: e.value,
       });

  /// No tabs anywhere, Scratch selected, sidebar expanded.
  const WorkbenchDocument.initial()
    : surfaces = const {},
      selected = null,
      sidebarCollapsed = false;

  /// The surfaces that have a tab, by workspace id; null is Scratch.
  final Map<String?, LayoutDocument> surfaces;

  /// The selected workspace, or null for Scratch.
  final String? selected;
  final bool sidebarCollapsed;

  static const _empty = LayoutDocument.initial();

  /// The surface of [workspace] (null: Scratch); empty when it has no tab.
  LayoutDocument surface(String? workspace) => surfaces[workspace] ?? _empty;

  /// The selected surface.
  LayoutDocument get selectedSurface => surface(selected);

  /// Every pane of every surface.
  List<PaneNode> get panes => [for (final s in surfaces.values) ...s.panes];
  int get paneCount {
    var n = 0;
    for (final s in surfaces.values) {
      n += s.paneCount;
    }
    return n;
  }

  /// The pane [id] in whichever surface holds it.
  PaneNode? pane(String id) {
    for (final s in surfaces.values) {
      if (s.pane(id) case final p?) return p;
    }
    return null;
  }

  /// The surface that holds pane [paneId], or null when no surface does.
  ({String? workspace})? surfaceOf(String paneId) {
    for (final e in surfaces.entries) {
      if (e.value.tabOf(paneId) != null) return (workspace: e.key);
    }
    return null;
  }

  /// The surface that holds tab [tabId], or null when no surface does.
  ({String? workspace})? surfaceOfTab(String tabId) {
    for (final e in surfaces.entries) {
      if (e.value.tab(tabId) != null) return (workspace: e.key);
    }
    return null;
  }

  /// The surface that holds split [splitId], or null when no surface does.
  ({String? workspace})? surfaceOfSplit(String splitId) {
    for (final e in surfaces.entries) {
      if (e.value.splitNode(splitId) != null) return (workspace: e.key);
    }
    return null;
  }

  /// The tab [tabId] in whichever surface holds it.
  LayoutTabNode? tab(String tabId) {
    for (final s in surfaces.values) {
      if (s.tab(tabId) case final t?) return t;
    }
    return null;
  }

  /// The tab holding pane [paneId] in whichever surface holds it.
  LayoutTabNode? tabOf(String paneId) {
    for (final s in surfaces.values) {
      if (s.tabOf(paneId) case final t?) return t;
    }
    return null;
  }

  /// The workspaces whose surface holds a pane.
  Set<String> get boundWorkspaces => {for (final w in surfaces.keys) ?w};

  WorkbenchDocument copyWith({
    Map<String?, LayoutDocument>? surfaces,
    Object? selected = _keep,
    bool? sidebarCollapsed,
  }) => WorkbenchDocument(
    surfaces: surfaces ?? this.surfaces,
    selected: identical(selected, _keep) ? this.selected : selected as String?,
    sidebarCollapsed: sidebarCollapsed ?? this.sidebarCollapsed,
  );

  /// The workbench with [workspace]'s surface replaced by [layout].
  WorkbenchDocument withSurface(String? workspace, LayoutDocument layout) =>
      copyWith(surfaces: {...surfaces, workspace: layout});

  WorkbenchResult _apply(String? workspace, LayoutResult r) {
    final d = r.document;
    if (d == null) return WorkbenchResult.refused(r.refusal!);
    return WorkbenchResult.ok(
      withSurface(workspace, d),
      tabId: r.tabId,
      paneId: r.paneId,
    );
  }

  bool get _full => paneCount >= maxPanes;

  /// Appends a one-pane tab holding [view] to [workspace]'s surface and
  /// activates it there. [view] must be bound to [workspace].
  WorkbenchResult openTab(
    String? workspace,
    PaneNode view, {
    required String tabId,
  }) {
    if (view.workspace != workspace) {
      return const WorkbenchResult.refused(LayoutRefusal.wrongSurface);
    }
    if (_full) return const WorkbenchResult.refused(LayoutRefusal.paneLimit);
    return _apply(workspace, surface(workspace).openTab(view, tabId: tabId));
  }

  /// Focuses the pane of [workspace]'s surface with the same kind and item
  /// as [view], else opens a tab there as [openTab] does.
  WorkbenchResult openOrFocus(
    String? workspace,
    PaneNode view, {
    required String tabId,
  }) {
    if (view.workspace != workspace) {
      return const WorkbenchResult.refused(LayoutRefusal.wrongSurface);
    }
    final s = surface(workspace);
    if (view.item != null) {
      for (final p in s.panes) {
        if (p.kind == view.kind && p.item == view.item) {
          return _apply(workspace, s.focusPane(p.id));
        }
      }
    }
    return openTab(workspace, view, tabId: tabId);
  }

  /// Splits [paneId] in its own surface. [view] must be bound to the same
  /// workspace as the split pane.
  WorkbenchResult splitPane(
    String paneId,
    SplitDirection direction,
    PaneNode view, {
    required String splitId,
  }) {
    final at = surfaceOf(paneId);
    if (at == null) {
      return const WorkbenchResult.refused(LayoutRefusal.unknownPane);
    }
    if (view.workspace != at.workspace) {
      return const WorkbenchResult.refused(LayoutRefusal.wrongSurface);
    }
    final s = surface(at.workspace);
    if (s.tabOf(paneId)!.paneCount >= maxPanesPerTab) {
      return const WorkbenchResult.refused(LayoutRefusal.tabPaneLimit);
    }
    if (_full) return const WorkbenchResult.refused(LayoutRefusal.paneLimit);
    return _apply(
      at.workspace,
      s.splitPane(paneId, direction, view, splitId: splitId),
    );
  }

  /// Closes a pane in its own surface.
  WorkbenchResult closePane(String paneId) {
    final at = surfaceOf(paneId);
    if (at == null) {
      return const WorkbenchResult.refused(LayoutRefusal.unknownPane);
    }
    return _apply(at.workspace, surface(at.workspace).closePane(paneId));
  }

  /// Closes a tab in its own surface.
  WorkbenchResult closeTab(String tabId) {
    final at = surfaceOfTab(tabId);
    if (at == null) {
      return const WorkbenchResult.refused(LayoutRefusal.unknownTab);
    }
    return _apply(at.workspace, surface(at.workspace).closeTab(tabId));
  }

  /// Moves a pane into a new tab of its own surface.
  WorkbenchResult movePaneToNewTab(String paneId, {required String newTabId}) {
    final at = surfaceOf(paneId);
    if (at == null) {
      return const WorkbenchResult.refused(LayoutRefusal.unknownPane);
    }
    return _apply(
      at.workspace,
      surface(at.workspace).movePaneToNewTab(paneId, newTabId: newTabId),
    );
  }

  /// Moves a tab of the selected surface into a split of that surface's
  /// active tab. A tab of another surface is refused.
  WorkbenchResult moveTabIntoSplit(
    String tabId,
    SplitDirection direction, {
    required String splitId,
  }) {
    final at = surfaceOfTab(tabId);
    if (at == null) {
      return const WorkbenchResult.refused(LayoutRefusal.unknownTab);
    }
    if (at.workspace != selected) {
      return const WorkbenchResult.refused(LayoutRefusal.wrongSurface);
    }
    return _apply(
      at.workspace,
      surface(at.workspace)
          .moveTabIntoSplit(tabId, direction, splitId: splitId),
    );
  }

  /// Activates a tab within its own surface; the selection is unchanged.
  WorkbenchResult activateTab(String tabId) {
    final at = surfaceOfTab(tabId);
    if (at == null) {
      return const WorkbenchResult.refused(LayoutRefusal.unknownTab);
    }
    return _apply(at.workspace, surface(at.workspace).activateTab(tabId));
  }

  /// Focuses a pane within its own surface; the selection is unchanged.
  WorkbenchResult focusPane(String paneId) {
    final at = surfaceOf(paneId);
    if (at == null) {
      return const WorkbenchResult.refused(LayoutRefusal.unknownPane);
    }
    return _apply(at.workspace, surface(at.workspace).focusPane(paneId));
  }

  /// Replaces a pane's kind-owned state in its own surface.
  WorkbenchResult setPaneState(String paneId, Map<String, Object?> state) {
    final at = surfaceOf(paneId);
    if (at == null) {
      return const WorkbenchResult.refused(LayoutRefusal.unknownPane);
    }
    return _apply(
      at.workspace,
      surface(at.workspace).setPaneState(paneId, state),
    );
  }

  /// Sets a split's ratio in its own surface.
  WorkbenchResult setRatio(String splitId, double ratio) {
    final at = surfaceOfSplit(splitId);
    if (at == null) {
      return const WorkbenchResult.refused(LayoutRefusal.unknownSplit);
    }
    return _apply(at.workspace, surface(at.workspace).setRatio(splitId, ratio));
  }

  /// Selects [workspace]'s surface (null: Scratch). No surface changes.
  WorkbenchDocument select(String? workspace) => copyWith(selected: workspace);

  WorkbenchDocument setSidebarCollapsed(bool collapsed) =>
      copyWith(sidebarCollapsed: collapsed);

  /// Drops workspace [id]: refused while its surface holds a pane. A
  /// selection naming it becomes Scratch.
  WorkbenchResult removeWorkspace(String id) {
    if (surfaces.containsKey(id)) {
      return const WorkbenchResult.refused(LayoutRefusal.workspaceInUse);
    }
    return WorkbenchResult.ok(selected == id ? copyWith(selected: null) : this);
  }

  /// Selects Scratch when the selection is not in [known] (load repair).
  WorkbenchDocument repairSelection(Set<String> known) =>
      selected != null && !known.contains(selected)
      ? copyWith(selected: null)
      : this;
}

const Object _keep = Object();

/// The workbench as one snapshot: the selection, the sidebar state and the
/// format 3 layout of every surface that has a tab, Scratch first.
Map<String, Object?> workbenchToJson(WorkbenchDocument d) => {
  'selected': d.selected,
  'sidebarCollapsed': d.sidebarCollapsed,
  'surfaces': [
    if (d.surfaces[null] case final scratch?)
      {'workspace': null, 'layout': surfaceToJson(scratch)},
    for (final e in d.surfaces.entries)
      if (e.key != null) {'workspace': e.key, 'layout': surfaceToJson(e.value)},
  ],
};

String encodeWorkbench(WorkbenchDocument d) => jsonEncode(workbenchToJson(d));

/// Decodes and validates a snapshot; the 384 KiB bound applies to [source].
WorkbenchDocument decodeWorkbench(String source) {
  if (utf8.encode(source).length > maxWorkbenchBytes) {
    throw const LayoutInvalid('the workbench exceeds $maxWorkbenchBytes bytes');
  }
  Object? json;
  try {
    json = jsonDecode(source);
  } on FormatException catch (e) {
    throw LayoutInvalid('workbench is not valid JSON: ${e.message}');
  }
  return workbenchFromJson(json);
}

/// Validates and decodes a snapshot. Every surface must have a tab, appear
/// once and hold only panes bound to its own workspace; ids are unique and
/// the limits count all surfaces together.
WorkbenchDocument workbenchFromJson(Object? json) {
  Map<String, Object?> obj(Object? v, String what) {
    if (v is Map<String, Object?>) return v;
    if (v is Map) return v.cast<String, Object?>();
    throw LayoutInvalid('$what must be an object');
  }

  String? optId(Object? v, String what) {
    if (v == null) return null;
    if (v is! String || v.isEmpty) {
      throw LayoutInvalid('$what must be a non-empty string or null');
    }
    if (utf8.encode(v).length > maxIdBytes) {
      throw LayoutInvalid('$what exceeds $maxIdBytes bytes');
    }
    return v;
  }

  final m = obj(json, 'workbench');
  final selected = optId(m['selected'], 'selected');
  final collapsed = m['sidebarCollapsed'];
  if (collapsed is! bool) {
    throw const LayoutInvalid('sidebarCollapsed must be a boolean');
  }
  final list = m['surfaces'];
  if (list is! List) throw const LayoutInvalid('surfaces must be a list');
  if (list.length > maxSurfaces) {
    throw const LayoutInvalid(
      'the workbench has more than $maxSurfaces surfaces',
    );
  }
  final reader = SurfaceReader();
  final surfaces = <String?, LayoutDocument>{};
  for (final raw in list) {
    final entry = obj(raw, 'surface');
    final workspace = optId(entry['workspace'], 'surface workspace');
    if (surfaces.containsKey(workspace)) {
      throw LayoutInvalid(
        'the surface of ${surfaceName(workspace)} is listed twice',
      );
    }
    surfaces[workspace] = reader.readJson(workspace, entry['layout']);
  }
  return WorkbenchDocument(
    surfaces: surfaces,
    selected: selected,
    sidebarCollapsed: collapsed,
  );
}
