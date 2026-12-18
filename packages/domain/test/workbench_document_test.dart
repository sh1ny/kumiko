import 'dart:convert';

import 'package:domain/domain.dart';
import 'package:test/test.dart';

typedef Json = Map<String, Object?>;

PaneNode view(String id, {String? workspace, String kind = 'terminal'}) =>
    PaneNode(id: id, kind: kind, workspace: workspace, item: id);

WorkbenchDocument ok(WorkbenchResult r) =>
    r.document ?? (throw StateError('refused: ${r.refusal}'));

/// A workbench whose surface [workspace] holds [n] one-pane tabs `<p>0..`.
WorkbenchDocument withTabs(
  WorkbenchDocument d,
  String? workspace,
  String p,
  int n,
) {
  var w = d;
  for (var i = 0; i < n; i++) {
    w = ok(
      w.openTab(
        workspace,
        view('$p$i', workspace: workspace),
        tabId: '${p}t$i',
      ),
    );
  }
  return w;
}

Json surfaceJson(List<Json> tabs, {String? activeTab, List<String>? recent}) =>
    {
      'format': 3,
      'tabs': tabs,
      'activeTab': activeTab ?? (tabs.isEmpty ? null : tabs.first['id']),
      'recent': recent ?? const <String>[],
    };

Json paneJson(String id, {String? workspace}) => {
  'type': 'pane',
  'id': id,
  'kind': 'terminal',
  'workspace': workspace,
  'item': id,
  'state': const <String, Object?>{},
};

Json tabJson(String id, Json root, String focused) => {
  'id': id,
  'focusedPane': focused,
  'root': root,
};

