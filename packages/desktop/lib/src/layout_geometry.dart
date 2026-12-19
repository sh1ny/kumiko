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
  static const double statusBarWide = 360;
  static const double settingsWide = 720;
  static const double settingsSectionWidth = 176;
  static const double settingsFormWidth = 780;
  static const double settingsPermissionMinWidth = 260;
  static const double settingsPermissionMaxWidth = 360;
  static const double terminalBannerLimit = 200;
  static const double agentChildrenHeight = 80;
  static const double agentQuestionHeight = 260;
  static const double agentErrorHeight = 140;
  static const double composerWide = 360;

  /// The share of the window height a notice banner may take before its
  /// text scrolls.
  static const double noticeHeightShare = 0.25;
}
