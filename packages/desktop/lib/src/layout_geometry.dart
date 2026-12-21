import 'dart:math' as math;

/// Fixed geometry of the existing workbench. These bounds are not spacing
/// roles: they size viewports, panes, dialog contents and drag targets.
abstract final class LayoutGeometry {
  static const double projectHeader = 40;
  static const double projectHeaderWide = 660;
  static const double projectHeaderCompact = 360;

  static double sidebarWidth(double windowWidth) => switch (windowWidth) {
    <= 1366 => 240,
    >= 2200 => 300,
    _ => 272,
  };

  static double sessionsPanelWidth(double windowWidth) => switch (windowWidth) {
    <= 1366 => 292,
    >= 2200 => 400,
    _ => 340,
  };

  static const double tabStrip = 36;
  static const double tabWidth = 220;
  static const double agentTabWidth = 360;
  static const double tabAction = 28;
  static const double paneHeader = 26;
  static const double paneHeaderWide = 200;
  static const double splitDragTarget = 6;
  static const double cleanupWidth = 640;
  static const double cleanupHeight = 480;
  static const double exitDialogWidth = 480;
  static const double worktreePickerHeight = 144;
  static const double shellPickerWidth = 360;
  static const double shellProfilesWidth = 560;
  static const double runtimePickerWidth = 420;
  static const double statusBarWide = 360;
  static const double settingsWide = 720;
  static double settingsSectionWidth(double width) => width < 960 ? 150 : 210;
  static const double settingsShortEditorHeight = 500;
  static const double settingsFooter = 24;
  static const double settingsFormWidth = 780;
  static const double settingsPermissionMinWidth = 260;
  static const double settingsPermissionMaxWidth = 360;
  static const double terminalBannerLimit = 200;
  static const double agentChildrenHeight = 80;
  static const double agentQuestionHeight = 260;
  static const double agentErrorHeight = 140;
  static const double composerWide = 360;

  /// The agent chat's reading column (design D12): the transcript and the
  /// composer are at most this wide, centred in the pane.
  static const double agentColumn = 760;

  /// The widest agent prose runs within the column.
  static const double agentProse = 640;

  /// The least height of a tool line.
  static const double agentToolLine = 36;

  /// The share of the column a user message may take.
  static const double agentUserShare = 0.82;

  /// The widest share of a tool line a verb or an input name may take, so
  /// a long native name never pushes the subject or value off the line.
  static const double agentLabelShare = 0.4;

  /// The width of the session details panel under its button.
  static const double agentDetailsWidth = 320;

  /// The share of the window height a notice banner may take before its
  /// text scrolls.
  static const double noticeHeightShare = 0.25;
}

/// The side panel limits (ADR 0024). They are presentation: a stored width
/// outside them is shown at the nearest limit and kept until its edge moves.
abstract final class PanelLimits {
  static const double sidebarMin = 200;
  static const double sidebarMax = 480;
  static const double sessionsMin = 240;
  static const double sessionsMax = 560;
  static const double centreMin = 600;

  /// The width of a panel's icon rail.
  static const double rail = 44;

  /// How far a floating panel leaves the centre in view, beside both rails.
  static const double floatKeep = 160;

  /// One arrow key press on an edge.
  static const double step = 16;

  /// How far below its minimum a release collapses a panel.
  static const double collapseBelow = 64;

  static double min(PanelSide side) =>
      side == PanelSide.sidebar ? sidebarMin : sessionsMin;
  static double max(PanelSide side) =>
      side == PanelSide.sidebar ? sidebarMax : sessionsMax;
  static double defaultWidth(PanelSide side, double windowWidth) =>
      side == PanelSide.sidebar
      ? LayoutGeometry.sidebarWidth(windowWidth)
      : LayoutGeometry.sessionsPanelWidth(windowWidth);
}

enum PanelSide { sidebar, sessions }

/// Where a side panel shows: beside the centre, as its icon rail, or not at
/// all (hidden Sessions that fits, or Sessions with nothing to list).
enum PanelPresentation { beside, rail, absent }

/// Sessions has nothing to list (Scratch with no preview), is shown, or the
/// user hid it for the folder.
enum SessionsState { unavailable, shown, hidden }

/// Every side panel's presentation and width for one body width.
class PanelLayout {
  const PanelLayout({
    required this.sidebar,
    required this.sidebarWidth,
    required this.sessions,
    required this.sessionsWidth,
    required this.centreWidth,
    required this.sidebarEdgeMax,
    required this.sessionsEdgeMax,
    required this.sidebarFloatMax,
    required this.sessionsFloatMax,
    required this.sidebarFloatWidth,
    required this.sessionsFloatWidth,
    required this.canExpand,
  });

