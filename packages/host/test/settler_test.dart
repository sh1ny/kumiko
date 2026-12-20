import 'dart:async';
import 'dart:io';

import 'package:host/src/host_faults.dart';
import 'package:host/src/host_log.dart';
import 'package:host/src/ledger.dart';
import 'package:host/src/profile_lock.dart';
import 'package:host/src/settler.dart';
import 'package:host/src/store/store.dart';
import 'package:host/src/test_hooks/test_hooks.dart';
import 'package:host_protocol/host_protocol.dart';
import 'package:process_containment/process_containment.dart';
import 'package:test/test.dart';

const _option = 'KUMIKO_TEST_PROJECT_FRAME_LEADERS';
const _id = 'fixture';
const _leader = 51;
const _start = 151;
const _bystander = 52;
final _created = DateTime.utc(2026, 1, 1);

void main() {
  late Ledger ledger;
  late HostLog log;
  late HostFaults faults;

  setUp(() async {
    final profile = Directory.systemTemp.createTempSync('kumiko-settler-');
    addTearDown(() => profile.deleteSync(recursive: true));
    final lock = (await ProfileLock.tryAcquire(profile))!;
    addTearDown(lock.release);
    final store = Store.open(profile, lock);
    addTearDown(store.close);
    ledger = Ledger(store)
      ..openInstance(
        hostPid: pid,
        hostStartedAt: null,
        desktopPid: null,
        desktopStartedAt: null,
        os: Platform.operatingSystem,
      );
    log = HostLog.open(profile, version: 'test');
    faults = HostFaults();
  });

  UnitRow row({
    String id = _id,
    String state = 'running',
    int? pid = _leader,
    int? started = _start,
    bool earlier = false,
  }) => UnitRow(
    containmentId: id,
    hostInstanceId: earlier ? ledger.instanceId - 1 : ledger.instanceId,
    kind: 'test',
    targetPath: 'fixture',
    targetIdentity: 'fixture',
    state: state,
    createdAt: _created,
    pid: pid,
    startedAt: started,
  );

  Settler settler(
    _Table table, {
    Map<String, String> env = const {_option: '1'},
  }) {
    final options = TestHostExtension.fromEnvironment(env).options;
    return Settler(
      ledger: ledger,
      log: log,
      faults: faults,
      table: table,
      fixtureScanTable: options.fixtureScanTable,
    );
  }

  Future<UnitOutcome> end(
    Settler settler,
    UnitRow row,
    _FixtureUnit unit,
  ) async {
    final settled = await settler.settle([row], live: {_id: LiveUnit(unit)});
    return settled[row.containmentId]!;
  }

  test(
    'only opt-in scans the same fixture without the unreadable bystander',
    () async {
      final table = _Table();
      final unit = _FixtureUnit();
      final pending = end(settler(table, env: const {}), row(), unit);
      await unit.terminating.future;
      expect(table.listings, 0, reason: 'termination has not confirmed exit');
      unit.exit.complete(0);
      expect((await pending).reason, 'scan-unreadable:$_bystander');
      expect(table.snapshots, contains(_bystander));
      expect(table.kills, isEmpty);

      final scopedTable = _Table();
      expect((await end(settler(scopedTable), row(), unit)).cleaned, isTrue);
      expect(scopedTable.listings, 1);
      expect(scopedTable.snapshots, isEmpty);
      expect(scopedTable.environments, isEmpty);
      expect(scopedTable.kills, isEmpty);
    },
  );

  for (final (option, value) in [
    (_option, '0'),
    (_option.toLowerCase(), '1'),
  ]) {
    test(
      'non-exact option $option=$value leaves the native population',
      () async {
        final table = _Table(marked: _id);
        final unit = _FixtureUnit()..exit.complete(0);
        expect(
          (await end(settler(table, env: {option: value}), row(), unit)).reason,
          'marked-survivor:$_bystander',
        );
        expect(table.kills, [(_bystander, 100 + _bystander)]);
      },
    );
  }

  test('listing failure is not an empty population', () async {
    final table = _Table(
      onList: () => throw const ProcessTableUnlistable('failed'),
    );
    final unit = _FixtureUnit()..exit.complete(0);
    expect((await end(settler(table), row(), unit)).reason, 'scan-unlistable');
    expect(table.listings, 1);
  });

  test(
    'a listed replacement is excluded before environment reads or signals',
    () async {
      final table = _Table(
        onList: () => [_leader, _bystander],
        onSnapshot: (pid) => _snapshot(pid, start: _start + 1),
        marked: _id,
      );
      final unit = _FixtureUnit()..exit.complete(0);
      expect((await end(settler(table), row(), unit)).cleaned, isTrue);
      expect(table.listings, 1);
      expect(table.snapshots, [_leader]);
      expect(table.environments, isEmpty);
      expect(table.kills, isEmpty);
    },
  );

  test(
    'PID reuse between listing and reading cannot reach the environment',
    () async {
      var reads = 0;
      final table = _Table(
        onList: () => [_leader, _bystander],
        onSnapshot: (pid) =>
            _snapshot(pid, start: reads++ == 0 ? _start : _start + 1),
        onConfirmedExits: (pids) => {
          if (pids[_leader] == _start && reads >= 2) _leader,
        },
        marked: _id,
      );
      final unit = _FixtureUnit()..exit.complete(0);

      expect((await end(settler(table), row(), unit)).cleaned, isTrue);
      expect(table.listings, 2);
      expect(table.confirmations, {_leader});
      expect(table.environments, isEmpty);
      expect(table.kills, isEmpty);
    },
  );

  for (final description in ['absent', 'denied', 'unknown start']) {
    test(
      'a listed leader with $description identity still needs proof',
      () async {
        final table = _Table(
          onList: () => [_leader, _bystander],
          onSnapshot: (pid) => switch (description) {
            'absent' => null,
            'denied' => throw const ProcessReadDenied(),
            _ => _snapshot(pid, start: 0),
          },
        );
        final unit = _FixtureUnit()..exit.complete(0);
        expect(
          (await end(settler(table), row(), unit)).reason,
          'scan-unreadable:$_leader',
        );
        expect(table.snapshots, everyElement(_leader));
        expect(table.confirmations, contains(_leader));
        expect(table.kills, isEmpty);
      },
    );
  }

  test(
    'a failed termination keeps the native scan and its failure reason',
    () async {
      final table = _Table(marked: _id);
      final unit = _FixtureUnit(
        result: const TerminationResult.failed('kill-failed'),
      )..exit.complete(0);
      expect((await end(settler(table), row(), unit)).reason, 'kill-failed');
      expect(table.kills, [(_bystander, 100 + _bystander)]);
    },
  );

  test('kill fault keeps the native scan with signals disabled', () async {
    faults.set(TestFault.killFails, enabled: true);
    final table = _Table(marked: _id);
    final unit = _FixtureUnit()..exit.complete(0);
    final outcomes = await settler(table)
        .settle([row()], live: {_id: LiveUnit(unit)..exited = true});
    expect(outcomes[_id]!.reason, 'marked-survivor:$_bystander');
    expect(table.environments, contains(_bystander));
    expect(table.kills, isEmpty);
  });

  test('scan fault propagates before a table is listed', () async {
    faults.set(TestFault.scanThrows, enabled: true);
    final table = _Table();
    final unit = _FixtureUnit()..exit.complete(0);
    await expectLater(end(settler(table), row(), unit), throwsStateError);
    expect(table.listings, 0);
  });

  for (final kind in [
    'pending',
    'unresolved',
    'earlier',
    'missing PID',
    'missing start time',
    'unread start time',
    'mismatched PID',
    'mismatched start time',
    'mismatched handle',
  ]) {
    test('$kind keeps the native marked-survivor result', () async {
      final target = switch (kind) {
        'pending' || 'unresolved' => row(state: kind),
        'earlier' => row(earlier: true),
        'missing PID' => row(pid: null),
        'missing start time' => row(started: null),
        'unread start time' => row(started: startTimeNotRead),
        'mismatched PID' => row(pid: _leader + 1),
        'mismatched start time' => row(started: _start + 1),
        _ => row(),
      };
      final table = _Table(marked: _id);
      final unit = _FixtureUnit(id: kind == 'mismatched handle' ? 'other' : _id)
        ..exit.complete(0);
      expect(
        (await end(settler(table), target, unit)).reason,
        'marked-survivor:$_bystander',
      );
      expect(table.kills, [(_bystander, 100 + _bystander)]);
    });
  }

  test('failed spawn uses the native scan', () async {
    final table = _Table(marked: _id);
    expect(
      await settler(table).scanFailedSpawn(row(state: 'pending', pid: null)),
      'marked-survivor:$_bystander',
    );
    expect(table.kills, [(_bystander, 100 + _bystander)]);
  });

  test('multi-row settlement preserves per-row failure reasons', () async {
    final table = _Table(marked: _id);
    final first = _FixtureUnit()..exit.complete(0);
    final other = _FixtureUnit(
      id: 'other',
      result: const TerminationResult.failed('termination-timeout'),
    )..exit.complete(0);
    final outcomes = await settler(table).settle(
      [row(), row(id: 'other')],
      live: {_id: LiveUnit(first), 'other': LiveUnit(other)},
    );
    expect(outcomes.map((id, outcome) => MapEntry(id, outcome.reason)), {
      _id: 'marked-survivor:$_bystander',
      'other': 'termination-timeout',
    });
  });
}

