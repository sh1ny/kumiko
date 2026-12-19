import 'dart:math' as math;

/// Fixed geometry of the existing workbench. These bounds are not spacing
/// roles: they size viewports, panes, dialog contents and drag targets.
abstract final class LayoutGeometry {
  static const double sidebarCollapsed = 44;
  static const double sessionsWide = 1440;
  static const double sessionsStrip = 44;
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
  static const double runtimeProfilesWidth = 680;
  static const double terminalBannerLimit = 200;
  static const double agentChildrenHeight = 80;
  static const double agentQuestionHeight = 260;
  static const double agentErrorHeight = 140;
  static const double composerWide = 360;

  /// The share of the window height a notice banner may take before its
  /// text scrolls.
  static const double noticeHeightShare = 0.25;
}

/// The side panel limits (ADR 0023). They are presentation: a stored width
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

/// The one layout rule for both side panels (ADR 0023).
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
