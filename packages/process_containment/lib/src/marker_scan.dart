import 'dart:async';

import 'process_table.dart';
import 'unit_exec.dart';

/// A process carrying a unit marker.
class MarkedProcess {
  const MarkedProcess(this.pid, this.startTime, this.marker);
  final int pid;
  final int startTime;
  final String marker;

  @override
  String toString() => 'MarkedProcess($pid, $marker)';
}

/// Result of [runMarkerScan] for every unit being ended or reconciled.
class MarkerScanResult {
  const MarkerScanResult({
    this.listed = true,
    this.timedOut = false,
    this.unreadablePid,
    this.killed = const [],
    this.remaining = const [],
  });

  /// False when the process table could not be listed.
  final bool listed;

  /// A pass ran past its timeout.
  final bool timedOut;

  /// A process in the population that could not be read and whose full
  /// exit was not confirmed in time: for the first pass, before the scan
  /// listed the processes again; for the second, at its read or in the
  /// settle after that pass. The first such pid of the first pass is named
  /// before any of the second, each in listing order (issue #42, design
  /// D2).
  final int? unreadablePid;

  /// Marked processes the scan sent `SIGKILL`.
  final List<MarkedProcess> killed;

  /// Marked processes still present on the final pass.
  final List<MarkedProcess> remaining;

  /// Why the units cannot be called cleaned, or null when they can.
  String? get failure {
    if (!listed) return 'scan-unlistable';
    if (timedOut) return 'scan-timeout';
    if (unreadablePid != null) return 'scan-unreadable:$unreadablePid';
    if (remaining.isNotEmpty) return 'marked-survivor:${remaining.first.pid}';
    return null;
  }

  bool get clean => failure == null;

  @override
  String toString() =>
      'MarkerScanResult(failure: $failure, killed: $killed, '
      'remaining: $remaining)';
}

class _Pass {
  bool listed = true;
  bool timedOut = false;

  /// Pids that could not be read and whose full exit is not confirmed, in
  /// listing order, with their start times where known.
  final pending = <int, int?>{};

  /// A pid could not be read, whatever the exit check found: the second
  /// listing must come after that evidence.
  bool notRead = false;

  final matches = <MarkedProcess>[];
}

/// Scans the current user's processes that started at or after
/// [oldestCreatedAt] minus 1 s for [markers], kills the matches with
/// `SIGKILL`, and scans again (design D9). At most two passes of
/// [passTimeout] each; [passExpiredForTesting] replaces the pass clock's
/// check before each pid. [settleClockForTesting] replaces the monotonic
/// time the settles read: each settle measures from its own start and
/// starts no sweep once 1 s has passed.
///
/// A process the first pass cannot read (a refused or null snapshot, a
/// zombie, or a failed environment read) is *pending* unless
/// [ProcessTable.confirmedExits] confirms its full exit. The population
/// filter (another uid, or a known start before the window) runs first; a
/// null snapshot whose exit is not confirmed is skipped when
/// [ProcessTable.foreignPids] names it. Each failed read checks that pid's
/// exit inside the pass clock. After the first settle, one separate
/// synchronous batch checks only the remaining unread pids immediately
/// before the second listing, with no added wait (issue #75, design D1).
/// Only a confirmed exit before that listing clears a first-pass failure.
/// A later disappearance clears nothing; a pid still unconfirmed is
/// `scan-unreadable`.
///
/// Any match or pid not read, pending or not, makes the second pass run, so
/// the second listing always comes after the exit evidence. The second
/// pass only verifies: it kills nothing, and a marked process there is a
/// survivor. A pid it cannot read is cleared only by
/// [ProcessTable.confirmedExits], at its read or in the bounded settle
/// after that pass; otherwise it is unreadable. There is no extra exit
/// check after the final settle and no third marker-scan pass. The final
/// settle runs only when the second pass listed, did not time out and
/// left a pid pending, and no first-pass reads remain unconfirmed
/// (issues #42 and #75).
///
/// A process can start a child after the final listing and vanish before
/// it is read, or have its exit confirmed only in the settle after the
/// final pass; the scan does not see that child. By the owner's decision
/// that race is left to OS-provided grouping (ADR 0001, issue #9; #40's
/// design D6, widened by issue #42's D3).
Future<MarkerScanResult> runMarkerScan({
  required ProcessTable table,
  required Set<String> markers,
  required DateTime oldestCreatedAt,
  Duration passTimeout = const Duration(seconds: 10),
  bool Function()? passExpiredForTesting,
  Duration Function()? settleClockForTesting,
}) async {
  Future<_Pass> pass() => _pass(
    table,
    markers,
    oldestCreatedAt,
    passTimeout,
    passExpiredForTesting,
  );

  final first = await pass();
  if (!first.listed) return const MarkerScanResult(listed: false);

  final killed = <MarkedProcess>[];
  final signalled = <MarkedProcess>[];
  for (final m in first.matches) {
    killed.add(m);
    if (table.kill(m.pid, m.startTime)) signalled.add(m);
  }
  if (first.timedOut) {
    // The timeout already fails the scan; its pending pids are dropped.
    return MarkerScanResult(timedOut: true, killed: killed);
  }
  if (first.matches.isEmpty && !first.notRead) {
    return const MarkerScanResult();
  }

  final unconfirmed = await _settle(
    table,
    signalled,
    first.pending,
    settleClockForTesting,
  );
  if (unconfirmed.isNotEmpty) {
    for (final pid in table.confirmedExits(unconfirmed)) {
      unconfirmed.remove(pid);
    }
  }
  final second = await pass();
  // The settle after the final pass runs only when it can change the
  // result: not after a failed listing or a timeout, which take
  // precedence, nor when the first pass still has an unconfirmed pid,
  // which is named first (issue #42, design D2).
  final settles =
      second.listed &&
      !second.timedOut &&
      unconfirmed.isEmpty &&
      second.pending.isNotEmpty;
  final lastUnconfirmed = settles
      ? (await _settle(
          table,
          const [],
          second.pending,
          settleClockForTesting,
        )).keys.firstOrNull
      : second.pending.keys.firstOrNull;
  return MarkerScanResult(
    listed: second.listed,
    timedOut: second.timedOut,
    unreadablePid: unconfirmed.keys.firstOrNull ?? lastUnconfirmed,
    killed: killed,
    remaining: second.matches,
  );
}

