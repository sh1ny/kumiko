import 'dart:convert';

import 'package:host/src/store/layout_v8.dart';
import 'package:test/test.dart';

typedef Json = Map<String, Object?>;

// Format 2 layouts are written out here in full, as the store held them.

Json pane(
  String id, {
  String? ws,
  String kind = 'terminal',
  String? item,
  Json state = const {},
}) => {
  'type': 'pane',
  'id': id,
  'kind': kind,
  'workspace': ws,
  'item': item ?? id,
  'state': state,
};

Json split(
  String id,
  Json first,
  Json second, {
  String direction = 'horizontal',
  double ratio = 0.5,
}) => {
  'type': 'split',
  'id': id,
  'direction': direction,
  'ratio': ratio,
  'first': first,
  'second': second,
};

Json tab(String id, Json root, String focused) => {
  'id': id,
  'focusedPane': focused,
  'root': root,
};

String v2({
  required List<Json> tabs,
  String? active,
  List<String> recent = const [],
  String? selected,
  bool collapsed = false,
}) => jsonEncode({
  'format': 2,
  'tabs': tabs,
  'activeTab': active ?? (tabs.isEmpty ? null : tabs.first['id']),
  'recent': recent,
  'sidebar': {'collapsed': collapsed, 'selected': selected},
});

List<Json> tabsOf(V8Conversion c, String surface) =>
    ((c.surfaces[surface]?['tabs'] as List?) ?? const []).cast<Json>();

Json rootOf(V8Conversion c, String surface, [int i = 0]) =>
    tabsOf(c, surface)[i]['root']! as Json;

/// Every pane id in tree order below [node].
List<String> paneIds(Json node) => node['type'] == 'pane'
    ? [node['id']! as String]
    : [...paneIds(node['first']! as Json), ...paneIds(node['second']! as Json)];

/// Every tab, split and pane id of every surface.
List<String> allIds(V8Conversion c) {
  final ids = <String>[];
  void walk(Json n) {
    ids.add(n['id']! as String);
    if (n['type'] == 'split') {
      walk(n['first']! as Json);
      walk(n['second']! as Json);
    }
  }

  for (final s in c.surfaces.values) {
    for (final t in (s['tabs']! as List).cast<Json>()) {
      ids.add(t['id']! as String);
      walk(t['root']! as Json);
    }
  }
  return ids;
}

const saved = ['A', 'B', 'C'];

