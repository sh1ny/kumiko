/// The store version 8 conversion: one format 2 layout becomes one format 3
/// layout per surface (ADR 0021, design D5 and *Upgrade rules*).
///
/// Everything here is frozen with the step. It shares no code with the
/// live `domain` codec, whose format moves on.
library;

import 'dart:convert';

/// The upgrade notice stored in `workbench_state.upgrade_notice`.
final class V8Notice {
  const V8Notice({
    required this.splitTabs,
    required this.leftOut,
    required this.unreadable,
  });

  /// Old tabs that became tabs in several surfaces.
  final int splitTabs;

  /// Panes bound to a workspace that is not saved, left out of every surface.
  final int leftOut;

  /// Why the old layout could not be read, or null when it was read.
  final String? unreadable;

  /// The notice may say that nothing was closed.
  bool get nothingClosed => unreadable == null && leftOut == 0;

  Map<String, Object?> toJson() => {
    'splitTabs': splitTabs,
    'leftOut': leftOut,
    'unreadable': unreadable,
  };
}

/// The result of [convertLayoutToSurfaces].
final class V8Conversion {
  const V8Conversion({
    required this.surfaces,
    required this.selected,
    required this.sidebarCollapsed,
    required this.notice,
  });

  /// Format 3 layouts by surface id: a workspace id, or `scratch`. Only
  /// surfaces that received a tab are present.
  final Map<String, Map<String, Object?>> surfaces;

  /// The selected workspace, or null for Scratch.
  final String? selected;
  final bool sidebarCollapsed;

  /// The notice to show once, or null.
  final V8Notice? notice;
}

/// The surface id of Scratch in the `surface` table.
const String scratchSurface = 'scratch';

/// Converts the format 2 layout [source] (the `working_set` row's layout,
/// null when none was saved) into one layout per surface, given the ids of
/// the saved [workspaces].
///
/// C1: this reads format 2 and writes format 3 with its own frozen code. It
/// never calls the live codec, whose format will move on.
///
/// C7: it reads only what the store holds, the layout and the workspace ids,
/// never a folder or Git, so a missing drive cannot change where tabs go.
///
/// The result is checked before it is returned: every pane kept is in
/// exactly one surface, its own workspace's, and every pane of the old
/// layout is kept unless its workspace is not saved. A failed check throws
/// [StateError], so the step rolls back.
V8Conversion convertLayoutToSurfaces(String? source, List<String> workspaces) {
  if (source == null) {
    return const V8Conversion(
      surfaces: {},
      selected: null,
      sidebarCollapsed: false,
      notice: null,
    );
  }
  final _Old old;
  try {
    old = _FrozenV2Reader().read(source);
  } on _Unreadable catch (e) {
    return V8Conversion(
      surfaces: const {},
      selected: null,
      sidebarCollapsed: false,
      notice: V8Notice(splitTabs: 0, leftOut: 0, unreadable: e.reason),
    );
  }
  final converted = _Converter(old, workspaces.toSet()).run();
  _check(old, converted.surfaces, workspaces.toSet());
  return converted;
}

// ---- the frozen format 2 reader ----

final class _Unreadable implements Exception {
  const _Unreadable(this.reason);
  final String reason;
}

sealed class _Node {
  String get id;
}

final class _Pane extends _Node {
  _Pane(this.id, this.workspace, this.json);
  @override
  final String id;
  final String? workspace;

  /// The pane exactly as stored: id, kind, workspace, item and state.
  final Map<String, Object?> json;
}

final class _Split extends _Node {
  _Split(this.id, this.direction, this.ratio, this.first, this.second);
  @override
  final String id;
  final String direction;
  final num ratio;
  final _Node first;
  final _Node second;
}

final class _Tab {
  _Tab(this.id, this.root, this.focused);
  final String id;
  final _Node root;
  final String focused;
}

final class _Old {
  _Old(this.tabs, this.active, this.recent, this.collapsed, this.selected);
  final List<_Tab> tabs;
  final String? active;
  final List<String> recent;
  final bool collapsed;
  final String? selected;

