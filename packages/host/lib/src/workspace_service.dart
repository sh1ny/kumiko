import 'dart:async';
import 'dart:math';

import 'package:host_protocol/host_protocol.dart';
import 'package:path/path.dart' as p;
import 'package:process_containment/process_containment.dart';
import 'package:sqlite3/sqlite3.dart';

import 'git_reader.dart';
import 'git_worktree_writer.dart';
import 'host_log.dart';
import 'host_options.dart';
import 'ledger.dart';
import 'project_page.dart';
import 'project_probe.dart';
import 'store/store.dart';
import 'workspace_resolver.dart';

/// One `workspace` row.
class WorkspaceRow {
  const WorkspaceRow({
    required this.id,
    required this.path,
    required this.identity,
    required this.label,
  });

  factory WorkspaceRow.fromRow(Row r) => WorkspaceRow(
    id: r['id'] as String,
    path: r['path'] as String,
    identity: r['identity'] as String,
    label: r['label'] as String,
  );

  final String id;
  final String path;
  final String identity;
  final String label;
}

/// A folder was checked at [request]. A later open in the same repository
/// can refresh its shared discoveries without changing the folder's binding.
class _Shown {
  const _Shown(this.request, this.generation, this.result, this.published);

  Availability get availability =>
      result.reason == null ? Availability.available : Availability.unavailable;

  final int request;
  final int generation;
  final ProbeResult result;
  final int published;
}

/// Reasons a workspace is unavailable.
abstract final class UnavailableReason {
  static const String missing = 'target-unavailable';
  static const String notAnswering = 'not answering';
  static const String hostBusy = 'host busy resolving folders';
}

/// `workspace/open`, `project/check` and load all verify a directory and its
/// Git membership before publishing a single result.
class WorkspaceService {
  WorkspaceService({
    required this._store,
    required this.ledger,
    required this.log,
    required this.options,
    required this.resolver,
    required this.notify,
    GitReader? reader,
    GitWorktreeWriter? writer,
  }) : _probe = ProjectProbe(resolver, reader: reader) {
    _writer = writer ?? GitWorktreeWriter(_probe.reader);
  }

  final Store _store;
  final Ledger ledger;
  final HostLog log;
  final HostOptions options;
  final WorkspaceResolver resolver;

  /// Sends a notification to the desktop.
  final void Function(String method, Json params) notify;

  final ProjectProbe _probe;
  late final GitWorktreeWriter _writer;
  bool _shuttingDown = false;

  Completer<void>? _creationDone;

  Future<void> shutdown() async {
    _shuttingDown = true;
    final creation = _creationDone?.future;
    await _probe.reader.shutdown();
    await creation;
  }

  ({ProjectCreateParams request, Set<String> members})? _creation;
  bool _loadStarted = false;

  /// Reserve one sequence for a request before any await. The latest request
  /// supersedes even a still-running check; only its final result is usable.
  int _resolveSeq = 0;
  final Map<String, int> _latest = {};
  final Map<String, _Shown> _shown = {};
  final Map<String, Future<ResolveResult>> _queued = {};

  _Shown? _checked(String id) {
    final shown = _shown[id];
    return shown?.request == _latest[id] ? shown : null;
  }

  ProbeResult? probeFor(String id) => _checked(id)?.result;
  int? generationFor(String id) => _checked(id)?.generation;

  static final Random _random = Random.secure();

  T _guard<T>(T Function() body) {
    try {
      return body();
    } on SqliteException catch (e) {
      throw RpcException(ErrorCode.storeError, 'workspace store failed: $e');
    }
  }

  // --- rows ----------------------------------------------------------------

  List<WorkspaceRow> rows() => _guard(
    () => [
      for (final r in _store.select(
        'SELECT id, path, identity, label FROM workspace ORDER BY rowid',
      ))
        WorkspaceRow.fromRow(r),
    ],
  );

  WorkspaceRow? row(String id) => _guard(() {
    final found = _store.select(
      'SELECT id, path, identity, label FROM workspace WHERE id = ?',
      [id],
    );
    return found.isEmpty ? null : WorkspaceRow.fromRow(found.single);
  });

