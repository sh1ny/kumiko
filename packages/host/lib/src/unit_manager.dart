import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:host_protocol/host_protocol.dart';
import 'package:process_containment/process_containment.dart';

import 'codex_private_temp.dart';
import 'host_faults.dart';
import 'host_log.dart';
import 'host_options.dart';
import 'ledger.dart';
import 'settler.dart';
import 'workspace_resolver.dart';
import 'workspace_service.dart';

/// What the desktop told the host in `hello` that unit launches depend on.
class DesktopInfo {
  const DesktopInfo({this.pid, this.startTime, this.outerJobHeld = false});

  final int? pid;
  final int? startTime;
  final bool outerJobHeld;
}

/// Launch result retains the handle and caller-owned I/O even if a short-lived
/// child exits and settlement removes it from [UnitManager.live].
class UnitLaunch {
  const UnitLaunch({
    required this.id,
    required this.unit,
    required this.target,
  });

  final String id;
  final ContainedUnit unit;
  final ResolvedDirectory target;
  UnitPipes? get pipes => unit.pipes;
}

/// The check that authorized a launch, captured before the first await.
/// A subsequent successful check cannot authorize an older request.
class WorkspaceAdmission {
  WorkspaceAdmission(this._workspaces, WorkspaceRow row)
    : record = _workspaces.record(row) {
    if (record.availability != Availability.available) throw _unavailable();
  }

  final WorkspaceService _workspaces;
  final WorkspaceRecord record;

  RpcException _unavailable() => RpcException(
    ErrorCode.workspaceUnavailable,
    'Check ${record.path} again before launching.',
    {'workspaceId': record.id, 'path': record.path},
  );

  void _verify(ResolvedDirectory target) {
    final row = _workspaces.row(record.id);
    if (row == null) throw _unavailable();
    final current = _workspaces.record(row);
    if (current.availability != Availability.available ||
        current.seq != record.seq ||
        target.id != record.identity ||
        target.realPath != record.path) {
      throw _unavailable();
    }
  }
}

/// Starts, tracks and ends this host instance's units (design D2-D4).
///
/// A Windows Codex temp directory belongs to a pending unit before it exists;
/// reclaim only after committed removal, inside the verified owner-only root.
/// Observed links are never traversed; same-user check/use swaps are excluded.
class UnitManager {
  UnitManager({
    required this.ledger,
    required this.log,
    required this.faults,
    required this.settler,
    required this.options,
    required this.resolver,
  });

  final Ledger ledger;
  final HostLog log;
  final HostFaults faults;
  final Settler settler;
  final HostOptions options;
  final WorkspaceResolver resolver;
  CodexPrivateTemp? codexTemp;

  /// Units with a handle: running, or unresolved and retryable.
  final Map<String, LiveUnit> live = {};

  /// Set while earlier instances' rows are reconciled: launches are refused.
  bool reconciling = true;

  /// Set once the host is ending: launches are refused.
  bool shuttingDown = false;

  DesktopInfo desktop = const DesktopInfo();

  /// Called when ending units marks one unresolved, so the desktop learns
  /// the new cleanup state (`cleanup/state`).
  void Function() onUnresolved = () {};

  int _launching = 0;
  final Set<String> _ending = {};
  final Map<String, Future<UnitOutcome>> _endings = {};
  final Random _random = Random.secure();

  /// Units counting against the cap: live handles and launches in flight.
  int get unitCount => live.length + _launching;

  String _newId() {
    final bytes = List<int>.generate(8, (_) => _random.nextInt(256));
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return 'u${ledger.instanceId}-$hex';
  }