  /// Every tab, split and pane id.
  final ids = <String>{};
}

List<_Pane> _panesOf(_Node n) => switch (n) {
  _Pane() => [n],
  _Split() => [..._panesOf(n.first), ..._panesOf(n.second)],
};

/// The format 2 rules as they stood at store version 7.
final class _FrozenV2Reader {
  static const _maxBytes = 262144;
  static const _maxTabs = 128;
  static const _maxPanesPerTab = 16;
  static const _maxPanes = 128;
  static const _maxIdBytes = 64;
  static const _maxItemBytes = 4096;
  static const _maxStateBytes = 4096;

  final _ids = <String>{};
  final _paneIds = <String>{};
  var _inTab = 0;
  var _total = 0;
  var _tab = '';

  Never _fail(String reason) => throw _Unreadable(reason);

  int _bytes(String s) => utf8.encode(s).length;

  Map<String, Object?> _obj(Object? v, String what) {
    if (v is Map) return v.cast<String, Object?>();
    _fail('$what must be an object');
  }

  String _id(Object? v, String what) {
    if (v is! String || v.isEmpty) _fail('$what must be a non-empty string');
    if (_bytes(v) > _maxIdBytes) _fail('$what exceeds $_maxIdBytes bytes');
    return v;
  }

  String? _optId(Object? v, String what) => v == null ? null : _id(v, what);

  _Old read(String source) {
    if (_bytes(source) > _maxBytes) _fail('layout exceeds $_maxBytes bytes');
    Object? json;
    try {
      json = jsonDecode(source);
    } on FormatException catch (e) {
      _fail('layout is not valid JSON: ${e.message}');
    }
    final m = _obj(json, 'layout');
    if (m['format'] != 2) _fail('unsupported layout format ${m['format']}');
    final tabsRaw = m['tabs'];
    if (tabsRaw is! List) _fail('tabs must be a list');
    if (tabsRaw.length > _maxTabs) _fail('layout has more than $_maxTabs tabs');
    final tabs = [for (final t in tabsRaw) _readTab(t)];
    final active = _optId(m['activeTab'], 'activeTab');
    if (tabs.isEmpty != (active == null)) {
      _fail('activeTab must name a tab exactly when there are tabs');
    }
    if (active != null && !tabs.any((t) => t.id == active)) {
      _fail('activeTab "$active" is not a tab');
    }
    final recentRaw = m['recent'];
    if (recentRaw is! List) _fail('recent must be a list');
    final recent = <String>[];
    for (final r in recentRaw) {
      if (r is! String || !_paneIds.contains(r) || recent.contains(r)) {
        _fail('recent names an unknown or repeated pane: $r');
      }
      recent.add(r);
    }
    final sidebar = _obj(m['sidebar'], 'sidebar');
    final collapsed = sidebar['collapsed'];
    if (collapsed is! bool) _fail('sidebar.collapsed must be a boolean');
    final selected = _optId(sidebar['selected'], 'sidebar.selected');
    return _Old(tabs, active, recent, collapsed, selected)..ids.addAll(_ids);
  }

  void _unique(String id) {
    if (!_ids.add(id)) _fail('duplicate id "$id"');
  }

  _Tab _readTab(Object? v) {
    final m = _obj(v, 'tab');
    final id = _id(m['id'], 'tab id');
    _unique(id);
    _tab = id;
    _inTab = 0;
    final root = _readNode(m['root']);
    final focused = _id(m['focusedPane'], 'focusedPane');
    if (!_panesOf(root).any((p) => p.id == focused)) {
      _fail('focusedPane "$focused" is not a pane of tab "$id"');
    }
    return _Tab(id, root, focused);
  }