  WorkspaceRow? _rowWhere(String column, String value) => _guard(() {
    final found = _store.select(
      'SELECT id, path, identity, label FROM workspace WHERE $column = ?',
      [value],
    );
    return found.isEmpty ? null : WorkspaceRow.fromRow(found.first);
  });

  WorkspaceRow requireRow(String id) =>
      row(id) ??
      (throw RpcException(ErrorCode.unknownWorkspace, 'no workspace $id'));

  /// The directory a workspace's cleanup state is attributed to.
  ({String identity, String path})? cleanupTarget(String id) {
    final r = row(id);
    return r == null ? null : (identity: r.identity, path: r.path);
  }

  /// An outstanding check does not change the last published membership
  /// until it settles. A decision about that exact group can still commit.
  void requireForgetGroup(ProjectForgetParams params) {
    final creation = _creation;
    if (creation != null &&
        (params.group == creation.request.repository ||
            params.ids.any(creation.members.contains))) {
      throw RpcException(ErrorCode.busy, 'Worktree creation is in progress.');
    }
    final remaining = params.ids.toSet();
    for (final entry in _shown.entries) {
      final shown = entry.value;
      if (shown.result.membership.group != params.group) continue;
      if (shown.generation != params.generation ||
          !remaining.remove(entry.key)) {
        _staleProject();
      }
    }
    if (remaining.isNotEmpty) _staleProject();
  }

  void invalidateForgotten(List<String> ids) {
    for (final id in ids) {
      _latest.remove(id);
      _shown.remove(id);
    }
  }

  // --- records -------------------------------------------------------------

  WorkspaceRecord record(WorkspaceRow r) {
    final shown = _checked(r.id);
    return WorkspaceRecord(
      id: r.id,
      path: r.path,
      label: r.label,
      identity: r.identity,
      availability: shown?.availability ?? Availability.checking,
      reason: shown?.result.reason,
      seq: shown?.published ?? _latest[r.id] ?? 0,
      generation: shown?.generation,
      membership: shown?.result.membership,
      cleanup: WorkspaceCleanup(
        groups: ledger.unresolvedGroupCountFor(
          identity: r.identity,
          path: r.path,
        ),
      ),
    );
  }

  List<WorkspaceRecord> records() => [for (final r in rows()) record(r)];

  WorkspaceListResult list() => WorkspaceListResult(
    workspaces: records(),
    cleanupRevision: ledger.revision,
  );

  void _publish(WorkspaceRow r) => notify(
    Method.workspaceChanged,
    WorkspaceChanged(
      workspace: record(r),
      cleanupRevision: ledger.revision,
    ).toJson(),
  );

  // --- ordering ------------------------------------------------------------

  ProbeResult _unavailable(String id, String reason) => ProbeResult(
    membership: ProjectMembership(
      group: 'workspace:$id',
      kind: ProjectRowKind.standalone,
    ),
    reason: reason,
  );

  static const _maxOutputBytes = 64 * 1024 * 1024;

  ProbeResult _shareList(ProjectMembership membership, ProbeResult source) =>
      ProbeResult(
        membership: membership,
        worktrees: source.worktrees,
        localBranches: source.localBranches,
        outputBytes: source.outputBytes,
      );

  /// Never let a delayed picker resolution displace a newer check.
  bool _claim(String id, int seq) {
    if ((_latest[id] ?? 0) > seq) return false;
    _latest[id] = seq;
    return true;
  }

  bool _fitsProject(ProbeResult result, {String? replacing}) {
    final counted = {result.membership.repository};
    var bytes = result.outputBytes;
    for (final entry in _shown.entries) {
      if (entry.key == replacing) continue;
      final peer = entry.value.result;
      final repository = peer.membership.repository;
      if (repository != null && counted.add(repository)) {
        bytes += peer.outputBytes;
      }
    }
    return bytes <= _maxOutputBytes;
  }

