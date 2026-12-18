import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:host_protocol/host_protocol.dart';
import 'package:path/path.dart' as p;
import 'package:process_containment/process_containment.dart';

import 'git_reader.dart';
import 'workspace_resolver.dart';

final class ProbeResult {
  const ProbeResult({
    required this.membership,
    this.worktrees = const [],
    this.localBranches = const [],
    this.reason,
    this.outputBytes = 0,
  });

  final ProjectMembership membership;
  final List<ProjectListEntry> worktrees;
  final List<ProjectListEntry> localBranches;
  final String? reason;
  final int outputBytes;

  ProjectListEntry get mainCheckout {
    final main = worktrees.first;
    if (!main.main || main.bare || main.reason != null) {
      throw const GitReadFailure(
        'The main checkout is unavailable. Check the project again.',
      );
    }
    return main;
  }

  ProjectListEntry requireBase(String handle) => localBranches.firstWhere(
    (entry) => entry.handle == handle,
    orElse: () => throw RpcException(
      ErrorCode.staleGeneration,
      'Local branch is no longer listed. Check again.',
    ),
  );
}

// One host process serves one connection. Checkout handles must agree across
// sibling probes, but never identify a discovery in a replacement host.
final _random = Random.secure();
String _nonce() =>
    base64Url.encode(List.generate(16, (_) => _random.nextInt(256)));
final _connection = _nonce();

String _handle(String type, String identity) =>
    '$type-$_connection-${base64Url.encode(utf8.encode(identity))}';

/// Returns a complete candidate. The workspace service, not Git, decides
/// whether this check is still current and can publish its membership.
class ProjectProbe {
  ProjectProbe(this._resolver, {GitReader? reader})
    : reader = reader ?? GitReader();
  final WorkspaceResolver _resolver;
  final GitReader reader;

  Future<ProbeResult> check(
    ResolvedDirectory directory, {
    String? savedId,
  }) async {
    ProbeResult standalone([String? reason]) => ProbeResult(
      membership: ProjectMembership(
        group: _handle('folder', directory.id),
        kind: ProjectRowKind.standalone,
      ),
      reason: reason,
    );
    try {
      return await reader.read(directory.realPath, (read) async {
        final top = await read.topLevel(
          () => _noMetadata(read, directory.realPath),
        );
        if (top == null) {
          await _confirm(directory);
          return standalone();
        }
        final root = await _require(top);
        final isRoot = root.id == directory.id;
        if (!isRoot &&
            (!p.isWithin(root.realPath, directory.realPath) ||
                !await _noMetadata(
                  read,
                  directory.realPath,
                  until: root.realPath,
                ))) {
          throw const GitReadFailure(
            'Cannot verify the containing Git checkout. Check nested repository metadata.',
          );
        }
        final common = await _require(await read.commonDirectory());
        final repository = _handle('repo', common.id);
        final listed = <_Checkout>[];
        await read.worktrees(
          (fields) => listed.add(_Checkout.parse(fields, listed.isEmpty)),
        );
        final entries = <ProjectListEntry>[];
        ProjectListEntry? current;
        for (final item in listed) {
          read.ensureActive();
          final result = await _resolver.resolve(item.path, queue: true);
          var target = result is ResolveFound ? result.directory : null;
          // With a separate gitdir (notably initialized submodules) Git lists
          // the common metadata directory as the first worktree. Verify that
          // identity before using the actual main root, never its parent.
          if (entries.isEmpty && !item.bare && target?.id == common.id) {
            final gitDir = await _require(await read.gitDirectory());
            target = gitDir.id == common.id
                ? root
                : await _require(await read.configuredRoot(common.realPath));
          }
          final entry = ProjectListEntry(
            handle: target == null
                ? '$repository-missing-${entries.length}'
                : _handle('checkout', '${common.id}/${target.id}'),
            main: entries.isEmpty,
            bare: item.bare,
            path: target?.realPath ?? item.path,
            branch: item.branch,
            commit: item.commit,
            unborn: item.unborn,
            reason: target == null
                ? 'Worktree folder is unavailable. Check again.'
                : null,
          );
          entries.add(entry);
          if (target?.id == root.id) {
            if (current != null || entry.bare) throw _badList;
            current = entry;
          }
        }
        if (current == null) {
          throw const GitReadFailure(
            'Git did not identify this checkout in its worktree list.',
          );
        }
        final branches = <ProjectListEntry>[];
        final bases = _nonce();
        await read.localBranches((branch, commit) {
          branches.add(
            ProjectListEntry(
              handle: 'base-$bases-${branches.length}',
              branch: branch,
              commit: commit,
            ),
          );
        });
        await _confirm(directory);
        return ProbeResult(
          membership: ProjectMembership(
            group: repository,
            repository: repository,
            checkout: current.handle,
            kind: !isRoot
                ? ProjectRowKind.folder
                : current.main
                ? ProjectRowKind.main
                : ProjectRowKind.worktree,
            relativePath: isRoot
                ? null
                : p
                      .split(
                        p.relative(directory.realPath, from: root.realPath),
                      )
                      .join('/'),
            branch: current.branch,
            commit: current.commit,
            unborn: current.unborn,
          ),
          worktrees: entries,
          localBranches: branches,
          outputBytes: read.outputBytes,
        );
      }, savedId: savedId);
    } on GitReadFailure catch (failure) {
      return standalone(failure.reason);
    } on FormatException {
      return standalone('Unsupported Git output encoding.');
    } on Exception catch (error) {
      return standalone('Cannot check Git: $error');
    } on StateError catch (error) {
      return standalone('Cannot start Git: ${error.message}');
    }
  }