  /// Launches a unit running [argv] (the program first) with [target] as its
  /// working directory, and returns its containment id, handle and endpoints.
  ///
  /// Order (design D4): refusals that need no I/O, identity resolution, the
  /// gate, the pending row committed, the spawn, pid and start time recorded.
  ///
  /// [target] is the directory the unit is attributed to (the cleanup gate and
  /// the ledger); the unit runs in [workingDirectory] when given, else in
  /// [target]. [environment] overrides variables for this unit only. With
  /// [pty] the unit runs on a pseudo-terminal (its handles are in the live
  /// unit); a [SpawnFailed] is rethrown once the unit has been settled.
  /// With [pipes], the caller owns [UnitLaunch.pipes]: neither output stream
  /// is drained here, and settlement leaves it alive for trailing bytes/EOF.
  /// Capture the result rather than looking up an already-exited unit in
  /// [live]. Terminate the unit before abandoning blocked I/O, then close
  /// its pipes. [pipes] and [pty] are mutually exclusive.
  /// [expectedIdentity] additionally requires the captured canonical [target]
  /// and its identity to match before any pending row or native spawn.
  Future<UnitLaunch> launch({
    required String target,
    required String kind,
    required List<String> argv,
    String? expectedIdentity,
    WorkspaceAdmission? admission,
    ResolvedDirectory? resolved,
    String? workingDirectory,
    Map<String, String>? environment,
    PtyOptions? pty,
    bool pipes = false,
    bool privateTemp = false,
    // Probe launches may replace parent environment; the spawn layer always
    // inserts its own KUMIKO_UNIT after caller variables. Existing runs inherit.
    bool inheritParentEnvironment = true,
  }) async {
    if (pipes && pty != null) {
      throw ArgumentError('pipes and pty are mutually exclusive');
    }
    if (shuttingDown) {
      throw RpcException(ErrorCode.shuttingDown, 'the host is shutting down');
    }
    if (reconciling) {
      throw RpcException(
        ErrorCode.reconciling,
        'the host is reconciling earlier units; try again when it is done',
      );
    }
    if (Platform.isWindows && !(desktop.outerJobHeld && _inAnyJob())) {
      throw RpcException(
        ErrorCode.outerJobMissing,
        'the desktop does not hold this host in its job; no unit is started',
      );
    }
    if (unitCount >= options.unitCap) {
      throw RpcException(
        ErrorCode.unitCap,
        'at most ${options.unitCap} units may run',
      );
    }

    _launching++;
    try {
      // A caller that resolved [target] for this launch passes it, so the
      // folder is not resolved a second time under a deadline of its own.
      final result = resolved != null
          ? ResolveFound(resolved)
          : await resolver.resolve(target, queue: false);
      if (shuttingDown) {
        throw RpcException(ErrorCode.shuttingDown, 'the host is shutting down');
      }
      if (reconciling) {
        throw RpcException(
          ErrorCode.reconciling,
          'the host is reconciling earlier units',
        );
      }
      final ResolvedDirectory identity;
      switch (result) {
        case ResolveFound(:final directory):
          identity = directory;
        case ResolveBusy() || ResolveStarved():
          throw RpcException(ErrorCode.busy, 'target resolution is busy', {
            'target': target,
          });
        case ResolveTimedOut():
          throw RpcException(
            ErrorCode.targetUnavailable,
            'target resolution did not answer',
            {'target': target},
          );
        case ResolveMissing(:final detail):
          throw RpcException(
            ErrorCode.targetUnavailable,
            'cannot resolve target $target: $detail',
            {'target': target},
          );
      }
      if (expectedIdentity != null &&
          (identity.id != expectedIdentity || identity.realPath != target)) {
        throw const UnitTargetChanged();
      }
      // No await from here through the ledger gate to the spawn call.
      admission?._verify(identity);
      if (ledger.isUnresolved(identity: identity.id, path: identity.realPath)) {
        throw RpcException(
          ErrorCode.cleanupUnresolved,
          'cleanup of earlier processes in ${identity.realPath} is unresolved',
          {'target': identity.realPath},
        );
      }

      final id = _newId();
      if (faults.pendingWriteFails) {
        throw RpcException(
          ErrorCode.storeError,
          'injected pending write failure',
        );
      }
      ledger.insertPending(
        containmentId: id,
        kind: kind,
        targetPath: identity.realPath,
        targetIdentity: identity.id,
      );
      if (faults.crashAfterPendingWrite) _crash();

      if (privateTemp) {
        try {
          environment = codexTemp!.create(id, environment!);
        } on Object {
          // No native spawn was attempted. Do not mark cleanup unresolved.
          ledger.delete(id);
          rethrow;
        }
      }
      final failRunningWrite = faults.runningWriteFails;
      final ContainedUnit unit;
      ContainedUnit? spawned;
      try {
        if (privateTemp) {
          options.codexTempFaultForTesting?.call(
            environment!['TEMP']!,
            id,
            created: true,
          );
        }
        unit = spawned = await _spawn(
          id,
          argv,
          workingDirectory ?? identity.realPath,
          environment,
          pty,
          pipes,
          inheritParentEnvironment,
        );
        if (faults.identityReadFails) await _failIdentity(unit);
      } on Object catch (e) {
        if (spawned != null && spawned.pipes == null) {
          await _releaseUnclaimedIo(spawned);
        }
        try {
          // A piped descendant can retain a write end outside the leader's
          // session. Complete the existing marker scan before joining readers.
          if (spawned?.pipes != null) await spawned!.terminate();
          await _settleFailedSpawn(id, e);
        } finally {
          if (spawned?.pipes != null) await _releaseUnclaimedIo(spawned!);
        }
        if (e is SpawnFailed || e is ProcessException) rethrow;
        throw RpcException(ErrorCode.internalError, 'spawn failed: $e');
      }
      if (faults.crashAfterSpawnBeforePid) _crash();

      try {
        if (failRunningWrite) {
          await faults.waitForRunningWriteFailureRelease();
          throw RpcException(
            ErrorCode.storeError,
            'injected running write failure',
          );
        }
        ledger.markRunning(id, unit.pid, unit.startTime);
      } on Object {
        // The pending row stays until the unit is settled like any other:
        // termination, the marker scan, then the row is deleted or marked
        // unresolved, which gates the workspace.
        live[id] = LiveUnit(unit);
        try {
          await end(id);
        } on Object {
          // The row stays pending; the next host reconciles it.
          log.event('unit-end-failed', ids: {'unit': id});
        }
        // Nobody took the I/O endpoints yet: they go with the failed launch.
        await _releaseUnclaimedIo(unit);
        rethrow;
      }
      final entry = live[id] = LiveUnit(unit);
      unawaited(
        unit.exitCode.then((_) {
          entry.exited = true;
          // A unit that ends by itself goes through the same routine as one
          // the host ends, guarded by the unit's state.
          if (!_ending.contains(id) &&
              !shuttingDown &&
              ledger.unit(id)?.state == 'running') {
            unawaited(end(id).then<void>((_) {}, onError: (Object _) {}));
          }
        }),
      );
      log.event('unit-launched', ids: {'unit': id});
      return UnitLaunch(id: id, unit: unit, target: identity);
    } finally {
      _launching--;
    }
  }

