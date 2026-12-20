import 'package:flutter_test/flutter_test.dart';
import 'package:desktop/src/layout_geometry.dart';

PanelLayout resolve(
  double width, {
  double? sidebar,
  double? sessions,
  bool collapsed = false,
  SessionsState state = SessionsState.shown,
  PanelSide? active,
}) => resolvePanels(
  bodyWidth: width,
  sidebarWidth: sidebar,
  sessionsWidth: sessions,
  sidebarCollapsed: collapsed,
  sessions: state,
  active: active,
);

void main() {
  test('R3 drag stopped by the centre minimum', () {
    final wide = resolve(1440, sidebar: 272);
    expect(wide.sessions, PanelPresentation.beside);
    expect(wide.sessionsEdgeMax, 560);
    final narrower = resolve(1300, sidebar: 272);
    expect(narrower.sessionsEdgeMax, 428);
    final dragged = resolve(1300, sidebar: 272, sessions: 428);
    expect(dragged.centreWidth, 600);
  });

  test('R4 an edge maximum keeps the other panel where it is', () {
    final layout = resolve(1300, sidebar: 272, sessions: 340);
    expect(layout.sidebarEdgeMax, 360);
    expect(layout.sessionsEdgeMax, 428);
  });

  test('R5 a squeezed panel grows back as the other narrows', () {
    final before = resolve(1100, sidebar: 400, sessions: 500);
    expect((before.sidebarWidth, before.sessionsWidth), (260, 240));
    expect(before.sidebarEdgeMax, 260);
    final dragged = resolve(
      1100,
      sidebar: 220,
      sessions: 500,
      active: PanelSide.sidebar,
    );
    expect((dragged.sidebarWidth, dragged.sessionsWidth), (220, 280));
    expect(dragged.centreWidth, 600);
  });

  test('G1 the owner small window', () {
    final layout = resolve(1270);
    expect(layout.sidebar, PanelPresentation.beside);
    expect(layout.sessions, PanelPresentation.beside);
    expect(layout.sidebarWidth, 240);
    expect(layout.sessionsWidth, 292);
    expect(layout.centreWidth, 738);
  });

  test('G2 Sessions on its rail', () {
    final layout = resolve(1024);
    expect(layout.sidebar, PanelPresentation.beside);
    expect(layout.sidebarWidth, 240);
    expect(layout.sessions, PanelPresentation.rail);
    expect(layout.sessionsWidth, 44);
    expect(layout.centreWidth, 740);
    // A hidden Sessions panel that does not fit still shows its rail.
    expect(
      resolve(1024, state: SessionsState.hidden).sessions,
      PanelPresentation.rail,
    );
  });

  test('G3 both panels on rails', () {
    final layout = resolve(800);
    expect(layout.sidebar, PanelPresentation.rail);
    expect(layout.sessions, PanelPresentation.rail);
    expect(layout.centreWidth, 712);
  });

  test('G4 saved widths survive a small window', () {
    final small = resolve(1100, sidebar: 400, sessions: 500);
    expect((small.sidebarWidth, small.sessionsWidth), (260, 240));
    final wide = resolve(1920, sidebar: 400, sessions: 500);
    expect((wide.sidebarWidth, wide.sessionsWidth), (400, 500));
  });

  test('G5 Scratch in a small window', () {
    final layout = resolve(820, state: SessionsState.unavailable);
    expect(layout.sessions, PanelPresentation.absent);
    expect(layout.sessionsWidth, 0);
    expect(layout.sidebar, PanelPresentation.beside);
    expect(layout.sidebarWidth, 220);
    expect(layout.centreWidth, 600);
    expect(resolve(820).sidebar, PanelPresentation.rail);
  });

  test('G6 window narrower than both rails and the centre minimum', () {
    final layout = resolve(640);
    expect(layout.sidebar, PanelPresentation.rail);
    expect(layout.sessions, PanelPresentation.rail);
    expect(layout.centreWidth, 552);
  });

  test('a hidden Sessions panel that fits takes no space and no rail', () {
    final layout = resolve(1920, state: SessionsState.hidden);
    expect(layout.sessions, PanelPresentation.absent);
    expect(layout.sessionsWidth, 0);
    expect(layout.sessionsEdgeMax, 560);
  });

  test('W20 the Sessions boundary follows fit', () {
    final at = resolve(1040);
    expect(at.sessions, PanelPresentation.beside);
    expect(
      (at.sidebarWidth, at.sessionsWidth, at.centreWidth),
      (200, 240, 600),
    );
    expect(resolve(1039).sessions, PanelPresentation.rail);
  });

  test('F3 floating width in a very small window', () {
    expect(resolve(400).sessionsFloatWidth, 240);
    expect(resolve(400).sessionsFloatMax, 240);
    final layout = resolve(1024, sidebar: 380, sessions: 560);
    expect(layout.sidebarWidth, 380);
    expect(layout.centreWidth, 600);
    expect(layout.sessionsFloatWidth, 560);
  });

  test('F4 a floating edge has its own maximum', () {
    expect(resolve(1024, sidebar: 240).sessionsFloatMax, 560);
    final small = resolve(800);
    expect(small.sidebarFloatMax, 480);
    expect(small.sessionsFloatMax, 552);
    expect(resolve(400).sidebarFloatMax, 200);
  });

  test('canExpand says whether a collapsed sidebar fits beside', () {
    expect(resolve(1920, collapsed: true).canExpand, isTrue);
    expect(resolve(800, collapsed: true).canExpand, isFalse);
    final collapsed = resolve(1920, collapsed: true);
    expect(collapsed.sidebar, PanelPresentation.rail);
    expect(collapsed.sidebarWidth, 44);
  });

  test('stored widths outside the limits show at the limit', () {
    final layout = resolve(2560, sidebar: 900, sessions: 100);
    expect(layout.sidebarWidth, 480);
    expect(layout.sessionsWidth, 240);
  });

  test('missing widths use the window-size defaults', () {
    expect(resolve(1920).sidebarWidth, 272);
    expect(resolve(1920).sessionsWidth, 340);
    expect(resolve(2560).sidebarWidth, 300);
    expect(resolve(2560).sessionsWidth, 400);
  });
}