void main() {
  test('tabs of A, B and none move to A, B and Scratch with ids, state, '
      'binding, direction and ratio', () {
    final c = convertLayoutToSurfaces(
      v2(
        tabs: [
          tab(
            't1',
            split(
              's1',
              pane('a1', ws: 'A', state: {'profileId': 'bash'}),
              pane('a2', ws: 'A', kind: 'workspace-overview', item: 'A'),
              direction: 'vertical',
              ratio: 0.3,
            ),
            'a2',
          ),
          tab('t2', pane('b1', ws: 'B'), 'b1'),
          tab('t3', pane('n1'), 'n1'),
        ],
        selected: 'A',
      ),
      saved,
    );
    expect(c.surfaces.keys, unorderedEquals(['A', 'B', 'scratch']));
    expect(tabsOf(c, 'A').single['id'], 't1');
    expect(tabsOf(c, 'A').single['focusedPane'], 'a2');
    expect(rootOf(c, 'A'), {
      'type': 'split',
      'id': 's1',
      'direction': 'vertical',
      'ratio': 0.3,
      'first': pane('a1', ws: 'A', state: {'profileId': 'bash'}),
      'second': pane('a2', ws: 'A', kind: 'workspace-overview', item: 'A'),
    });
    expect(rootOf(c, 'B'), pane('b1', ws: 'B'));
    expect(rootOf(c, 'scratch'), pane('n1'));
    for (final s in c.surfaces.values) {
      expect(s['format'], 3);
      expect(s.containsKey('sidebar'), isFalse);
    }
    expect(c.selected, 'A');
  });

  test("the old active tab and the focus history pick each surface's "
      'active tab', () {
    final c = convertLayoutToSurfaces(
      v2(
        tabs: [
          tab('ta1', pane('a1', ws: 'A'), 'a1'),
          tab('ta2', pane('a2', ws: 'A'), 'a2'),
          tab('tb1', pane('b1', ws: 'B'), 'b1'),
          tab('tb2', pane('b2', ws: 'B'), 'b2'),
        ],
        active: 'tb1',
        recent: ['b2', 'a2', 'a1'],
      ),
      saved,
    );
    expect(c.surfaces['B']!['activeTab'], 'tb1');
    expect(c.surfaces['A']!['activeTab'], 'ta2');
    expect(c.surfaces['A']!['recent'], ['a2', 'a1']);
    expect(c.surfaces['B']!['recent'], ['b2']);
  });

  test("a pane of a workspace whose folder is missing moves to that "
      "workspace's surface; the step opens no folder", () {
    // The converter is given workspace ids only: it has no path to open.
    final c = convertLayoutToSurfaces(
      v2(
        tabs: [tab('t1', pane('a1', ws: 'A'), 'a1')],
        selected: 'A',
      ),
      saved,
    );
    expect(rootOf(c, 'A'), pane('a1', ws: 'A'));
    expect(c.notice, isNull);
  });

  test('an unknown-kind pane moves with its kind, item and state', () {
    final p = pane(
      'm1',
      ws: 'B',
      kind: 'mystery-kind',
      item: 'opaque item',
      state: {
        'nested': {
          'list': [1, 2, 3],
        },
      },
    );
    final c = convertLayoutToSurfaces(
      v2(tabs: [tab('t1', p, 'm1')], selected: 'B'),
      saved,
    );
    expect(rootOf(c, 'B'), p);
  });

  test('a mixed tab with a nested split becomes one tab per workspace, '
      'each pane once', () {
    final c = convertLayoutToSurfaces(
      v2(
        tabs: [
          tab(
            't1',
            split(
              's1',
              pane('p1', ws: 'A'),
              split(
                's2',
                pane('p2', ws: 'B'),
                pane('p3', ws: 'A'),
                direction: 'vertical',
              ),
              ratio: 0.4,
            ),
            'p1',
          ),
        ],
        selected: 'A',
      ),
      saved,
    );
    expect(rootOf(c, 'A'), {
      'type': 'split',
      'id': 's1',
      'direction': 'horizontal',
      'ratio': 0.4,
      'first': pane('p1', ws: 'A'),
      'second': pane('p3', ws: 'A'),
    });
    expect(rootOf(c, 'B'), pane('p2', ws: 'B'));
    expect(tabsOf(c, 'A').single['id'], 't1');
    expect(tabsOf(c, 'B').single['id'], isNot('t1'));
    final ids = allIds(c);
    expect(ids.toSet().length, ids.length);
    expect(ids.where((i) => ['p1', 'p2', 'p3'].contains(i)).length, 3);
  });

  test('a terminal bound to none goes to Scratch and a chat of a missing '
      'folder to its surface with its session id', () {
    final chat = pane(
      'c1',
      ws: 'A',
      kind: 'agent-chat',
      item: 'kumiko-session-7',
      state: {'sessionId': 'kumiko-session-7'},
    );
    final c = convertLayoutToSurfaces(
      v2(
        tabs: [tab('t1', split('s1', pane('n1'), chat), 'n1')],
        selected: null,
      ),
      saved,
    );
    expect(rootOf(c, 'scratch'), pane('n1'));
    expect(rootOf(c, 'A'), chat);
  });

  test('a split surviving in three surfaces keeps its arrangement, and '
      'every tab, split and pane id is unique', () {
    Json half(String sid, String x, String y, String z) => split(
      sid,
      split('$sid-1', pane('${x}1', ws: x), pane('${y}1', ws: y)),
      pane('${z}1', ws: z),
      direction: 'vertical',
      ratio: 0.7,
    );
    final c = convertLayoutToSurfaces(
      v2(
        tabs: [
          tab(
            't1',
            split(
              'root',
              half('h1', 'A', 'B', 'C'),
              split(
                'h2',
                pane('A2', ws: 'A'),
                split('h2-1', pane('B2', ws: 'B'), pane('C2', ws: 'C')),
              ),
              ratio: 0.6,
            ),
            'A1',
          ),
        ],
        selected: 'A',
      ),
      saved,
    );
    for (final w in ['A', 'B', 'C']) {
      final root = rootOf(c, w);
      expect(root['type'], 'split', reason: w);
      expect(root['ratio'], 0.6, reason: w);
      expect(paneIds(root), ['${w}1', '${w}2'], reason: w);
    }
    expect(rootOf(c, 'A')['id'], 'root');
    final ids = allIds(c);
    expect(ids.toSet().length, ids.length, reason: '$ids');
    expect(ids.length, 3 * 2 + 3 + 3);
  });

  test("the focused pane's new tab focuses it; the others focus their most "
      'recent pane, else their first', () {
    final c = convertLayoutToSurfaces(
      v2(
        tabs: [
          tab(
            't1',
            split(
              's1',
              split('s2', pane('a1', ws: 'A'), pane('b1', ws: 'B')),
              split(
                's3',
                pane('a2', ws: 'A'),
                split('s4', pane('b2', ws: 'B'), pane('c1', ws: 'C')),
              ),
            ),
            'b1',
          ),
        ],
        recent: ['b1', 'a2'],
        selected: 'B',
      ),
      saved,
    );
    expect(tabsOf(c, 'B').single['focusedPane'], 'b1');
    expect(tabsOf(c, 'A').single['focusedPane'], 'a2');
    expect(tabsOf(c, 'C').single['focusedPane'], 'c1');
  });

  group('notice', () {
    test('the notice counts two split tabs', () {
      final c = convertLayoutToSurfaces(
        v2(
          tabs: [
            tab(
              't1',
              split('s1', pane('a1', ws: 'A'), pane('b1', ws: 'B')),
              'a1',
            ),
            tab('t2', split('s2', pane('a2', ws: 'A'), pane('n1')), 'a2'),
            tab('t3', pane('a3', ws: 'A'), 'a3'),
          ],
          selected: 'A',
        ),
        saved,
      );
      expect(c.notice!.splitTabs, 2);
      expect(c.notice!.leftOut, 0);
      expect(c.notice!.unreadable, isNull);
    });

    test('a move without a split says nothing was closed and gives no '
        'number of splits', () {
      final c = convertLayoutToSurfaces(
        v2(
          tabs: [
            tab('t1', pane('a1', ws: 'A'), 'a1'),
            tab('t2', pane('b1', ws: 'B'), 'b1'),
          ],
          selected: 'A',
        ),
        saved,
      );
      expect(c.notice!.splitTabs, 0);
      expect(c.notice!.leftOut, 0);
      expect(c.notice!.nothingClosed, isTrue);
    });

    test('with a pane left out the notice gives the number and the kept '
        'copy, and does not say nothing was closed', () {
      final c = convertLayoutToSurfaces(
        v2(
          tabs: [
            tab('t1', pane('a1', ws: 'A'), 'a1'),
            tab('t2', pane('b1', ws: 'B'), 'b1'),
            tab('t3', pane('x1', ws: 'gone', kind: 'agent-chat'), 'x1'),
          ],
          selected: 'A',
        ),
        saved,
      );
      expect(c.notice!.leftOut, 1);
      expect(c.notice!.nothingClosed, isFalse);
      expect(c.notice!.toJson()['leftOut'], 1);
    });

    test('no notice when every tab stays in the selected surface or none was '
        'saved', () {
      final same = convertLayoutToSurfaces(
        v2(
          tabs: [
            tab('t1', pane('a1', ws: 'A'), 'a1'),
            tab(
              't2',
              split('s1', pane('a2', ws: 'A'), pane('a3', ws: 'A')),
              'a2',
            ),
          ],
          selected: 'A',
        ),
        saved,
      );
      expect(same.notice, isNull);
      final scratch = convertLayoutToSurfaces(
        v2(tabs: [tab('t1', pane('n1'), 'n1')]),
        saved,
      );
      expect(scratch.notice, isNull);
      final none = convertLayoutToSurfaces(null, saved);
      expect(none.notice, isNull);
      expect(none.surfaces, isEmpty);
      expect(convertLayoutToSurfaces(v2(tabs: const []), saved).notice, isNull);
    });
  });

  group('left out', () {
    test('a pane naming an unsaved workspace is left out and counted; the '
        'ten others move', () {
      final c = convertLayoutToSurfaces(
        v2(
          tabs: [
            for (var i = 0; i < 10; i++)
              tab('t$i', pane('p$i', ws: saved[i % 3]), 'p$i'),
            tab(
              'tx',
              split('sx', pane('x1', ws: 'gone'), pane('p10', ws: 'A')),
              'x1',
            ),
          ],
          recent: ['x1', 'p10'],
          selected: 'A',
        ),
        saved,
      );
      final kept = [
        for (final s in c.surfaces.values)
          for (final t in (s['tabs']! as List).cast<Json>())
            ...paneIds(t['root']! as Json),
      ];
      expect(kept, unorderedEquals([for (var i = 0; i <= 10; i++) 'p$i']));
      expect(c.notice!.leftOut, 1);
      final tx = tabsOf(c, 'A').firstWhere((t) => t['id'] == 'tx');
      expect(tx['root'], pane('p10', ws: 'A'));
      expect(tx['focusedPane'], 'p10');
      expect(c.surfaces['A']!['recent'], ['p10']);
    });

    test('panes all naming unsaved workspaces leave every surface empty with '
        'the count', () {
      final c = convertLayoutToSurfaces(
        v2(
          tabs: [
            tab('t1', pane('x1', ws: 'gone'), 'x1'),
            tab(
              't2',
              split('s', pane('x2', ws: 'old'), pane('x3', ws: 'gone')),
              'x2',
            ),
          ],
          selected: 'gone',
        ),
        saved,
      );
      expect(c.surfaces, isEmpty);
      expect(c.notice!.leftOut, 3);
      expect(c.selected, isNull);
    });
  });

  group('unreadable', () {
    test('a layout that does not decode gives no surfaces and the reason', () {
      for (final bad in [
        'not json',
        '{"format":1,"root":{}}',
        // A number too large for a double decodes as Infinity, which no
        // encoder accepts.
        v2(
          tabs: [
            tab('t1', pane('p1', state: {'n': 0.5}), 'p1'),
          ],
        ).replaceFirst('0.5', '1e999'),
        jsonEncode({
          'format': 2,
          'tabs': [tab('t1', pane('p1'), 'pX')],
          'activeTab': 't1',
          'recent': <String>[],
          'sidebar': {'collapsed': false, 'selected': null},
        }),
      ]) {
        final c = convertLayoutToSurfaces(bad, saved);
        expect(c.surfaces, isEmpty, reason: bad);
        expect(c.notice!.unreadable, isNotEmpty, reason: bad);
        expect(c.selected, isNull);
      }
    });
  });
}