  /// Entries are owned by the repository generation, not copied per folder.
  /// A slow sibling may join an already newer generation but cannot replace it.
  void _publishCheck(WorkspaceRow target, int seq, ProbeResult result) {
    final repository = result.membership.repository;
    var generation = seq;
    if (repository != null) {
      _Shown? previous;
      for (final entry in _shown.entries) {
        if (entry.key != target.id &&
            entry.value.result.membership.repository == repository) {
          previous = entry.value;
          break;
        }
      }
      if (previous != null && previous.generation >= seq) {
        generation = previous.generation;
        result = _shareList(result.membership, previous.result);
      } else if (!_fitsProject(result, replacing: target.id)) {
        result = _unavailable(target.id, 'Git project lists exceed 64 MiB');
      } else if (previous != null) {
        for (final entry in _shown.entries) {
          final peer = entry.value;
          if (entry.key == target.id ||
              peer.result.membership.repository != repository) {
            continue;
          }
          final visible = _checked(entry.key) != null;
          _shown[entry.key] = _Shown(
            peer.request,
            seq,
            _shareList(peer.result.membership, result),
            visible ? ++_resolveSeq : peer.published,
          );
          if (visible) _publish(requireRow(entry.key));
        }
      }
    }
    _shown[target.id] = _Shown(seq, generation, result, ++_resolveSeq);
    _publish(target);
  }

  /// Commit the staged identity only after Git succeeds. There is no await
  /// between the ordering check, the store update and publication.
  void _apply(
    String id,
    int seq,
    ProbeResult result, {
    ResolvedDirectory? directory,
    bool relocate = false,
  }) {
    if (_latest[id] != seq) return;
    var current = requireRow(id);
    if (directory != null && result.reason == null) {
      final path = relocate ? directory.realPath : current.path;
      if (path != current.path || directory.id != current.identity) {
        final label = relocate ? _labelOf(path) : current.label;
        _guard(
          () => _store.execute(
            'UPDATE workspace SET path = ?, identity = ?, label = ? WHERE id = ?',
            [path, directory.id, label, id],
          ),
        );
        current = WorkspaceRow(
          id: id,
          path: path,
          identity: directory.id,
          label: label,
        );
      }
    }
    _publishCheck(current, seq, result);
  }

  Future<void> _checkSaved(
    WorkspaceRow target,
    int seq, {
    required bool queue,
    bool startup = false,
  }) async {
    final id = target.id;
    _latest[id] = seq;
    if (!startup) _publish(target);
    // Keep at most one background resolution queued per ID. An interactive
    // retry may overtake it without inheriting the older directory snapshot.
    final previous = _queued[id];
    if (queue && previous != null) {
      await previous;
      if (_latest[id] != seq) return;
    }
    final pending = resolver.resolve(target.path, queue: queue);
    if (queue) _queued[id] = pending;
    final resolution = await pending;
    if (queue) _queued.remove(id);
    if (_latest[id] != seq) return;
    switch (resolution) {
      case ResolveFound(:final directory):
        final result = await _probe.check(directory, savedId: id);
        _apply(id, seq, result, directory: directory);
      case ResolveMissing():
        _apply(id, seq, _unavailable(id, UnavailableReason.missing));
      case ResolveTimedOut():
        _apply(id, seq, _unavailable(id, UnavailableReason.notAnswering));
      case ResolveStarved() || ResolveBusy():
        _apply(id, seq, _unavailable(id, UnavailableReason.hostBusy));
    }
  }

  WorkspaceRecord _settled(String id) {
    final current = record(requireRow(id));
    if (current.availability == Availability.checking) {
      throw RpcException(
        ErrorCode.staleGeneration,
        'a newer check is still running',
      );
    }
    return current;
  }

  // --- requests ------------------------------------------------------------