Future<_Pass> _pass(
  ProcessTable table,
  Set<String> markers,
  DateTime oldestCreatedAt,
  Duration timeout,
  bool Function()? expired,
) async {
  final pass = _Pass();
  final List<int> pids;
  try {
    pids = table.listPids();
  } on ProcessTableUnlistable {
    return pass..listed = false;
  }
  final window = oldestCreatedAt.subtract(const Duration(seconds: 1));
  final clock = Stopwatch()..start();
  const prefix = '$unitMarkerVariable=';
  // The exit check of a pid that could not be read, at that read (D1).
  void unread(int pid, int? start, {bool ownerUnknown = false}) {
    pass.notRead = true;
    if (table.confirmedExits({pid: start}).contains(pid)) return;
    if (ownerUnknown && table.foreignPids({pid}).contains(pid)) return;
    pass.pending[pid] = start;
  }

  for (var i = 0; i < pids.length; i++) {
    if (expired?.call() ?? clock.elapsed >= timeout) {
      pass.timedOut = true;
      break;
    }
    if (i % 64 == 63) await Future<void>.delayed(Duration.zero);
    final pid = pids[i];

    final ProcessSnapshot? seen;
    try {
      seen = table.snapshot(pid);
    } on ProcessReadDenied {
      unread(pid, null);
      continue;
    }
    if (seen == null) {
      unread(pid, null, ownerUnknown: true);
      continue;
    }
    if (seen.uid != table.currentUid) continue;
    // Start time 0 is the macOS short read's placeholder: unknown.
    final start = seen.startTime == 0 ? null : seen.startTime;
    if (start != null && seen.startedAt.isBefore(window)) continue;
    if (seen.zombie) {
      unread(pid, start);
      continue;
    }

    final List<String> env;
    try {
      env = table.environment(pid);
    } on Exception catch (e) {
      if (e is! ProcessGone && e is! ProcessReadDenied) rethrow;
      unread(pid, start);
      continue;
    }
    for (final entry in env) {
      if (!entry.startsWith(prefix)) continue;
      final marker = entry.substring(prefix.length);
      if (markers.contains(marker)) {
        pass.matches.add(MarkedProcess(pid, seen.startTime, marker));
      }
      break;
    }
  }
  // The last pid's exit check may have crossed the deadline.
  if (!pass.timedOut && (expired?.call() ?? clock.elapsed >= timeout)) {
    pass.timedOut = true;
  }
  return pass;
}

/// Gives killed processes and pending pids a moment for their full exit to
/// be confirmed, after either pass: no new sweep after 1 s, polling every
/// 10 ms, with
/// one [ProcessTable.confirmedExits] call per sweep. A killed process is not
/// taken as gone from a null snapshot or a zombie, which the second pass
/// does not accept either (pre-ship review round 4, F1). Returns the
/// pending pid and start-time map with only unconfirmed entries left,
/// in listing order.
Future<Map<int, int?>> _settle(
  ProcessTable table,
  List<MarkedProcess> killed,
  Map<int, int?> pending,
  Duration Function()? now,
) async {
  final Duration Function() elapsed;
  if (now == null) {
    final watch = Stopwatch()..start();
    elapsed = () => watch.elapsed;
  } else {
    final start = now();
    elapsed = () => now() - start;
  }
  // Start time 0 is the macOS short read's placeholder: unknown.
  final dying = {
    for (final m in killed) m.pid: m.startTime == 0 ? null : m.startTime,
  };
  while ((dying.isNotEmpty || pending.isNotEmpty) &&
      elapsed() < const Duration(seconds: 1)) {
    final checking = dying.isEmpty
        ? pending
        : pending.isEmpty
        ? dying
        : {...dying, ...pending};
    for (final pid in table.confirmedExits(checking)) {
      dying.remove(pid);
      pending.remove(pid);
    }
    if (dying.isNotEmpty || pending.isNotEmpty) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
  }
  return pending;
}
