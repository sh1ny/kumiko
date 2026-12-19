import 'package:desktop/src/layout_geometry.dart';
import 'package:flutter_test/flutter_test.dart';

/// One step of a drag: the pointer moves, the window resizes, or the test
/// reads the layout or the release.
sealed class _Step {
  const _Step();
}

class _Move extends _Step {
  const _Move(this.asked);
  final double asked;
}

class _Resize extends _Step {
  const _Resize(this.width);
  final double width;
}

/// The layout now: Projects, Sessions (0 when not beside) and the centre.
class _Shows extends _Step {
  const _Shows(this.sidebar, this.sessions, [this.centre]);
  final double sidebar;
  final double sessions;
  final double? centre;
}

class _SessionsRail extends _Step {
  const _SessionsRail();
}

class _Release extends _Step {
  const _Release(this.result);
  final EdgeRelease result;
}

class _Case {
  const _Case(
    this.name, {
    required this.window,
    this.sidebar,
    this.sessions,
    required this.side,
    required this.steps,
  });

  final String name;
  final double window;
  final double? sidebar;
  final double? sessions;
  final PanelSide side;
  final List<_Step> steps;
}

const _sb = PanelSide.sidebar;
const _se = PanelSide.sessions;

final _cases = [
  const _Case(
    'R1 forward: Projects from 272 to 360',
    window: 1920,
    side: _sb,
    steps: [
      _Move(360),
      _Shows(360, 340, 1220),
      _Release(EdgeRelease.save(360)),
    ],
  ),
  const _Case(
    'R3 Sessions stops at its maximum',
    window: 1440,
    sidebar: 272,
    side: _se,
    steps: [_Move(700), _Shows(272, 560, 608), _Release(EdgeRelease.save(560))],
  ),
  const _Case(
    'R3 Sessions stops at the centre minimum',
    window: 1300,
    sidebar: 272,
    sessions: 340,
    side: _se,
    steps: [_Move(560), _Shows(272, 428, 600), _Release(EdgeRelease.save(428))],
  ),
  const _Case(
    'R4 the maximum for this window leaves Sessions alone',
    window: 1300,
    sidebar: 272,
    sessions: 340,
    side: _sb,
    steps: [_Move(480), _Shows(360, 340, 600), _Release(EdgeRelease.save(360))],
  ),
  const _Case(
    'R5 a squeezed Sessions grows back',
    window: 1100,
    sidebar: 400,
    sessions: 500,
    side: _sb,
    steps: [
      _Shows(260, 240, 600),
      _Move(220),
      _Shows(220, 280, 600),
      _Release(EdgeRelease.save(220)),
    ],
  ),
  const _Case(
    'R5 reversing never narrows Sessions again',
    window: 1100,
    sidebar: 400,
    sessions: 500,
    side: _sb,
    steps: [
      _Move(220),
      _Shows(220, 280, 600),
      _Move(260),
      _Shows(220, 280, 600),
      _Move(200),
      _Shows(200, 300, 600),
      _Move(220),
      _Shows(200, 300, 600),
      _Release(EdgeRelease.save(200)),
    ],
  ),
  const _Case(
    'reversing a Sessions drag never narrows Projects',
    window: 1100,
    sidebar: 400,
    sessions: 500,
    side: _se,
    steps: [
      _Shows(260, 240, 600),
      _Move(560),
      _Shows(260, 240, 600),
      _Release(EdgeRelease.none),
    ],
  ),
  const _Case(
    'F1 a release before the next frame saves the last pointer width',
    window: 1920,
    side: _sb,
    steps: [
      _Move(320),
      _Shows(320, 340),
      _Move(360),
      _Release(EdgeRelease.save(360)),
    ],
  ),
  const _Case(
    'F2 a resize that turns Sessions into a rail frees Projects',
    window: 1920,
    sidebar: 272,
    sessions: 340,
    side: _sb,
    steps: [
      _Move(300),
      _Shows(300, 340),
      _Resize(1024),
      _SessionsRail(),
      _Move(380),
      _SessionsRail(),
      _Shows(380, 0, 600),
      _Release(EdgeRelease.save(380)),
    ],
  ),
  const _Case(
    'a drag back to its start after a resize saves the width it shows',
    window: 1100,
    sidebar: 400,
    sessions: 500,
    side: _sb,
    steps: [
      // Projects shows 260: the window squeezes its saved 400.
      _Shows(260, 240),
      _Move(300),
      _Resize(1920),
      _Shows(300, 500),
      _Move(260),
      _Shows(260, 500),
      // At 1920 Projects would rest at 400, so 260 is saved.
      _Release(EdgeRelease.save(260)),
    ],
  ),
  const _Case(
    'a resize during a Sessions drag never narrows Projects',
    window: 1920,
    sidebar: 400,
    sessions: 500,
    side: _se,
    steps: [
      _Move(510),
      _Shows(400, 510, 1010),
      _Resize(1100),
      _Shows(260, 240, 600),
      // At 1100 Sessions rests at 240 anyway, so nothing jumps and its
      // saved 500 stays for a wider window.
      _Release(EdgeRelease.none),
    ],
  ),
  const _Case(
    'R6 a drag less than 64 px under the minimum keeps the minimum',
    window: 1920,
    side: _sb,
    steps: [
      _Move(160),
      _Shows(200, 340),
      _Move(136),
      _Release(EdgeRelease.save(200)),
    ],
  ),
  const _Case(
    'C collapse point: more than 64 px under the minimum',
    window: 1920,
    side: _sb,
    steps: [_Move(135), _Shows(200, 340), _Release(EdgeRelease.collapse)],
  ),
  const _Case(
    'back above the collapse point before the release keeps the panel',
    window: 1920,
    side: _sb,
    steps: [_Move(100), _Move(240), _Release(EdgeRelease.save(240))],
  ),
  const _Case(
    'I3 a drag that cannot move the edge saves nothing',
    window: 1100,
    sidebar: 400,
    sessions: 500,
    side: _sb,
    steps: [_Move(300), _Shows(260, 240, 600), _Release(EdgeRelease.none)],
  ),
  const _Case(
    'a drag back to where it started saves nothing',
    window: 1920,
    side: _sb,
    steps: [_Move(360), _Move(272), _Release(EdgeRelease.none)],
  ),
];

