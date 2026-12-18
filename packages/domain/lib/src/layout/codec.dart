/// JSON codec and validation for the working-set document, format 2
/// (design D11), and for one surface's layout, format 3 (ADR 0021).
library;

import 'dart:convert';

import 'bounds.dart';
import 'model.dart';

/// A stored layout failed decoding or validation; [reason] is human-readable.
final class LayoutInvalid implements Exception {
  const LayoutInvalid(this.reason);
  final String reason;

  @override
  String toString() => 'LayoutInvalid: $reason';
}

int _bytes(String s) => utf8.encode(s).length;

Map<String, Object?> layoutToJson(LayoutDocument d) => {
  'format': layoutFormat,
  'tabs': [for (final t in d.tabs) _tabToJson(t)],
  'activeTab': d.activeTab,
  'recent': d.recent,
  'sidebar': {'collapsed': d.sidebarCollapsed, 'selected': d.selectedWorkspace},
};

Map<String, Object?> _tabToJson(LayoutTabNode t) => {
  'id': t.id,
  'focusedPane': t.focusedPane,
  'root': _nodeToJson(t.root),
};

Map<String, Object?> _nodeToJson(LayoutNode n) => switch (n) {
  PaneNode() => {
    'type': 'pane',
    'id': n.id,
    'kind': n.kind,
    'workspace': n.workspace,
    'item': n.item,
    'state': n.state,
  },
  SplitNode() => {
    'type': 'split',
    'id': n.id,
    'direction': n.direction.name,
    'ratio': n.ratio,
    'first': _nodeToJson(n.first),
    'second': _nodeToJson(n.second),
  },
};

String encodeLayout(LayoutDocument d) => jsonEncode(layoutToJson(d));

/// One surface's layout in format 3: the tabs, active tab and focus history.
/// The window state lives beside the surfaces, not in them.
Map<String, Object?> surfaceToJson(LayoutDocument d) => {
  'format': surfaceLayoutFormat,
  'tabs': [for (final t in d.tabs) _tabToJson(t)],
  'activeTab': d.activeTab,
  'recent': d.recent,
};

String encodeSurface(LayoutDocument d) => jsonEncode(surfaceToJson(d));

/// Validates and decodes one surface's format 3 layout on its own. Every
/// pane must be bound to [workspace], or to none for Scratch (null).
LayoutDocument surfaceFromJson(Object? json, {required String? workspace}) =>
    _Decoder.surface(workspace, const {}, 0).surfaceDocument(json);

/// The name a reason uses for the surface of [workspace].
String surfaceName(String? workspace) => workspace ?? 'Scratch';

/// Reads surfaces one after another and checks each against those already
/// read: an id may appear once over all of them, and the pane limit and the
/// size limit count them together (design D3, D4). A surface that fails
/// leaves nothing behind, so the next one is checked against the accepted
/// ones only.
final class SurfaceReader {
  final _ids = <String>{};
  var _panes = 0;
  var _size = 0;

  /// Panes in the surfaces accepted so far.
  int get paneCount => _panes;

  /// Encoded bytes of the surfaces accepted so far.
  int get bytes => _size;

  /// Decodes the stored layout [source] of [workspace]'s surface (null for
  /// Scratch). Throws [LayoutInvalid] with the reason.
  LayoutDocument read(String? workspace, String source) {
    final size = _bytes(source);
    _checkSize(size);
    Object? json;
    try {
      json = jsonDecode(source);
    } on FormatException catch (e) {
      throw LayoutInvalid('layout is not valid JSON: ${e.message}');
    }
    return _accept(workspace, json, size);
  }

  /// Decodes an already-parsed layout of [workspace]'s surface; its size is
  /// measured re-encoded.
  LayoutDocument readJson(String? workspace, Object? json) {
    final int size;
    try {
      size = _bytes(jsonEncode(json));
    } on JsonUnsupportedObjectError {
      throw const LayoutInvalid('layout is not JSON');
    }
    _checkSize(size);
    return _accept(workspace, json, size);
  }

  void _checkSize(int size) {
    if (_size + size > maxWorkbenchBytes) {
      throw const LayoutInvalid(
        'the workbench exceeds $maxWorkbenchBytes bytes',
      );
    }
  }

