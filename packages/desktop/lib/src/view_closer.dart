/// Per-kind close policy. The workbench gathers warnings once, then asks each
/// owner to close against its current evidence (which may change in a dialog).
abstract interface class ViewCloser {
  /// Why closing each of [paneIds] would end running work, by pane id; panes
  /// that close silently are absent. Panes of other kinds are not named. One
  /// call covers a whole tab, so a terminal owner asks the host once.
  Future<Map<String, String>> warningsFor(List<String> paneIds);

  /// What [paneId] holds now: its shell or its chat's run. A close takes
  /// this before it checks the activity and acts on the pane only while it
  /// is still equal, so a shell or run started meanwhile is left alone.
  Object? checkedWork(String paneId);

  Future<void> closeConfirmed(String paneId);
}