  Future<WorkspaceOpenResult> open(String path) async {
    final seq = ++_resolveSeq;
    final saved = _rowWhere('path', path);
    if (saved != null) _latest[saved.id] = seq;
    final result = await resolver.resolve(path, queue: false);
    if (saved != null && result is! ResolveFound) {
      final reason = switch (result) {
        ResolveMissing() => UnavailableReason.missing,
        ResolveTimedOut() => UnavailableReason.notAnswering,
        _ => UnavailableReason.hostBusy,
      };
      _apply(saved.id, seq, _unavailable(saved.id, reason));
    }
    switch (result) {
      case ResolveBusy():
        throw RpcException(
          ErrorCode.busy,
          'the host is resolving too many folders',
        );
      case ResolveTimedOut():
        throw RpcException(
          ErrorCode.resolveTimeout,
          'the folder did not answer in time',
        );
      case ResolveMissing(:final detail):
        throw RpcException(ErrorCode.targetUnavailable, detail);
      case ResolveStarved():
        throw RpcException(ErrorCode.busy, 'the host is resolving folders');
      case ResolveFound(:final directory):
        var known = _match(directory);
        var relocate = false;
        if (saved != null && saved.id != known?.id) {
          _apply(
            saved.id,
            seq,
            _unavailable(saved.id, UnavailableReason.missing),
          );
        }
        if (known != null && !_claim(known.id, seq)) {
          return _opened(_settled(known.id), existing: true);
        }
        if (known != null && known.path != directory.realPath) {
          relocate = await _moved(known, directory);
          // The old path check may outlive removal. Only the original row
          // can be relocated; another open may already own the new path.
          if (row(known.id) == null) {
            known = _match(directory);
            relocate = false;
          }
          if (known != null && !_claim(known.id, seq)) {
            return _opened(_settled(known.id), existing: true);
          }
        }
        final checked = await _probe.check(directory, savedId: known?.id);
        // Concurrent opens through aliases can finish in either order.
        final existing = known ?? _match(directory);
        if (existing != null) {
          if (known == null) _claim(existing.id, seq);
          _apply(
            existing.id,
            seq,
            checked,
            directory: directory,
            relocate: relocate,
          );
          return _opened(_settled(existing.id), existing: true);
        }
        final created = _create(directory);
        _latest[created.id] = seq;
        _publishCheck(created, seq, checked);
        return _opened(record(created), existing: false);
    }
  }

  WorkspaceRow? _match(ResolvedDirectory directory) =>
      _rowWhere('identity', directory.id) ??
      _rowWhere('path', directory.realPath);

  WorkspaceOpenResult _opened(
    WorkspaceRecord workspace, {
    required bool existing,
  }) => WorkspaceOpenResult(
    workspace: workspace,
    existing: existing,
    cleanupRevision: ledger.revision,
  );

  /// The directory of [known], matched by identity, was opened at another
  /// path: it moved when its stored path no longer resolves to it (missing
  /// or another directory). A link to it leaves the stored path, and so
  /// does a stored path that cannot be resolved now, or one another
  /// workspace already holds.
  Future<bool> _moved(WorkspaceRow known, ResolvedDirectory directory) async {
    if (known.identity != directory.id ||
        _rowWhere('path', directory.realPath) != null) {
      return false;
    }
    return switch (await resolver.resolve(known.path, queue: false)) {
      ResolveMissing() => true,
      ResolveFound(directory: final at) => at.id != directory.id,
      _ => false,
    };
  }

  void _requireRoom({required bool reserved}) {
    final count =
        _guard(() => _store.select('SELECT COUNT(*) AS n FROM workspace'))
                .single['n']
            as int;
    final held = !reserved && _creation != null ? 1 : 0;
    if (count + held >= options.workspaceCap) {
      throw RpcException(
        ErrorCode.workspaceCap,
        'at most ${options.workspaceCap} workspaces',
      );
    }
  }

  WorkspaceRow _create(ResolvedDirectory directory, {bool reserved = false}) {
    _requireRoom(reserved: reserved);
    if (!reserved && _creation?.request.destination == directory.realPath) {
      throw RpcException(ErrorCode.busy, 'Worktree creation is in progress.');
    }
    final created = WorkspaceRow(
      id: _newId(),
      path: directory.realPath,
      identity: directory.id,
      label: _labelOf(directory.realPath),
    );
    _guard(
      () => _store.execute(
        'INSERT INTO workspace(id, path, identity, label, added_at) '
        'VALUES (?, ?, ?, ?, ?)',
        [
          created.id,
          created.path,
          created.identity,
          created.label,
          DateTime.now().toUtc().toIso8601String(),
        ],
      ),
    );
    return created;
  }

  // --- discovery -----------------------------------------------------------

  static Never _staleProject() => throw RpcException(
    ErrorCode.staleGeneration,
    'Project or checkout changed. Check again.',
  );