  /// A creation must not follow a replacement directory into another
  /// repository, or mistake a directory inside an existing checkout for a root.
  Future<({ResolvedDirectory directory, ProbeResult project})> checkoutAt(
    String path,
    String repository,
    ProjectRowKind kind,
  ) async {
    final directory = await _require(path);
    if (directory.realPath != path) {
      throw const GitReadFailure('The checkout path changed. Check again.');
    }
    final project = await check(directory);
    if (project.membership.repository != repository ||
        project.membership.kind != kind) {
      throw GitReadFailure(
        project.reason ?? 'The Git checkout changed. Check again.',
      );
    }
    return (directory: directory, project: project);
  }

  Future<ResolvedDirectory> _require(String path) async {
    final result = await _resolver.resolve(path, queue: true);
    if (result is ResolveFound) return result.directory;
    throw GitReadFailure('Cannot verify Git directory: $path');
  }

  Future<void> _confirm(ResolvedDirectory directory) async {
    if ((await _require(directory.realPath)).id != directory.id) {
      throw const GitReadFailure(
        'Folder changed during the Git check. Check again.',
      );
    }
  }
}

/// Git can skip a damaged nested .git and report its parent, and uses the
/// same fatal status for access failures and non-repositories. Listing each
/// ancestor without following links makes an unreadable directory an error,
/// not a false absence (unlike File.exists). Never inspect repository contents.
Future<bool> _noMetadata(GitRead read, String path, {String? until}) async {
  while (until == null || !p.equals(path, until)) {
    read.ensureActive();
    var bareMarkers = 0;
    await for (final child in Directory(path).list(followLinks: false)) {
      read.ensureActive();
      final name = p.basename(child.path);
      if (name == '.git' ||
          (Platform.isWindows && name.toLowerCase() == '.git')) {
        return false;
      }
      if (name == 'HEAD' || name == 'objects' || name == 'refs') {
        if (++bareMarkers == 2) return false;
      }
    }
    final parent = p.dirname(path);
    if (parent == path) return until == null;
    path = parent;
  }
  return true;
}

const _badList = GitReadFailure('Unsupported or damaged Git worktree list.');

class _Checkout {
  _Checkout(this.path, this.bare, this.branch, this.commit, this.unborn);
  final String path;
  final bool bare;
  final String? branch;
  final String? commit;
  final bool unborn;

  factory _Checkout.parse(List<String> fields, bool first) {
    if (!fields.first.startsWith('worktree ')) throw _badList;
    final path = fields.first.substring('worktree '.length);
    if (!p.isAbsolute(path)) throw _badList;
    String? oid;
    String? branch;
    var bare = false;
    var detached = false;
    for (final field in fields.skip(1)) {
      if (field == 'bare' && first && !bare) {
        bare = true;
      } else if (field.startsWith('HEAD ') && oid == null) {
        oid = field.substring('HEAD '.length);
        if (!GitRead.objectId.hasMatch(oid)) throw _badList;
      } else if (field.startsWith('branch refs/heads/') && branch == null) {
        branch = field.substring('branch refs/heads/'.length);
        if (branch.isEmpty) throw _badList;
      } else if (field == 'detached' && !detached) {
        detached = true;
      } else if (field != 'locked' &&
          !field.startsWith('locked ') &&
          field != 'prunable' &&
          !field.startsWith('prunable ')) {
        throw _badList;
      }
    }
    if (bare) {
      if (oid != null || branch != null || detached) throw _badList;
      return _Checkout(p.normalize(path), true, null, null, false);
    }
    if (oid == null || detached == (branch != null)) throw _badList;
    final unborn = oid == '0' * oid.length;
    if (unborn && detached) throw _badList;
    return _Checkout(
      p.normalize(path),
      false,
      branch,
      unborn ? null : oid,
      unborn,
    );
  }
}