  Future<ContainedUnit> _spawn(
    String id,
    List<String> argv,
    String workingDirectory,
    Map<String, String>? environment,
    PtyOptions? pty,
    bool pipes,
    bool inheritParentEnvironment,
  ) async {
    if (Platform.isWindows) {
      return spawnWindowsUnit(
        executable: argv.first,
        args: argv.sublist(1),
        containmentId: id,
        workingDirectory: workingDirectory,
        environment: environment,
        inheritParentEnvironment: inheritParentEnvironment,
        pty: pty,
        pipes: pipes,
      );
    }
    final unit = await spawnPosixUnit(
      shimExecutable: Platform.resolvedExecutable,
      containmentId: id,
      argv: argv,
      workingDirectory: workingDirectory,
      environment: environment,
      inheritParentEnvironment: inheritParentEnvironment,
      pty: pty,
      pipes: pipes,
      beforeStartTimeReadForTesting: switch (options.spawnIdentityForTesting) {
        SpawnIdentityForTesting.reaped => (process) => process.exitCode.timeout(
          const Duration(minutes: 2),
        ),
        _ => null,
      },
      snapshotForTesting: switch (options.spawnIdentityForTesting) {
        SpawnIdentityForTesting.unconfirmed ||
        SpawnIdentityForTesting.forcedGone => (_) => null,
        _ => null,
      },
      probeForTesting: switch (options.spawnIdentityForTesting) {
        SpawnIdentityForTesting.unconfirmed => (_) => 0,
        SpawnIdentityForTesting.forcedGone => (_) => esrch,
        _ => null,
      },
    );
    // A PTY consumed its shim pipes during spawn. Piped units hand both
    // outputs to the caller. Plain units retain the existing discard drain.
    if (pty == null && !pipes) {
      unit.process.stdout.drain<void>();
      unit.process.stderr.drain<void>();
    }
    return unit;
  }