void main() {
  group('workbench document', () {
    test('a tab is refused when all surfaces together hold 128 panes', () {
      var d = const WorkbenchDocument.initial();
      d = withTabs(d, 'A', 'a', 60);
      d = withTabs(d, 'B', 'b', 40);
      d = withTabs(d, null, 's', 28);
      expect(d.paneCount, maxPanes);

      final r = d.openTab('A', view('extra', workspace: 'A'), tabId: 'tx');
      expect(r.isOk, isFalse);
      expect(r.refusal, LayoutRefusal.paneLimit);

      final split = d.splitPane(
        'b0',
        SplitDirection.horizontal,
        view('extra', workspace: 'B'),
        splitId: 'sx',
      );
      expect(split.refusal, LayoutRefusal.paneLimit);
    });

    test('room after a close in another surface lets a tab open', () {
      var d = const WorkbenchDocument.initial();
      d = withTabs(d, 'A', 'a', 64);
      d = withTabs(d, 'B', 'b', 64);
      d = ok(d.closePane('b3'));
      final r = d.openTab('A', view('extra', workspace: 'A'), tabId: 'tx');
      expect(ok(r).surface('A').paneCount, 65);
      expect(ok(r).surface('B').paneCount, 63);
    });

    test('an operation finds its surface by pane id', () {
      var d = const WorkbenchDocument.initial();
      d = withTabs(d, 'A', 'a', 2);
      d = withTabs(d, 'B', 'b', 2);
      d = d.select('B');

      d = ok(
        d.splitPane(
          'a1',
          SplitDirection.vertical,
          view('a9', workspace: 'A'),
          splitId: 'as',
        ),
      );
      expect(d.surfaceOf('a9'), (workspace: 'A'));
      expect(d.surface('A').tabOf('a9')!.id, 'at1');
      expect(d.surface('A').activeTab, 'at1');
      expect(d.surface('B').paneCount, 2);
      expect(d.selected, 'B');

      d = ok(d.closePane('a0'));
      expect(d.surface('A').tabs.map((t) => t.id), ['at1']);
      expect(d.surface('B').tabs.map((t) => t.id), ['bt0', 'bt1']);
      expect(d.surfaceOf('missing'), isNull);
    });

    test('a surface whose last tab closes is empty and keeps no state', () {
      var d = withTabs(const WorkbenchDocument.initial(), 'A', 'a', 1);
      d = ok(d.closeTab('at0'));
      expect(d.surface('A').tabs, isEmpty);
      expect(d.surfaces.containsKey('A'), isFalse);
    });

    test('a split or open that crosses surfaces is refused', () {
      var d = const WorkbenchDocument.initial();
      d = withTabs(d, 'A', 'a', 1);
      d = withTabs(d, 'B', 'b', 2);
      d = d.select('A');

      final split = d.splitPane(
        'a0',
        SplitDirection.horizontal,
        view('x', workspace: 'B'),
        splitId: 'sx',
      );
      expect(split.refusal, LayoutRefusal.wrongSurface);

      final open = d.openTab('A', view('x', workspace: null), tabId: 'tx');
      expect(open.refusal, LayoutRefusal.wrongSurface);

      // The selected surface is A: a tab of B cannot move into A's split.
      final move = d.moveTabIntoSplit(
        'bt1',
        SplitDirection.horizontal,
        splitId: 'sx',
      );
      expect(move.refusal, LayoutRefusal.wrongSurface);
    });

    test('selection changes no surface and focus stays per surface', () {
      var d = const WorkbenchDocument.initial();
      d = withTabs(d, 'A', 'a', 3);
      d = withTabs(d, 'B', 'b', 2);
      d = ok(d.activateTab('at1'));
      final a = d.surface('A');
      d = d.select('B');
      d = d.select('A');
      expect(identical(d.surface('A'), a), isTrue);
      expect(d.surface('A').activeTab, 'at1');
      expect(d.selectedSurface.activeTab, 'at1');
    });

    test('removing a workspace with panes is refused; an empty one '
        'selects Scratch', () {
      var d = withTabs(const WorkbenchDocument.initial(), 'A', 'a', 1);
      d = d.select('A');
      expect(d.removeWorkspace('A').refusal, LayoutRefusal.workspaceInUse);
      d = ok(d.closeTab('at0'));
      d = ok(d.removeWorkspace('A'));
      expect(d.selected, isNull);
    });
  });

  group('workbench codec', () {
    test('format 3 round-trips every surface, the selection and the '
        'sidebar', () {
      var d = const WorkbenchDocument.initial();
      d = withTabs(d, 'A', 'a', 2);
      d = withTabs(d, null, 's', 1);
      d = ok(
        d.splitPane(
          'a1',
          SplitDirection.vertical,
          view('a9', workspace: 'A'),
          splitId: 'as',
        ),
      );
      d = ok(d.setRatio('as', 0.3));
      d = d.select('A').setSidebarCollapsed(true);

      final json = workbenchToJson(d);
      final back = workbenchFromJson(jsonDecode(jsonEncode(json)));
      expect(workbenchToJson(back), json);
      expect(back.selected, 'A');
      expect(back.sidebarCollapsed, isTrue);
      expect(back.surface('A').splitNode('as')!.ratio, 0.3);
      expect(back.surface(null).paneCount, 1);
      final layout = (json['surfaces']! as List).first as Json;
      expect((layout['layout']! as Json)['format'], 3);
      expect((layout['layout']! as Json).containsKey('sidebar'), isFalse);
    });

    test('an id repeated across surfaces is refused', () {
      Json snapshot(String bTab, String bPane) => {
        'selected': null,
        'sidebarCollapsed': false,
        'surfaces': [
          {
            'workspace': 'A',
            'layout': surfaceJson([
              tabJson('t1', paneJson('p1', workspace: 'A'), 'p1'),
            ]),
          },
          {
            'workspace': 'B',
            'layout': surfaceJson([
              tabJson(bTab, paneJson(bPane, workspace: 'B'), bPane),
            ]),
          },
        ],
      };
      expect(
        () => workbenchFromJson(snapshot('t2', 'p1')),
        throwsA(
          isA<LayoutInvalid>().having(
            (e) => e.reason,
            'reason',
            contains('duplicate id "p1"'),
          ),
        ),
      );
      expect(
        () => workbenchFromJson(snapshot('t1', 'p2')),
        throwsA(isA<LayoutInvalid>()),
      );
      expect(workbenchFromJson(snapshot('t2', 'p2')).paneCount, 2);
    });

    test('a pane in another workspace\'s surface is refused', () {
      final j = {
        'selected': null,
        'sidebarCollapsed': false,
        'surfaces': [
          {
            'workspace': 'B',
            'layout': surfaceJson([
              tabJson('t1', paneJson('p1', workspace: 'A'), 'p1'),
            ]),
          },
        ],
      };
      expect(
        () => workbenchFromJson(j),
        throwsA(
          isA<LayoutInvalid>().having(
            (e) => e.reason,
            'reason',
            contains('pane "p1" is bound to A, not to B'),
          ),
        ),
      );
    });

    test('a surface listed twice or with no tabs is refused', () {
      Json s(String? w) => {
        'workspace': w,
        'layout': surfaceJson([
          tabJson('t$w', paneJson('p$w', workspace: w), 'p$w'),
        ]),
      };
      expect(
        () => workbenchFromJson({
          'selected': null,
          'sidebarCollapsed': false,
          'surfaces': [s(null), s(null)],
        }),
        throwsA(isA<LayoutInvalid>()),
      );
      expect(
        () => workbenchFromJson({
          'selected': null,
          'sidebarCollapsed': false,
          'surfaces': [
            {'workspace': 'A', 'layout': surfaceJson(const [])},
          ],
        }),
        throwsA(
          isA<LayoutInvalid>().having(
            (e) => e.reason,
            'reason',
            contains('has no tabs'),
          ),
        ),
      );
    });

    test('a snapshot over 384 KiB is refused', () {
      final big = 'x' * 4000;
      var d = const WorkbenchDocument.initial();
      for (var i = 0; i < 100; i++) {
        final w = 'w${i % 4}';
        d = ok(
          d.openTab(
            w,
            PaneNode(
              id: 'p$i',
              kind: 'terminal',
              workspace: w,
              item: big,
              state: const {},
            ),
            tabId: 't$i',
          ),
        );
      }
      final source = jsonEncode(workbenchToJson(d));
      expect(utf8.encode(source).length, greaterThan(maxWorkbenchBytes));
      expect(
        () => decodeWorkbench(source),
        throwsA(
          isA<LayoutInvalid>().having(
            (e) => e.reason,
            'reason',
            contains('$maxWorkbenchBytes'),
          ),
        ),
      );
    });
  });

  group('surface reader', () {
    test('a surface that conflicts with those already read is refused and '
        'leaves them as they were', () {
      final reader = SurfaceReader();
      reader.read(
        null,
        jsonEncode(surfaceJson([tabJson('t1', paneJson('p1'), 'p1')])),
      );
      expect(
        () => reader.read(
          'B',
          jsonEncode(
            surfaceJson([
              tabJson('t2', paneJson('p2', workspace: 'B'), 'p2'),
              tabJson('t3', paneJson('p1', workspace: 'B'), 'p1'),
            ]),
          ),
        ),
        throwsA(isA<LayoutInvalid>()),
      );
      // B's own ids were not taken: a later surface may use p2.
      final c = reader.read(
        'C',
        jsonEncode(
          surfaceJson([tabJson('t2', paneJson('p2', workspace: 'C'), 'p2')]),
        ),
      );
      expect(c.paneCount, 1);
      expect(reader.paneCount, 2);
    });

    test('a surface whose pane state holds a number no encoder accepts is '
        'refused as invalid', () {
      final pane = {
        ...paneJson('p1'),
        'state': {'n': 0.5},
      };
      final text = jsonEncode(surfaceJson([tabJson('t1', pane, 'p1')]))
          .replaceFirst('0.5', '1e999');
      expect(
        () => SurfaceReader().read(null, text),
        throwsA(
          isA<LayoutInvalid>().having(
            (e) => e.reason,
            'reason',
            contains('pane state'),
          ),
        ),
      );
    });

    test('the pane limit counts the surfaces already read', () {
      Json many(String w, String p, int n) => surfaceJson([
        for (var i = 0; i < n; i++)
          tabJson('$p-t$i', paneJson('$p$i', workspace: w), '$p$i'),
      ]);
      final reader = SurfaceReader();
      reader.read('A', jsonEncode(many('A', 'a', 69)));
      expect(
        () => reader.read('B', jsonEncode(many('B', 'b', 60))),
        throwsA(
          isA<LayoutInvalid>().having(
            (e) => e.reason,
            'reason',
            contains('$maxPanes panes'),
          ),
        ),
      );
      expect(reader.read('C', jsonEncode(many('C', 'c', 59))).paneCount, 59);
      expect(reader.paneCount, 128);
    });
  });
}