  LayoutDocument _accept(String? workspace, Object? json, int size) {
    final decoder = _Decoder.surface(workspace, _ids, _panes);
    final layout = decoder.surfaceDocument(json);
    if (layout.tabs.isEmpty) {
      throw LayoutInvalid(
        'the surface of ${surfaceName(workspace)} has no tabs',
      );
    }
    _ids.addAll(decoder.ids);
    _panes = decoder.totalPanes;
    _size += size;
    return layout;
  }
}

/// Decodes and validates [source]; the 256 KiB size bound applies to it.
LayoutDocument decodeLayout(String source) {
  if (_bytes(source) > maxDocumentBytes) {
    throw const LayoutInvalid('layout exceeds $maxDocumentBytes bytes');
  }
  Object? json;
  try {
    json = jsonDecode(source);
  } on FormatException catch (e) {
    throw LayoutInvalid('layout is not valid JSON: ${e.message}');
  }
  return layoutFromJson(json);
}

/// Validates and decodes an already-parsed document.
LayoutDocument layoutFromJson(Object? json) => _Decoder().document(json);

final class _Decoder {
  _Decoder() : surfaceMode = false, surfaceWorkspace = null, ids = <String>{};

  /// Decodes one surface of [workspace]; [taken] ids and [panes] belong to
  /// surfaces already read and are not changed.
  _Decoder.surface(String? workspace, Set<String> taken, int panes)
    : surfaceMode = true,
      surfaceWorkspace = workspace,
      ids = {...taken},
      totalPanes = panes;

  final bool surfaceMode;
  final String? surfaceWorkspace;

  /// Ids of tabs, splits and panes share one namespace.
  final Set<String> ids;
  final paneIds = <String>{};
  var currentTab = '';
  var panesInTab = 0;
  var totalPanes = 0;

  Never fail(String reason) => throw LayoutInvalid(reason);

  Map<String, Object?> obj(Object? v, String what) {
    if (v is Map<String, Object?>) return v;
    if (v is Map) return v.cast<String, Object?>();
    fail('$what must be an object');
  }

  String id(Object? v, String what) {
    if (v is! String) fail('$what must be a string');
    if (v.isEmpty) fail('$what must not be empty');
    if (_bytes(v) > maxIdBytes) fail('$what exceeds $maxIdBytes bytes');
    return v;
  }

  String? optId(Object? v, String what) => v == null ? null : id(v, what);

  void unique(String v, String what) {
    if (!ids.add(v)) fail('duplicate id "$v" ($what)');
  }

  LayoutDocument document(Object? json) {
    final m = obj(json, 'layout');
    final format = m['format'];
    if (format != layoutFormat) fail('unsupported layout format $format');
    final body = this.body(m);
    final sidebar = obj(m['sidebar'], 'sidebar');
    final collapsed = sidebar['collapsed'];
    if (collapsed is! bool) fail('sidebar.collapsed must be a boolean');
    final selected = optId(sidebar['selected'], 'sidebar.selected');
    return LayoutDocument(
      tabs: body.tabs,
      activeTab: body.active,
      recent: body.recent,
      sidebarCollapsed: collapsed,
      selectedWorkspace: selected,
    );
  }

  LayoutDocument surfaceDocument(Object? json) {
    final m = obj(json, 'layout');
    final format = m['format'];
    if (format != surfaceLayoutFormat) {
      fail('unsupported layout format $format');
    }
    if (m.containsKey('sidebar')) fail('a surface layout has no sidebar');
    final body = this.body(m);
    return LayoutDocument(
      tabs: body.tabs,
      activeTab: body.active,
      recent: body.recent,
      sidebarCollapsed: false,
      selectedWorkspace: null,
    );
  }

