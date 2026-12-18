import 'dart:async';
import 'dart:collection';
import 'dart:io';
import 'dart:isolate';

import 'package:process_containment/process_containment.dart';

import 'host_faults.dart';
import 'host_options.dart';

/// How one folder resolution ended (design D5).
sealed class ResolveResult {
  const ResolveResult();
}

/// The path is a directory: its canonical path and identity.
final class ResolveFound extends ResolveResult {
  const ResolveFound(this.directory);
  final ResolvedDirectory directory;
}

/// The path is not a directory, or cannot be opened.
final class ResolveMissing extends ResolveResult {
  const ResolveMissing(this.detail);
  final String detail;
}

/// The call did not return within the timeout.
final class ResolveTimedOut extends ResolveResult {
  const ResolveTimedOut();
}

/// Every slot is held and the call was not allowed to wait.
final class ResolveBusy extends ResolveResult {
  const ResolveBusy();
}

/// A queued call that could never get a slot: every slot is held by a call
/// that timed out and has not returned.
final class ResolveStarved extends ResolveResult {
  const ResolveStarved();
}

typedef _Wire = (String? realPath, String? id, String? detail);

class _Queued {
  _Queued(this.path, {required this.create});
  final String path;
  final bool create;
  final Completer<ResolveResult> done = Completer();
}

/// Runs `directoryIdentity` in isolates (design D5): at most
/// [HostOptions.resolveSlots] at once, each with a timeout. A call that times
/// out is abandoned, not killed, and keeps its slot until it returns, so the
/// host isolate never blocks on a folder that does not answer.
class WorkspaceResolver {
  WorkspaceResolver({
    required this.faults,
    this.slots = HostOptions.resolveSlots,
    this.timeout = HostOptions.defaultResolveTimeout,
  });

  final HostFaults faults;
  final int slots;
  final Duration timeout;

  /// Slots in use, including those held by timed-out calls.
  int _held = 0;

  /// Slots held by calls that timed out and have not returned.
  int _hung = 0;

  /// Calls that timed out and have not returned yet, for the test host.
  int get hung => _hung;

  final Queue<_Queued> _queue = Queue();

  /// Resolves [path]. With [queue] a call waits for a slot; without it a call
  /// that finds every slot held gets [ResolveBusy] at once. The slot is taken
  /// before this returns, so the order of calls is the order of slots.
  Future<ResolveResult> resolve(String path, {required bool queue}) =>
      _admit(path, queue: queue, create: false);

  /// Creates the directory [path] when it is missing, with its parents, then
  /// resolves it like [resolve] with a queue: the same slots and deadline
  /// (project-surfaces design D9).
  Future<ResolveResult> ensureDirectory(String path) =>
      _admit(path, queue: true, create: true);

  Future<ResolveResult> _admit(
    String path, {
    required bool queue,
    required bool create,
  }) {
    if (_held < slots) return _run(path, create: create);
    if (!queue) return Future.value(const ResolveBusy());
    if (_hung >= slots) return Future.value(const ResolveStarved());
    final waiting = _Queued(path, create: create);
    _queue.add(waiting);
    return waiting.done.future;
  }

  /// The deadlines of the calls running per path, so a test can fire them.
  final Map<String, List<void Function()>> _deadlines = {};

  /// Fires the deadline of every call of [path] now, as if it had passed.
  void expire(String path) {
    for (final fire in [...?_deadlines[path]]) {
      fire();
    }
  }

  /// Shares interactive filesystem admission and deadline with directory
  /// resolution. [inspect] starts a bounded worker, not I/O on this isolate.
  Future<T> inspect<T>(
    Future<T> Function() inspect, {
    required T busy,
    required T timedOut,
  }) => _held >= slots ? Future.value(busy) : _wait(inspect(), timedOut);

  Future<ResolveResult> _run(String path, {bool create = false}) {
    final fault = faults.takeResolveFault(path);
    ReceivePort? hangPort;
    if (fault != null && fault.hang) {
      hangPort = ReceivePort()
        ..listen((Object? m) {
          if (m is SendPort) faults.registerHung(path, m);
        });
    }
    final call = _spawn(
      path,
      fault?.delay.inMilliseconds ?? 0,
      hangPort?.sendPort,
      create,
    );

    return _wait(
      call.then<ResolveResult>(
        (wire) => wire.$1 != null
            ? ResolveFound(ResolvedDirectory(realPath: wire.$1!, id: wire.$2!))
            : ResolveMissing(wire.$3 ?? 'unavailable'),
        onError: (Object e) => ResolveMissing('resolution failed: $e'),
      ),
      const ResolveTimedOut(),
      onReturned: () => hangPort?.close(),
      key: path,
    );
  }

  Future<T> _wait<T>(
    Future<T> call,
    T timeoutResult, {
    void Function()? onReturned,
    String? key,
  }) {
    _held++;
    final done = Completer<T>();
    var timedOut = false;
    var returned = false;
    void fire() {
      if (timedOut || returned) return;
      timedOut = true;
      _hung++;
      done.complete(timeoutResult);
      _starveQueue();
    }

    final timer = Timer(timeout, fire);
    if (key != null) (_deadlines[key] ??= []).add(fire);

    void release() {
      returned = true;
      timer.cancel();
      if (key != null) {
        final fires = _deadlines[key];
        fires?.remove(fire);
        if (fires != null && fires.isEmpty) _deadlines.remove(key);
      }
      onReturned?.call();
      if (timedOut) {
        // Late: it only gives its slot back.
        _hung--;
      }
      _held--;
      _pump();
    }

    call.then<void>(
      (result) {
        release();
        if (!timedOut) done.complete(result);
      },
      onError: (Object error, StackTrace stack) {
        release();
        if (!timedOut) done.completeError(error, stack);
      },
    );
    return done.future;
  }

  void _pump() {
    while (_queue.isNotEmpty && _held < slots) {
      final next = _queue.removeFirst();
      _run(next.path, create: next.create).then(next.done.complete);
    }
  }

  /// When every slot is held by a timed-out call, nothing queued can run in
  /// time: finish all of it now.
  void _starveQueue() {
    if (_hung < slots) return;
    while (_queue.isNotEmpty) {
      _queue.removeFirst().done.complete(const ResolveStarved());
    }
  }

  /// The closure captures only its three arguments, so nothing of the host
  /// goes to the isolate. The delay and the hang come after the call, so a
  /// slow result is the state of the folder when the call started.
  static Future<_Wire> _spawn(
    String path,
    int delayMs,
    SendPort? hang,
    bool create,
  ) => Isolate.run<_Wire>(() async {
    _Wire wire;
    try {
      if (create) Directory(path).createSync(recursive: true);
      final r = directoryIdentity(path);
      wire = switch (r) {
        ResolvedDirectory() => (r.realPath, r.id, null),
        TargetUnavailable() => (null, null, r.detail),
      };
    } on FileSystemException catch (e) {
      wire = (null, null, e.osError?.message ?? e.message);
    } on Object catch (e) {
      wire = (null, null, 'resolution failed: $e');
    }
    if (delayMs > 0) {
      await Future<void>.delayed(Duration(milliseconds: delayMs));
    }
    if (hang != null) {
      final release = ReceivePort();
      hang.send(release.sendPort);
      await release.first;
      release.close();
    }
    return wire;
  });
}