  bool _inAnyJob() {
    try {
      return isProcessHandleInJob(-1, 0); // current process, any job
    } on Object {
      return false;
    }
  }

  /// Drops the pending row of a spawn that failed. A failed `Process.start`
  /// ran nothing. On POSIX any later failure may follow a started leader
  /// whose descendants outlive it, so the marker scan ends whatever carries
  /// the unit's marker first; a survivor marks the row unresolved. On
  /// Windows a failed spawn's job ends with it.
  ///
  /// A spawn whose identity was not confirmed ([SpawnIdentityUnconfirmed],
  /// or a [SpawnFailed] carrying `unconfirmedPid`) is different (#18, design
  /// D5, constraint C9): its row is marked unresolved with
  /// `spawn-identity-unconfirmed:<pid>` before the marker scan and never
  /// written after it, so the workspace is gated from then on and a Retry or
  /// Confirm made meanwhile is never undone. The scan cannot see a process
  /// whose snapshot reads null, so a clean scan proves nothing; it only ends
  /// what carries the marker. A scan error is logged and never replaces the
  /// spawn's own error. Retry and restart (a thrown settle included) keep the
  /// reason, and Confirm alone clears it. The pid in the reason is diagnostic
  /// only and is never recorded as the row's leader, so nothing signals it.
  ///
  /// The gate starts at that write (constraint C11): while a PTY spawn whose
  /// identity is already in doubt still awaits its status, or if the write
  /// itself fails, a second launch can pass it (#34).
  Future<void> _settleFailedSpawn(String id, Object error) async {
    final row = ledger.unit(id);
    final unconfirmedPid = switch (error) {
      SpawnIdentityUnconfirmed(:final pid) => pid,
      SpawnFailed(:final unconfirmedPid) => unconfirmedPid,
      _ => null,
    };
    if (row != null && unconfirmedPid != null) {
      ledger.markUnresolved(
        id,
        '$spawnIdentityUnconfirmedPrefix$unconfirmedPid',
      );
      onUnresolved();
      try {
        await settler.scanFailedSpawn(row);
      } on Object catch (e) {
        log.event(
          'failed-spawn-scan-error',
          code: '${e.runtimeType}',
          ids: {'unit': id},
        );
      }
      return;
    }
    final reason = error is ProcessException || row == null
        ? null
        : await settler.scanFailedSpawn(row);
    if (reason == null) {
      ledger.delete(id);
    } else {
      ledger.markUnresolved(id, reason);
      onUnresolved();
    }
  }

  /// Releases unclaimed I/O after a failed launch. Pipes are joined only
  /// after termination/settlement closes the child ends. For a PTY, start
  /// console close first, then close both handles as an abandoned open does.
  static Future<void> _releaseUnclaimedIo(ContainedUnit unit) async {
    // Launch failed before a caller could take these endpoints. Settlement
    // must kill the unit before disposal can join blocked native I/O.
    final pipes = unit.pipes;
    if (pipes != null) {
      await unit.terminate();
      await pipes.close();
    }
    final pty = switch (unit) {
      PosixUnit(:final pty) => pty,
      WindowsUnit(:final pty) => pty,
      _ => null,
    };
    if (pty == null) return;
    if (pty.console case final console?) {
      (await ConsoleCloser.start(console)).done.ignore();
    }
    closePtyHandle(pty.readHandle);
    closePtyHandle(pty.writeHandle);
  }

