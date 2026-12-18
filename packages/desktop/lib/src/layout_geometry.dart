/// Fixed geometry of the existing workbench. These bounds are not spacing
/// roles: they size viewports, panes, dialog contents and drag targets.
abstract final class LayoutGeometry {
  static const double sidebarCollapsed = 40;
  static const double sidebar = 260;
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