  ({String id, ProbeResult project}) requireProject(
    String repository,
    int generation,
  ) {
    for (final id in _shown.keys) {
      final shown = _checked(id);
      if (shown != null &&
          shown.generation == generation &&
          shown.result.membership.repository == repository) {
        return (id: id, project: shown.result);
      }
    }
    _staleProject();
  }

  ProjectListResult listProject(ProjectListParams params) {
    final project = requireProject(
      params.repository,
      params.generation,
    ).project;
    if (params.kind == ProjectListKind.localBranches) {
      return projectPage(params, project.localBranches);
    }
    final saved = <String, String>{};
    final paths = <String>{};
    for (final row in rows()) {
      paths.add(row.path);
      final membership = probeFor(row.id)?.membership;
      if (membership != null &&
          (membership.kind == ProjectRowKind.main ||
              membership.kind == ProjectRowKind.worktree)) {
        saved[membership.checkout!] = row.id;
      }
    }
    return projectPage(
      params,
      project.worktrees,
      present: (entry) {
        if (entry.bare) return entry;
        final id = saved[entry.handle];
        // A path may suppress a duplicate missing or unchecked saved folder.
        // Only a checked checkout identity can *establish* a match.
        if (id == null) return paths.contains(entry.path) ? null : entry;
        return ProjectListEntry(
          handle: entry.handle,
          path: entry.path,
          branch: entry.branch,
          commit: entry.commit,
          main: entry.main,
          unborn: entry.unborn,
          savedId: id,
        );
      },
    );
  }

  ({String repository, ProjectListEntry target}) _discovery(
    ProjectOpenParams params,
  ) {
    final visited = <String>{};
    for (final id in _shown.keys) {
      final shown = _checked(id);
      if (shown == null || shown.generation != params.generation) continue;
      final repository = shown.result.membership.repository;
      if (repository == null || !visited.add(repository)) continue;
      for (final target in shown.result.worktrees) {
        if (target.handle != params.handle) continue;
        if (target.bare || target.reason != null) {
          throw RpcException(
            ErrorCode.targetUnavailable,
            target.reason ?? 'A bare repository has no checkout to open.',
          );
        }
        return (repository: repository, target: target);
      }
    }
    _staleProject();
  }

  Future<ProjectOpenResult> openProject(ProjectOpenParams params) async {
    final discovery = _discovery(params);
    final target = discovery.target;
    final seq = ++_resolveSeq;
    final resolution = await resolver.resolve(target.path!, queue: false);
    if (resolution is ResolveBusy || resolution is ResolveStarved) {
      throw RpcException(
        ErrorCode.busy,
        'Host busy resolving folders. Check again.',
      );
    }
    if (resolution is ResolveTimedOut) {
      throw RpcException(
        ErrorCode.resolveTimeout,
        'Checkout did not answer. Check again.',
      );
    }
    if (resolution is! ResolveFound ||
        resolution.directory.realPath != target.path) {
      _staleProject();
    }
    final directory = resolution.directory;
    final known = _match(directory);
    final relocate =
        known != null &&
        known.path != directory.realPath &&
        await _moved(known, directory);
    final checked = await _probe.check(directory);
    final reason = checked.reason;
    if (reason != null) {
      throw RpcException(ErrorCode.staleGeneration, '$reason Check again.');
    }
    final membership = checked.membership;
    if (membership.repository != discovery.repository ||
        membership.checkout != target.handle ||
        membership.kind !=
            (target.main ? ProjectRowKind.main : ProjectRowKind.worktree)) {
      _staleProject();
    }

    // No await from here through publication. A refresh, removal or a picker
    // opening this same target may have won while the probe was running.
    requireProject(discovery.repository, params.generation);
    final existing = _match(directory);
    if (existing?.id != known?.id ||
        (existing != null &&
            (existing.identity != directory.id ||
                probeFor(existing.id)?.membership.checkout != target.handle))) {
      _staleProject();
    }
    if (!_fitsProject(checked, replacing: existing?.id)) {
      throw RpcException(
        ErrorCode.targetUnavailable,
        'Git project lists exceed 64 MiB',
      );
    }
    final WorkspaceRow opened;
    if (existing == null) {
      opened = _create(directory);
      _latest[opened.id] = seq;
      _publishCheck(opened, seq, checked);
    } else {
      if (!_claim(existing.id, seq)) _staleProject();
      _apply(
        existing.id,
        seq,
        checked,
        directory: directory,
        relocate: relocate,
      );
      opened = requireRow(existing.id);
    }
    return ProjectOpenResult(
      workspace: record(opened),
      existing: existing != null,
      cleanupRevision: ledger.revision,
    );
  }