  /// Fails a spawn after the unit started, as `spawnPosixUnit` does when the
  /// leader's start time cannot be read: the leader is killed, descendants
  /// it started are not (test faults only). On Windows the unit's job ends
  /// with the spawn, as it does when `spawnWindowsUnit` fails.
  Future<Never> _failIdentity(ContainedUnit unit) async {
    await faults.waitForIdentityFailureRelease();
    if (unit is WindowsUnit) {
      await unit.terminate();
      unit.close();
    } else {
      Process.killPid(unit.pid, ProcessSignal.sigkill);
    }
    throw StateError('injected: start time could not be read');
  }

  /// An abrupt end, as a crash would be (test faults only).
  Never _crash() => exit(86);

  /// Ends one unit: terminate, scan, then delete its row or mark it
  /// unresolved. A second call for a unit being ended joins the first.
  Future<UnitOutcome> end(String containmentId) {
    final running = _endings[containmentId];
    if (running != null) return running;
    if (!live.containsKey(containmentId)) {
      return Future.error(
        RpcException(ErrorCode.invalidParams, 'unknown unit $containmentId'),
      );
    }
    final batch = endUnits([containmentId]);
    return batch.then((m) => m[containmentId]!);
  }

  /// Ends units with one shared termination and scan pass. With
  /// [shuttingDown] a unit not confirmed keeps its row (see [Settler.apply]).
  Future<Map<String, UnitOutcome>> endUnits(
    Iterable<String> ids, {
    bool shuttingDown = false,
  }) async {
    final mine = [
      for (final id in ids)
        if (live.containsKey(id) && _ending.add(id)) id,
    ];
    final done = Completer<Map<String, UnitOutcome>>();
    for (final id in mine) {
      _endings[id] = done.future.then((m) => m[id]!);
    }
    try {
      final rows = <UnitRow>[for (final id in mine) ?ledger.unit(id)];
      final outcomes = await settler.settle(rows, live: live);
      settler.apply(rows, outcomes, shuttingDown: shuttingDown);
      if (!shuttingDown && outcomes.values.any((o) => !o.cleaned)) {
        onUnresolved();
      }
      for (final row in rows) {
        if (outcomes[row.containmentId]!.cleaned) _release(row.containmentId);
      }
      done.complete(outcomes);
      return outcomes;
    } on Object catch (e) {
      done.completeError(e);
      rethrow;
    } finally {
      for (final id in mine) {
        _ending.remove(id);
        unawaited(
          _endings.remove(id)!.then<void>((_) {}, onError: (Object _) {}),
        );
      }
    }
  }

  /// Drops the handle of a unit that is cleaned or confirmed.
  void _release(String id) {
    final entry = live.remove(id);
    final unit = entry?.unit;
    if (unit is WindowsUnit) unit.close();
  }

  /// Releases handles of units whose rows were deleted by a confirmation.
  void releaseAll(Iterable<String> ids) => ids.forEach(_release);

  /// Ends every unit, in parallel, within [deadline]; whatever is not
  /// confirmed by then keeps its ledger row for the next host.
  Future<void> shutdown(Duration deadline) async {
    shuttingDown = true;
    final clock = Stopwatch()..start();
    const launchGrace = Duration(seconds: 5);
    final standDown = deadline < launchGrace ? deadline : launchGrace;
    while (_launching > 0 && clock.elapsed < standDown) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    final ids = live.keys.toList();
    // Units already being ended are left out of the new batch; their
    // running end is joined within the same deadline.
    final inProgress = [for (final id in ids) ?_endings[id]];
    final all = Future.wait([
      endUnits(ids, shuttingDown: true),
      for (final f in inProgress) f.then<void>((_) {}, onError: (Object _) {}),
    ]);
    try {
      await all.timeout(deadline - clock.elapsed);
    } on TimeoutException {
      // At the deadline the host stops: rows stay as they are, except that
      // an unresolved one is marked.
      for (final id in ids) {
        final row = ledger.unit(id);
        if (row != null && row.state == 'unresolved') {
          ledger.markUnresolved(id, 'shutdown-deadline: ${row.reason}');
        }
      }
      log.event('shutdown-deadline', ids: {'units': ids.length});
    }
  }
}

/// A captured target no longer denotes the same canonical directory.
class UnitTargetChanged implements Exception {
  const UnitTargetChanged();
}