  final PanelPresentation sidebar;
  final double sidebarWidth;
  final PanelPresentation sessions;
  final double sessionsWidth;
  final double centreWidth;

  /// The widest an edge beside the centre can go without taking the centre
  /// below its minimum or narrowing the other panel.
  final double sidebarEdgeMax;
  final double sessionsEdgeMax;

  /// The widest a floating panel can go, never below its minimum.
  final double sidebarFloatMax;
  final double sessionsFloatMax;

  /// The width a panel opened from its rail floats at.
  final double sidebarFloatWidth;
  final double sessionsFloatWidth;

  /// A collapsed sidebar would sit beside the centre if expanded.
  final bool canExpand;

  PanelPresentation presentation(PanelSide side) =>
      side == PanelSide.sidebar ? sidebar : sessions;

  double width(PanelSide side) =>
      side == PanelSide.sidebar ? sidebarWidth : sessionsWidth;

  /// The maximum of [side]'s edge, beside the centre or [floating].
  double edgeMax(PanelSide side, {required bool floating}) =>
      switch ((side, floating)) {
        (PanelSide.sidebar, false) => sidebarEdgeMax,
        (PanelSide.sidebar, true) => sidebarFloatMax,
        (PanelSide.sessions, false) => sessionsEdgeMax,
        (PanelSide.sessions, true) => sessionsFloatMax,
      };

  double floatWidth(PanelSide side) =>
      side == PanelSide.sidebar ? sidebarFloatWidth : sessionsFloatWidth;
}

/// The one layout rule for both side panels (ADR 0024).
///
/// The centre keeps [PanelLimits.centreMin]. As room runs out, Sessions
/// narrows to its minimum, then Projects, then Sessions becomes its rail, then
/// Projects. [sidebarWidth] and [sessionsWidth] are the wanted widths, null
/// for the window-size default. [active] is the side being dragged: the other
/// side gives way first, so the dragged edge stays where it was put and a
/// squeezed other panel grows back as room appears.
PanelLayout resolvePanels({
  required double bodyWidth,
  required double? sidebarWidth,
  required double? sessionsWidth,
  required bool sidebarCollapsed,
  required SessionsState sessions,
  PanelSide? active,
}) {
  double want(PanelSide side, double? width) =>
      (width ?? PanelLimits.defaultWidth(side, bodyWidth)).clamp(
        PanelLimits.min(side),
        PanelLimits.max(side),
      );
  final sbWant = want(PanelSide.sidebar, sidebarWidth);
  final seWant = want(PanelSide.sessions, sessionsWidth);
  final room = bodyWidth - PanelLimits.centreMin;
  final available = sessions != SessionsState.unavailable;

  final sbFloor = sidebarCollapsed ? PanelLimits.rail : PanelLimits.sidebarMin;
  final seFits = available && sbFloor + PanelLimits.sessionsMin <= room;
  final seRail = available && !seFits;
  final sbBeside =
      !sidebarCollapsed &&
      PanelLimits.sidebarMin + (seRail ? PanelLimits.rail : 0) <= room;

  var sbW = sbBeside ? sbWant : PanelLimits.rail;
  var seW = seRail
      ? PanelLimits.rail
      : (seFits && sessions == SessionsState.shown ? seWant : 0.0);
  final seBeside = seFits && sessions == SessionsState.shown;

  var over = sbW + seW - room;
  double shrinkSessions(double over) {
    if (over <= 0 || !seBeside) return over;
    final d = math.min(over, seW - PanelLimits.sessionsMin);
    seW -= d;
    return over - d;
  }

  double shrinkSidebar(double over) {
    if (over <= 0 || !sbBeside) return over;
    final d = math.min(over, sbW - PanelLimits.sidebarMin);
    sbW -= d;
    return over - d;
  }

  if (active == PanelSide.sessions) {
    over = shrinkSessions(shrinkSidebar(over));
  } else {
    over = shrinkSidebar(shrinkSessions(over));
  }

  double floatMax(PanelSide side) {
    final fit = bodyWidth - 2 * PanelLimits.rail - PanelLimits.floatKeep;
    final capped = fit < PanelLimits.max(side) ? fit : PanelLimits.max(side);
    return capped > PanelLimits.min(side) ? capped : PanelLimits.min(side);
  }

  double edgeMax(PanelSide side, double otherShown) {
    final fit = bodyWidth - otherShown - PanelLimits.centreMin;
    return fit < PanelLimits.max(side) ? fit : PanelLimits.max(side);
  }

  final sbFloatMax = floatMax(PanelSide.sidebar);
  final seFloatMax = floatMax(PanelSide.sessions);
  return PanelLayout(
    sidebar: sbBeside ? PanelPresentation.beside : PanelPresentation.rail,
    sidebarWidth: sbW,
    sessions: seBeside
        ? PanelPresentation.beside
        : seRail
        ? PanelPresentation.rail
        : PanelPresentation.absent,
    sessionsWidth: seW,
    centreWidth: bodyWidth - sbW - seW,
    sidebarEdgeMax: edgeMax(PanelSide.sidebar, seW),
    sessionsEdgeMax: edgeMax(PanelSide.sessions, sbW),
    sidebarFloatMax: sbFloatMax,
    sessionsFloatMax: seFloatMax,
    sidebarFloatWidth: sbWant < sbFloatMax ? sbWant : sbFloatMax,
    sessionsFloatWidth: seWant < seFloatMax ? seWant : seFloatMax,
    canExpand:
        sidebarCollapsed &&
        resolvePanels(
              bodyWidth: bodyWidth,
              sidebarWidth: sidebarWidth,
              sessionsWidth: sessionsWidth,
              sidebarCollapsed: false,
              sessions: sessions,
            ).sidebar ==
            PanelPresentation.beside,
  );
}