  _Node _readNode(Object? v) {
    final m = _obj(v, 'node');
    switch (m['type']) {
      case 'pane':
        final id = _id(m['id'], 'pane id');
        _unique(id);
        _paneIds.add(id);
        if (++_total > _maxPanes) {
          _fail('layout has more than $_maxPanes panes');
        }
        if (++_inTab > _maxPanesPerTab) {
          _fail('tab "$_tab" has more than $_maxPanesPerTab panes');
        }
        _id(m['kind'], 'pane kind');
        final ws = _optId(m['workspace'], 'pane workspace');
        final item = m['item'];
        if (item != null && (item is! String || _bytes(item) > _maxItemBytes)) {
          _fail('pane item must be a string of at most $_maxItemBytes bytes');
        }
        final state = m['state'];
        if (state is! Map) _fail('pane state must be a JSON object');
        final String encoded;
        try {
          encoded = jsonEncode(state);
        } on JsonUnsupportedObjectError {
          _fail('pane state holds a value JSON cannot encode');
        }
        if (_bytes(encoded) > _maxStateBytes) {
          _fail('pane state exceeds $_maxStateBytes bytes');
        }
        return _Pane(id, ws, {
          'type': 'pane',
          'id': id,
          'kind': m['kind'],
          'workspace': ws,
          'item': item,
          'state': state,
        });
      case 'split':
        final id = _id(m['id'], 'split id');
        _unique(id);
        final direction = m['direction'];
        if (direction != 'horizontal' && direction != 'vertical') {
          _fail('unknown split direction "$direction"');
        }
        final ratio = m['ratio'];
        if (ratio is! num || !(ratio >= 0.1 && ratio <= 0.9)) {
          _fail('split ratio must be a number from 0.1 to 0.9');
        }
        if (m['first'] == null || m['second'] == null) {
          _fail('split "$id" needs two children');
        }
        return _Split(
          id,
          direction! as String,
          ratio,
          _readNode(m['first']),
          _readNode(m['second']),
        );
      default:
        _fail('unknown node type "${m['type']}"');
    }
  }
}

// ---- the conversion ----

final class _Converter {
  _Converter(this.old, this.saved) : used = {...old.ids};

  final _Old old;
  final Set<String> saved;

  /// Ids in use in the old layout and given out so far.
  final Set<String> used;
  var _next = 0;
  final _copiedSplits = <String>{};

  String _freshId() {
    String id;
    do {
      id = 'v8-${_next++}';
    } while (used.contains(id));
    used.add(id);
    return id;
  }

  /// The surface a pane goes to; null when its workspace is not saved.
  String? _destination(_Pane p) {
    final ws = p.workspace;
    if (ws == null) return scratchSurface;
    return saved.contains(ws) ? ws : null;
  }

  /// The old tree with only [dest]'s panes, or null when it holds none.
  Map<String, Object?>? _prune(_Node n, String dest) {
    switch (n) {
      case _Pane():
        return _destination(n) == dest ? n.json : null;
      case _Split():
        final first = _prune(n.first, dest);
        final second = _prune(n.second, dest);
        if (first == null) return second;
        if (second == null) return first;
        final id = _copiedSplits.add(n.id) ? n.id : _freshId();
        return {
          'type': 'split',
          'id': id,
          'direction': n.direction,
          'ratio': n.ratio,
          'first': first,
          'second': second,
        };
    }
  }