void main() {
  group('a drag of an edge beside the centre', () {
    for (final c in _cases) {
      test(c.name, () {
        var window = c.window;
        PanelLayout layout(EdgeDrag drag) => drag.layout(
          bodyWidth: window,
          sidebarWidth: c.sidebar,
          sessionsWidth: c.sessions,
          sidebarCollapsed: false,
          sessions: SessionsState.shown,
        );
        final start = resolvePanels(
          bodyWidth: window,
          sidebarWidth: c.sidebar,
          sessionsWidth: c.sessions,
          sidebarCollapsed: false,
          sessions: SessionsState.shown,
        ).width(c.side);
        var drag = EdgeDrag.start(c.side, start);
        for (final step in c.steps) {
          switch (step) {
            case _Move(:final asked):
              drag = drag.moved(asked);
            case _Resize(:final width):
              window = width;
            case _Shows(:final sidebar, :final sessions, :final centre):
              final now = layout(drag);
              expect(now.sidebarWidth, sidebar, reason: 'Projects');
              expect(
                now.sessions == PanelPresentation.beside
                    ? now.sessionsWidth
                    : 0,
                sessions,
                reason: 'Sessions',
              );
              if (centre != null) {
                expect(now.centreWidth, centre, reason: 'centre');
              }
            case _SessionsRail():
              expect(layout(drag).sessions, PanelPresentation.rail);
            case _Release(:final result):
              expect(
                drag.release(
                  bodyWidth: window,
                  sidebarWidth: c.sidebar,
                  sessionsWidth: c.sessions,
                  sidebarCollapsed: false,
                  sessions: SessionsState.shown,
                ),
                result,
              );
          }
        }
      });
    }
  });

  group('keyboard steps stay within the edge', () {
    final layout = resolvePanels(
      bodyWidth: 1300,
      sidebarWidth: 272,
      sessionsWidth: 340,
      sidebarCollapsed: false,
      sessions: SessionsState.shown,
    );
    for (final (name, asked, want) in [
      ('End stops at the maximum for this window', 480.0, 360.0),
      ('Home goes to the minimum', 200.0, 200.0),
      ('a step right moves 16 px', 288.0, 288.0),
      ('a step below the minimum stays at it', 184.0, 200.0),
    ]) {
      test(name, () {
        expect(
          edgeWidth(layout, PanelSide.sidebar, asked, floating: false),
          want,
        );
      });
    }
  });

  group('keys on an edge work from the saved widths each time', () {
    /// Applies [keys] in turn to the saved widths, as keys that arrive
    /// before any frame would, and returns the widths saved after each.
    List<(double?, double?)> press(
      double window,
      PanelSide side,
      (double?, double?) saved,
      List<EdgeKey> keys, {
      bool floating = false,
    }) {
      var (sidebar, sessions) = saved;
      return [
        for (final key in keys)
          () {
            final keyed = edgeKey(
              key,
              side: side,
              floating: floating,
              bodyWidth: window,
              sidebarWidth: sidebar,
              sessionsWidth: sessions,
              sidebarCollapsed: false,
              sessions: SessionsState.shown,
            );
            if (keyed.changes) {
              if (side == PanelSide.sidebar) {
                sidebar = keyed.width;
              } else {
                sessions = keyed.width;
              }
            }
            return (sidebar, sessions);
          }(),
      ];
    }

    test('Enter then Left in a window that squeezed Projects', () {
      // At 1300 px Projects 200 and Sessions 500 leave Projects no room.
      // Enter brings back its 240 default, so Left steps from there.
      expect(
        press(
          1300,
          PanelSide.sidebar,
          (200, 500),
          [EdgeKey.reset, EdgeKey.shrink],
        ),
        [(null, 500), (224, 500)],
      );
    });

    test('Enter then several steps before a frame', () {
      expect(
        press(
          1300,
          PanelSide.sidebar,
          (200, 500),
          [EdgeKey.reset, EdgeKey.shrink, EdgeKey.shrink, EdgeKey.grow],
        ),
        // Each step down gives Sessions room back, and a step up never
        // squeezes it again, as in a drag: the last step saves nothing.
        [(null, 500), (224, 500), (208, 500), (208, 500)],
      );
      expect(
        press(
          1920,
          PanelSide.sessions,
          (null, 500),
          [EdgeKey.reset, EdgeKey.grow, EdgeKey.grow, EdgeKey.shrink],
        ),
        [(null, null), (null, 356), (null, 372), (null, 356)],
      );
    });

    test('a step that cannot move the edge saves nothing', () {
      expect(
        edgeKey(
          EdgeKey.shrink,
          side: PanelSide.sidebar,
          floating: false,
          bodyWidth: 1920,
          sidebarWidth: 200,
          sessionsWidth: null,
          sidebarCollapsed: false,
          sessions: SessionsState.shown,
        ),
        EdgeKeyed.none,
      );
    });

    test('Home and End go to the limits for this window', () {
      expect(
        press(1300, PanelSide.sidebar, (272, 340), [EdgeKey.max, EdgeKey.min]),
        [(360, 340), (200, 340)],
      );
    });

    test('a floating edge steps from its floating width', () {
      // At 1024 px Sessions floats; it shows its saved 340.
      expect(
        press(
          1024,
          PanelSide.sessions,
          (null, 340),
          [EdgeKey.grow],
          floating: true,
        ),
        [(null, 356)],
      );
    });
  });

  group('a drag of a floating edge', () {
    EdgeRelease release(double window, double asked, {double start = 552}) =>
        EdgeDrag.start(PanelSide.sessions, start)
            .moved(asked)
            .release(
              bodyWidth: window,
              sidebarWidth: null,
              sessionsWidth: 560,
              sidebarCollapsed: false,
              sessions: SessionsState.shown,
              floating: true,
            );

    test('back to its start after a resize saves the width it shows', () {
      // At 800 px Sessions floats at 552, under its saved 560; at 1024 it
      // would float at 560, so 552 is saved.
      expect(release(1024, 552), EdgeRelease.save(552));
    });

    test('back to its start in the same window saves nothing', () {
      expect(release(800, 552), EdgeRelease.none);
    });

    test('a drag to a new width saves it', () {
      expect(release(800, 500), EdgeRelease.save(500));
    });
  });
}