ProcessSnapshot _snapshot(int pid, {int? start}) => ProcessSnapshot(
  startTime: start ?? 100 + pid,
  startedAt: _created,
  uid: 1000,
);

class _FixtureUnit implements ContainedUnit {
  _FixtureUnit({
    this.id = _id,
    this.result = const TerminationResult.terminated(),
  });

  final String id;
  final TerminationResult result;
  final terminating = Completer<void>();
  final exit = Completer<int>();

  @override
  String get containmentId => id;
  @override
  int get pid => _leader;
  @override
  int get startTime => _start;
  @override
  Future<int> get exitCode => exit.future;
  @override
  UnitPipes? get pipes => null;

  @override
  Future<TerminationResult> terminate() async {
    if (!terminating.isCompleted) terminating.complete();
    await exitCode;
    return result;
  }
}

class _Table implements ProcessTable {
  _Table({this.onList, this.onSnapshot, this.onConfirmedExits, this.marked});

  final List<int> Function()? onList;
  final ProcessSnapshot? Function(int)? onSnapshot;
  final Set<int> Function(Map<int, int?>)? onConfirmedExits;
  final String? marked;
  var listings = 0;
  final snapshots = <int>[];
  final environments = <int>[];
  final confirmations = <int>{};
  final kills = <(int, int)>[];

  @override
  int get currentUid => 1000;

  @override
  List<int> listPids() {
    listings++;
    return onList?.call() ?? [_bystander];
  }

  @override
  ProcessSnapshot? snapshot(int pid) {
    snapshots.add(pid);
    return onSnapshot == null ? _snapshot(pid) : onSnapshot!(pid);
  }

  @override
  List<String> environment(int pid) {
    environments.add(pid);
    if (marked case final marker?) return ['$unitMarkerVariable=$marker'];
    throw const ProcessReadDenied();
  }

  @override
  Set<int> confirmedExits(Map<int, int?> pids) {
    confirmations.addAll(pids.keys);
    return onConfirmedExits?.call(pids) ?? const {};
  }

  @override
  Set<int> foreignPids(Set<int> pids) => const {};

  @override
  bool kill(int pid, int startTime) {
    kills.add((pid, startTime));
    return false;
  }
}