  V8Conversion run() {
    final tabsBySurface = <String, List<Map<String, Object?>>>{};
    final activeBySurface = <String, String>{};
    var splitTabs = 0;
    var leftOut = 0;
    final recentRank = {
      for (var i = 0; i < old.recent.length; i++) old.recent[i]: i,
    };

    for (final tab in old.tabs) {
      final panes = _panesOf(tab.root);
      final destinations = <String>[];
      for (final p in panes) {
        final d = _destination(p);
        if (d == null) {
          leftOut++;
        } else if (!destinations.contains(d)) {
          destinations.add(d);
        }
      }
      if (destinations.length > 1) splitTabs++;
      for (var i = 0; i < destinations.length; i++) {
        final dest = destinations[i];
        final root = _prune(tab.root, dest)!;
        final mine = [
          for (final p in panes)
            if (_destination(p) == dest) p.id,
        ];
        final String focused;
        if (mine.contains(tab.focused)) {
          focused = tab.focused;
        } else {
          final ranked = mine.where(recentRank.containsKey).toList()
            ..sort((a, b) => recentRank[a]!.compareTo(recentRank[b]!));
          focused = ranked.isEmpty ? mine.first : ranked.first;
        }
        final id = i == 0 ? tab.id : _freshId();
        tabsBySurface.putIfAbsent(dest, () => []).add({
          'id': id,
          'focusedPane': focused,
          'root': root,
        });
        if (tab.id == old.active) activeBySurface[dest] = id;
      }
    }

    final surfaces = <String, Map<String, Object?>>{};
    for (final e in tabsBySurface.entries) {
      final tabs = e.value;
      final inSurface = {
        for (final t in tabs)
          ..._jsonPaneIds(t['root']! as Map<String, Object?>),
      };
      final recent = [
        for (final r in old.recent)
          if (inSurface.contains(r)) r,
      ];
      var active = activeBySurface[e.key];
      if (active == null && recent.isNotEmpty) {
        active =
            tabs.firstWhere(
                  (t) =>
                      _jsonPaneIds(t['root']! as Map<String, Object?>)
                          .contains(recent.first),
                )['id']!
                as String;
      }
      active ??= tabs.first['id']! as String;
      surfaces[e.key] = {
        'format': 3,
        'tabs': tabs,
        'activeTab': active,
        'recent': recent,
      };
    }

    final selected = old.selected != null && saved.contains(old.selected)
        ? old.selected
        : null;
    final shown = selected ?? scratchSurface;
    final moved = surfaces.keys.any((s) => s != shown);
    return V8Conversion(
      surfaces: surfaces,
      selected: selected,
      sidebarCollapsed: old.collapsed,
      notice: moved || leftOut > 0
          ? V8Notice(splitTabs: splitTabs, leftOut: leftOut, unreadable: null)
          : null,
    );
  }
}

List<String> _jsonPaneIds(Map<String, Object?> n) => n['type'] == 'pane'
    ? [n['id']! as String]
    : [
        ..._jsonPaneIds(n['first']! as Map<String, Object?>),
        ..._jsonPaneIds(n['second']! as Map<String, Object?>),
      ];

/// The check before commit: the same pane ids less those left out, each
/// exactly once, each in its own workspace's surface, and every id unique.
void _check(
  _Old old,
  Map<String, Map<String, Object?>> surfaces,
  Set<String> saved,
) {
  final expected = <String>{
    for (final t in old.tabs)
      for (final p in _panesOf(t.root))
        if (p.workspace == null || saved.contains(p.workspace)) p.id,
  };
  final seenPanes = <String>[];
  final seenIds = <String>{};
  void walk(Map<String, Object?> n, String surface) {
    final id = n['id']! as String;
    if (!seenIds.add(id)) throw StateError('v8: id "$id" is used twice');
    if (n['type'] == 'pane') {
      seenPanes.add(id);
      final ws = n['workspace'] as String?;
      if ((ws ?? scratchSurface) != surface) {
        throw StateError('v8: pane "$id" is not in its own surface');
      }
    } else {
      walk(n['first']! as Map<String, Object?>, surface);
      walk(n['second']! as Map<String, Object?>, surface);
    }
  }

  for (final e in surfaces.entries) {
    for (final t in (e.value['tabs']! as List).cast<Map<String, Object?>>()) {
      final id = t['id']! as String;
      if (!seenIds.add(id)) throw StateError('v8: id "$id" is used twice');
      walk(t['root']! as Map<String, Object?>, e.key);
    }
  }
  if (seenPanes.length != expected.length ||
      !seenPanes.toSet().containsAll(expected)) {
    throw StateError('v8: the panes kept differ from the panes expected');
  }
}
