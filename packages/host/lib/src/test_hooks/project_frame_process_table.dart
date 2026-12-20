import 'package:process_containment/process_containment.dart';

/// The recorded leader's entry in the native process table.
class ProjectFrameProcessTable implements ProcessTable {
  ProjectFrameProcessTable(this._native, this._pid, this._startTime);

  final ProcessTable _native;
  final int _pid;
  final int _startTime;

  @override
  int get currentUid => _native.currentUid;

  bool _isReplacement(ProcessSnapshot? seen) =>
      seen != null && seen.startTime > 0 && seen.startTime != _startTime;

  @override
  List<int> listPids() {
    if (!_native.listPids().contains(_pid)) return const [];
    try {
      if (_isReplacement(_native.snapshot(_pid))) return const [];
    } on ProcessReadDenied {
      // A refused read is not proof of replacement. Let the scan handle it.
    }
    return [_pid];
  }

  @override
  ProcessSnapshot? snapshot(int pid) {
    final seen = _native.snapshot(pid);
    // The PID can be reused between listing and reading. Keep a replacement
    // out of the environment read and ask the native table for exit proof.
    return _isReplacement(seen) ? null : seen;
  }

  @override
  List<String> environment(int pid) => _native.environment(pid);

  @override
  Set<int> confirmedExits(Map<int, int?> pids) => _native.confirmedExits(
    pids.containsKey(_pid) && pids[_pid] == null
        ? {...pids, _pid: _startTime}
        : pids,
  );

  @override
  Set<int> foreignPids(Set<int> pids) => _native.foreignPids(pids);

  @override
  bool kill(int pid, int startTime) =>
      pid == _pid && startTime == _startTime && _native.kill(pid, startTime);
}