  ({List<LayoutTabNode> tabs, String? active, List<String> recent}) body(
    Map<String, Object?> m,
  ) {
    final tabsRaw = m['tabs'];
    if (tabsRaw is! List) fail('tabs must be a list');
    if (tabsRaw.length > maxTabs) fail('layout has more than $maxTabs tabs');
    final tabs = [for (final t in tabsRaw) tab(t)];
    final active = optId(m['activeTab'], 'activeTab');
    if (tabs.isEmpty) {
      if (active != null) {
        fail('activeTab must be null when there are no tabs');
      }
    } else {
      if (active == null) {
        fail('activeTab must name a tab when there are tabs');
      }
      if (!tabs.any((t) => t.id == active)) {
        fail('activeTab "$active" is not a tab');
      }
    }
    final recentRaw = m['recent'];
    if (recentRaw is! List) fail('recent must be a list');
    final recent = <String>[];
    final seen = <String>{};
    for (final r in recentRaw) {
      if (r is! String || !paneIds.contains(r)) {
        fail('recent names an unknown pane: $r');
      }
      if (!seen.add(r)) fail('recent contains duplicate pane "$r"');
      recent.add(r);
    }
    return (
      tabs: List<LayoutTabNode>.unmodifiable(tabs),
      active: active,
      recent: List<String>.unmodifiable(recent),
    );
  }

  LayoutTabNode tab(Object? v) {
    final m = obj(v, 'tab');
    final tid = id(m['id'], 'tab id');
    unique(tid, 'tab');
    currentTab = tid;
    panesInTab = 0;
    final root = node(m['root']);
    final focused = id(m['focusedPane'], 'focusedPane');
    if (!root.panes.any((p) => p.id == focused)) {
      fail('focusedPane "$focused" is not a pane of tab "$tid"');
    }
    return LayoutTabNode(id: tid, root: root, focusedPane: focused);
  }

  LayoutNode node(Object? v) {
    final m = obj(v, 'node');
    switch (m['type']) {
      case 'pane':
        return pane(m);
      case 'split':
        return split(m);
      default:
        fail('unknown node type "${m['type']}"');
    }
  }

  SplitNode split(Map<String, Object?> m) {
    final sid = id(m['id'], 'split id');
    unique(sid, 'split');
    final dir = m['direction'];
    final direction = SplitDirection.values.where((d) => d.name == dir);
    if (direction.isEmpty) fail('unknown split direction "$dir"');
    final r = m['ratio'];
    if (r is! num) fail('split ratio must be a number');
    final ratio = r.toDouble();
    if (!(ratio >= minSplitRatio && ratio <= maxSplitRatio)) {
      fail('split ratio $ratio is outside $minSplitRatio..$maxSplitRatio');
    }
    if (m['first'] == null || m['second'] == null) {
      fail('split "$sid" needs two children');
    }
    final first = node(m['first']);
    final second = node(m['second']);
    return SplitNode(
      id: sid,
      direction: direction.first,
      ratio: ratio,
      first: first,
      second: second,
    );
  }

  PaneNode pane(Map<String, Object?> m) {
    final pid = id(m['id'], 'pane id');
    unique(pid, 'pane');
    paneIds.add(pid);
    if (++totalPanes > maxPanes) {
      fail(
        surfaceMode
            ? 'the workbench has more than $maxPanes panes'
            : 'layout has more than $maxPanes panes',
      );
    }
    if (++panesInTab > maxPanesPerTab) {
      fail('tab "$currentTab" has more than $maxPanesPerTab panes');
    }
    final kind = id(m['kind'], 'pane kind');
    final workspace = optId(m['workspace'], 'pane workspace');
    if (surfaceMode && workspace != surfaceWorkspace) {
      fail(
        'pane "$pid" is bound to ${workspace ?? 'no workspace'}, '
        'not to ${surfaceName(surfaceWorkspace)}',
      );
    }
    final item = m['item'];
    if (item != null) {
      if (item is! String) fail('pane item must be a string or null');
      if (_bytes(item) > maxItemBytes) {
        fail('pane item exceeds $maxItemBytes bytes');
      }
    }
    final state = m['state'];
    if (state is! Map) fail('pane state must be a JSON object');
    final String encoded;
    try {
      encoded = jsonEncode(state);
    } on JsonUnsupportedObjectError {
      fail('pane state holds a value JSON cannot encode');
    }
    if (_bytes(encoded) > maxTabStateBytes) {
      fail('pane state exceeds $maxTabStateBytes bytes');
    }
    return PaneNode(
      id: pid,
      kind: kind,
      workspace: workspace,
      item: item as String?,
      state: state.cast<String, Object?>(),
    );
  }
}