/// [width] kept within [side]'s edge in [layout]: no narrower than the
/// panel's minimum and no wider than its edge maximum, beside the centre or
/// [floating]. Keyboard steps and floating drags use it.
double edgeWidth(
  PanelLayout layout,
  PanelSide side,
  double width, {
  required bool floating,
}) {
  final min = PanelLimits.min(side);
  return width.clamp(
    min,
    math.max(min, layout.edgeMax(side, floating: floating)),
  );
}

/// A key on a focused edge: a 16 px step wider or narrower, Home, End or
/// Enter.
enum EdgeKey { grow, shrink, min, max, reset }

/// What a key does to its side's saved width: save one, clear it back to
/// the window's default, or nothing.
final class EdgeKeyed {
  const EdgeKeyed.save(double this.width) : changes = true;
  const EdgeKeyed._(this.width, this.changes);

  /// The edge cannot move: nothing is saved, so a squeezed width stays.
  static const none = EdgeKeyed._(null, false);

  /// Enter: the saved width is cleared and the default shows.
  static const reset = EdgeKeyed._(null, true);

  /// The width to save; null with [changes] clears it.
  final double? width;
  final bool changes;

  @override
  bool operator ==(Object other) =>
      other is EdgeKeyed && other.width == width && other.changes == changes;

  @override
  int get hashCode => Object.hash(width, changes);

  @override
  String toString() => !changes
      ? 'EdgeKeyed.none'
      : width == null
      ? 'EdgeKeyed.reset'
      : 'EdgeKeyed.save($width)';
}

/// What [key] on [side]'s edge does, worked out from the saved widths and
/// the window as they are now. Nothing carries over from an earlier key,
/// so keys that arrive before the next frame step from what the last one
/// saved, against the maximum that leaves.
EdgeKeyed edgeKey(
  EdgeKey key, {
  required PanelSide side,
  required bool floating,
  required double bodyWidth,
  required double? sidebarWidth,
  required double? sessionsWidth,
  required bool sidebarCollapsed,
  required SessionsState sessions,
}) {
  if (key == EdgeKey.reset) return EdgeKeyed.reset;
  final layout = resolvePanels(
    bodyWidth: bodyWidth,
    sidebarWidth: sidebarWidth,
    sessionsWidth: sessionsWidth,
    sidebarCollapsed: sidebarCollapsed,
    sessions: sessions,
  );
  final shown = floating ? layout.floatWidth(side) : layout.width(side);
  final asked = switch (key) {
    EdgeKey.grow => shown + PanelLimits.step,
    EdgeKey.shrink => shown - PanelLimits.step,
    EdgeKey.min => PanelLimits.min(side),
    EdgeKey.max => layout.edgeMax(side, floating: floating),
    EdgeKey.reset => shown,
  };
  // A key is a drag from the shown width to the asked one, so it follows
  // the drag's rule: the other panel gives way but never narrows past
  // where it stood (D4). A floating edge has the float's own limits.
  final width = floating
      ? edgeWidth(layout, side, asked, floating: true)
      : EdgeDrag.start(side, shown)
            .moved(asked)
            .layout(
              bodyWidth: bodyWidth,
              sidebarWidth: sidebarWidth,
              sessionsWidth: sessionsWidth,
              sidebarCollapsed: sidebarCollapsed,
              sessions: sessions,
            )
            .width(side);
  return width == shown ? EdgeKeyed.none : EdgeKeyed.save(width);
}