  // --- worktree creation ---------------------------------------------------

  void _requireUnused(ProbeResult project, String path) {
    if (project.worktrees.any((entry) => p.equals(entry.path!, path)) ||
        _rowWhere('path', path) != null) {
      throw const GitReadFailure(
        'This folder is already registered. Choose another branch name.',
      );
    }
  }

  Future<ProjectPreviewResult> previewProject(
    ProjectPreviewParams params,
  ) async {
    final project = requireProject(
      params.repository,
      params.generation,
    ).project;
    final branch = params.branch;
    var destination = '';
    var branchError = worktreeBranchError(branch);
    String? destinationError;
    if (branchError == null) {
      try {
        final source = project.mainCheckout.path!;
        destination = worktreeDestination(source, branch);
        for (final entry in project.localBranches) {
          if (worktreeBranchConflict(branch, entry.branch!)) {
            branchError = '${entry.branch} already exists. Choose a new name.';
            break;
          }
        }
        if (branchError == null) {
          _requireUnused(project, destination);
          await _writer.preview(source: source, branch: branch);
        }
      } on GitReadFailure catch (failure) {
        destinationError = failure.reason;
      }
    }
    requireProject(params.repository, params.generation);
    return ProjectPreviewResult(
      generation: params.generation,
      destination: destinationError == null && branchError == null
          ? destination
          : clampUtf8(destination, maxPathBytes),
      branchError: branchError,
      destinationError: destinationError,
    );
  }

  Future<ProjectCreateResult> createProject(ProjectCreateParams params) {
    // Only the reply races the deadline. The writer owns both reservations
    // through actual exit, pipe drain and any subsequent discovery refresh.
    final deadline = Completer<ProjectCreateResult>();
    return Future.any([_runCreation(params, deadline), deadline.future]);
  }

