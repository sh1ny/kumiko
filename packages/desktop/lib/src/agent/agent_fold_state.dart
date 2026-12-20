import 'package:flutter/foundation.dart';

import 'agent_transcript.dart';

/// Which tool and thinking items of one chat are open.
///
/// Fold state is view state held per chat: the chat's link holds it, and an
/// OMP child view holds its own, so it survives the list's remount when the
/// pane moves. It is never stored in the layout, the session record or the
/// local store, so a reopened chat starts with every item folded.
///
/// An item is open when [allOpen] differs from whether it was toggled on its
/// own since the last toggle-all.
final class AgentFoldState extends ChangeNotifier {
  bool _allOpen = false;
  final Set<AgentTranscriptEntry> _toggled = Set.identity();
  AgentTranscriptEntry? _last;

  /// The item the last change toggled on its own, or null after a toggle-all
  /// or a reset. A list keeps this item's header in place.
  AgentTranscriptEntry? get lastToggled => _last;

  /// The chat's last toggle-all state. Items that arrive later take it.
  bool get allOpen => _allOpen;

  bool isOpen(AgentTranscriptEntry entry) =>
      _allOpen != _toggled.contains(entry);

  /// Opens a folded item or folds an open one; other items keep their state.
  void toggle(AgentTranscriptEntry entry) {
    if (!_toggled.remove(entry)) _toggled.add(entry);
    _last = entry;
    notifyListeners();
  }

  /// Opens every retained foldable item when any is folded, offscreen ones
  /// included, and folds every one otherwise.
  void toggleAll(Iterable<AgentTranscriptEntry> retained) {
    final anyFolded = retained.any((e) => e.foldable && !isOpen(e));
    _allOpen = anyFolded;
    _toggled.clear();
    _last = null;
    notifyListeners();
  }

  /// Drops an evicted item's state; no other item opens or folds.
  void forget(AgentTranscriptEntry entry) {
    _toggled.remove(entry);
    if (identical(_last, entry)) _last = null;
  }

  /// A cleared transcript or a history load starts folded.
  void reset() {
    _allOpen = false;
    _toggled.clear();
    _last = null;
    notifyListeners();
  }

  /// Items toggled on their own since the last toggle-all.
  @visibleForTesting
  int get toggled => _toggled.length;

  /// Wires this state to [transcript]'s eviction and reset.
  void watch(AgentTranscript transcript) {
    transcript
      ..onDrop = forget
      ..onReset = reset;
  }
}