/// What a release does: save a width, collapse the panel, or nothing.
final class EdgeRelease {
  const EdgeRelease.save(double this.width) : collapses = false;
  const EdgeRelease._(this.width, this.collapses);

  /// The edge is where the drag found it: nothing is saved (D6).
  static const none = EdgeRelease._(null, false);

  /// Released more than [PanelLimits.collapseBelow] under the minimum.
  static const collapse = EdgeRelease._(null, true);

  final double? width;
  final bool collapses;

  @override
  bool operator ==(Object other) =>
      other is EdgeRelease &&
      other.width == width &&
      other.collapses == collapses;

  @override
  int get hashCode => Object.hash(width, collapses);

  @override
  String toString() => collapses
      ? 'EdgeRelease.collapse'
      : width == null
      ? 'EdgeRelease.none'
      : 'EdgeRelease.save($width)';
}

/// A drag of one panel's edge beside the centre (D4).
///
/// It holds only what the pointer did: the width shown when the drag
/// started, the width the pointer asks for now, and the narrowest it has
/// asked for since the start. [layout] and [release] work everything else
/// out from the window and the panels as they are when called, so a resize
/// mid-drag, or a release that arrives before the next frame, gets the
/// same answer a fresh frame would.
final class EdgeDrag {
  const EdgeDrag._(this.side, this.startWidth, this.asked, this.narrowest);

  EdgeDrag.start(PanelSide side, double width)
    : this._(side, width, width, width);

  final PanelSide side;

  /// The width shown when the drag started.
  final double startWidth;

  /// The width the pointer asks for now, before any limit.
  final double asked;

  /// The narrowest the pointer has asked for since the drag started.
  final double narrowest;

  EdgeDrag moved(double asked) =>
      EdgeDrag._(side, startWidth, asked, math.min(narrowest, asked));

  bool get pastCollapse =>
      asked < PanelLimits.min(side) - PanelLimits.collapseBelow;

  /// The panels while the edge is held where the pointer is.
  ///
  /// The other panel gives way first, so a squeezed one grows back as the
  /// dragged panel narrows. It never narrows again in the same drag: the
  /// dragged edge stops where the centre would drop below its minimum
  /// beside the width the other panel would show at rest in this window
  /// with the dragged panel at [narrowest].
  PanelLayout layout({
    required double bodyWidth,
    required double? sidebarWidth,
    required double? sessionsWidth,
    required bool sidebarCollapsed,
    required SessionsState sessions,
  }) {
    PanelLayout at(double width) => resolvePanels(
      bodyWidth: bodyWidth,
      sidebarWidth: side == PanelSide.sidebar ? width : sidebarWidth,
      sessionsWidth: side == PanelSide.sessions ? width : sessionsWidth,
      sidebarCollapsed: sidebarCollapsed,
      sessions: sessions,
      active: side,
    );
    final other = side == PanelSide.sidebar
        ? PanelSide.sessions
        : PanelSide.sidebar;
    final low = resolvePanels(
      bodyWidth: bodyWidth,
      sidebarWidth: side == PanelSide.sidebar ? narrowest : sidebarWidth,
      sessionsWidth: side == PanelSide.sessions ? narrowest : sessionsWidth,
      sidebarCollapsed: sidebarCollapsed,
      sessions: sessions,
    );
    var width = asked;
    if (low.presentation(other) == PanelPresentation.beside) {
      final cap = bodyWidth - PanelLimits.centreMin - low.width(other);
      width = math.max(PanelLimits.min(side), math.min(width, cap));
    }
    return at(width);
  }

  /// What letting go here does.
  EdgeRelease release({
    required double bodyWidth,
    required double? sidebarWidth,
    required double? sessionsWidth,
    required bool sidebarCollapsed,
    required SessionsState sessions,
    bool floating = false,
  }) {
    if (pastCollapse) return EdgeRelease.collapse;
    final resting = resolvePanels(
      bodyWidth: bodyWidth,
      sidebarWidth: sidebarWidth,
      sessionsWidth: sessionsWidth,
      sidebarCollapsed: sidebarCollapsed,
      sessions: sessions,
    );
    final width = floating
        ? edgeWidth(resting, side, asked, floating: true)
        : layout(
            bodyWidth: bodyWidth,
            sidebarWidth: sidebarWidth,
            sessionsWidth: sessionsWidth,
            sidebarCollapsed: sidebarCollapsed,
            sessions: sessions,
          ).width(side);
    // Nothing is saved only when the edge would rest where it is released
    // anyway; a resize during the drag can have moved that rest (D6).
    final rest = floating ? resting.floatWidth(side) : resting.width(side);
    return width == rest ? EdgeRelease.none : EdgeRelease.save(width);
  }
}