  Future<ProjectCreateResult> _runCreation(
    ProjectCreateParams params,
    Completer<ProjectCreateResult> deadline,
  ) async {
    final repository = params.repository;
    final path = params.destination;
    var outcome = ProjectCreateOutcome.refused;
    ProjectCreateResult failure(String reason, {int? exitCode}) =>
        ProjectCreateResult(
          generation: params.generation,
          outcome: outcome,
          path: clampUtf8(path, maxPathBytes),
          reason: clampUtf8(reason, 16 * 1024),
          gitExitCode: exitCode,
        );

    if (_shuttingDown) return failure('Host is shutting down.');
    if (_creation != null) return failure('Worktree creation is in progress.');
    _creationDone = Completer<void>();
    _creation = (
      request: params,
      members: {
        for (final entry in _shown.entries)
          if (entry.value.result.membership.repository == repository) entry.key,
      },
    );
    Timer? timer;
    try {
      final shown = requireProject(repository, params.generation).project;
      final main = shown.mainCheckout;
      final base = shown.requireBase(params.base);
      _requireRoom(reserved: true);
      final source = await _probe.checkoutAt(
        main.path!,
        repository,
        ProjectRowKind.main,
      );
      if (source.project.membership.checkout != main.handle) _staleProject();
      await _writer.create(
        source: source.directory.realPath,
        base: base.branch!,
        commit: base.commit!,
        branch: params.branch,
        destination: path,
        beforeWrite: () {
          if (_shuttingDown) {
            throw const GitReadFailure('Host is shutting down.');
          }
          requireProject(repository, params.generation);
          _requireUnused(source.project, path);
          outcome = ProjectCreateOutcome.unknown;
          timer = Timer(const Duration(seconds: 60), () {
            deadline.complete(
              failure(
                'Git is still running. Check the project when it finishes.',
              ),
            );
          });
        },
      );
      timer?.cancel();
      if (deadline.isCompleted) return await deadline.future;
      if (_shuttingDown) return failure('Host is shutting down.');

      final created = await _probe.checkoutAt(
        path,
        repository,
        ProjectRowKind.worktree,
      );
      if (_shuttingDown) return failure('Host is shutting down.');
      final project = created.project;
      if (project.membership.branch != params.branch ||
          project.membership.commit != base.commit ||
          project.mainCheckout.handle != main.handle ||
          !project.localBranches.any(
            (entry) =>
                entry.branch == params.branch && entry.commit == base.commit,
          )) {
        throw const GitReadFailure(
          'Could not verify the new branch and checkout. Check again.',
        );
      }
      outcome = ProjectCreateOutcome.createdNotOpened;
      if (_match(created.directory) != null) {
        return failure('The new checkout matches an existing saved folder.');
      }
      if (!_fitsProject(project)) {
        return failure('Git project lists exceed 64 MiB.');
      }
      final saved = _create(created.directory, reserved: true);
      final seq = ++_resolveSeq;
      _latest[saved.id] = seq;
      _publishCheck(saved, seq, project);
      outcome = ProjectCreateOutcome.opened;
      return ProjectCreateResult(
        generation: params.generation,
        outcome: outcome,
        path: path,
        opened: ProjectOpenResult(
          workspace: record(saved),
          existing: false,
          cleanupRevision: ledger.revision,
        ),
      );
    } on RpcException catch (error) {
      return failure(error.message);
    } on GitReadFailure catch (error) {
      return failure(error.reason, exitCode: error.gitExitCode);
    } on Exception catch (error) {
      return failure('Cannot create the worktree: $error');
    } on StateError catch (error) {
      return failure('Cannot start Git: ${error.message}');
    } finally {
      timer?.cancel();
      try {
        if (!_shuttingDown &&
            (outcome == ProjectCreateOutcome.unknown ||
                outcome == ProjectCreateOutcome.createdNotOpened)) {
          await _refreshAfterWrite(repository);
        }
      } finally {
        _creation = null;
        _creationDone!.complete();
        _creationDone = null;
      }
    }
  }

  Future<void> _refreshAfterWrite(String repository) async {
    for (final entry in _shown.entries) {
      if (entry.value.result.membership.repository != repository) continue;
      try {
        await check(entry.key);
      } on RpcException catch (error) {
        log.event('workspace-check-failed', code: error.reason);
      }
      return;
    }
  }

  Future<ProjectCheckResult> check(String id) async {
    final target = requireRow(id);
    final repository = _shown[id]?.result.membership.repository;
    final seq = ++_resolveSeq;
    // Mark all saved members checking before yielding to a launch request.
    await Future.wait([
      _checkSaved(target, seq, queue: false),
      if (repository != null)
        for (final entry in _shown.entries)
          if (entry.key != id &&
              entry.value.result.membership.repository == repository)
            _checkSaved(requireRow(entry.key), seq, queue: true),
    ]);
    return ProjectCheckResult(
      workspace: _settled(id),
      cleanupRevision: ledger.revision,
    );
  }

  /// The first load starts the checks and returns the pending snapshot.
  /// Reading the workbench again must not invalidate running checks.
  List<WorkspaceRecord> startLoadChecks() {
    if (_loadStarted) return records();
    final all = rows();
    _loadStarted = true;
    final seq = ++_resolveSeq;
    for (final r in all) {
      unawaited(_loadCheck(r, seq));
    }
    return [for (final r in all) record(r)];
  }

  Future<void> _loadCheck(WorkspaceRow r, int seq) async {
    try {
      await _checkSaved(r, seq, queue: true, startup: true);
    } on RpcException catch (e) {
      log.event('workspace-check-failed', code: e.reason);
    }
  }

  // --- helpers -------------------------------------------------------------

  static String _newId() => [
    for (var i = 0; i < 16; i++)
      _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ].join();

  /// The folder name; the path itself for a root.
  static String _labelOf(String path) {
    final parts = path.split(RegExp(r'[\\/]')).where((s) => s.isNotEmpty);
    return parts.isEmpty ? path : parts.last;
  }
}
