import 'dart:convert';
import 'dart:io';

import 'package:host_protocol/host_protocol.dart' show maxPathBytes;
import 'package:path/path.dart' as p;

import 'git_reader.dart';

String worktreeDestination(String source, String branch) => p.join(
  p.dirname(source),
  '${p.basename(source)}-wt',
  branch.substring(branch.lastIndexOf('/') + 1),
);

final _invalidRef = RegExp(
  r'[\x00-\x20\x7f~^:?*\\\[]|(^|/)\.|\.lock(/|$)|\.\.|//|@\{',
);
final _reservedLeaf = RegExp(
  r'^(?:con|prn|aux|nul|conin\$|conout\$|(?:com|lpt)[1-9¹²³])(?:\.|$)|[<>"|]',
  caseSensitive: false,
);

// Match ordinary branch syntax without starting a Git process on each edit.
// Git itself must also accept the literal name at confirmation.
String? worktreeBranchError(String branch) {
  if (branch.isEmpty) return 'Enter a new branch name.';
  if (branch.contains(' ')) return "A branch name can't contain spaces.";
  if (branch == 'HEAD' ||
      branch.startsWith('-') ||
      branch.startsWith('/') ||
      branch.endsWith('/') ||
      branch.endsWith('.') ||
      _invalidRef.hasMatch(branch)) {
    return 'Choose a valid local branch name.';
  }
  return null;
}

// Git cannot create a ref underneath another ref, or vice versa.
bool worktreeBranchConflict(String branch, String existing) {
  if (Platform.isWindows || Platform.isMacOS) {
    branch = branch.toLowerCase();
    existing = existing.toLowerCase();
  }
  if (branch.length == existing.length) return branch == existing;
  final (shorter, longer) = branch.length < existing.length
      ? (branch, existing)
      : (existing, branch);
  return longer[shorter.length] == '/' && longer.startsWith(shorter);
}

class GitWorktreeWriter {
  GitWorktreeWriter(this._reader);

  final GitReader _reader;

  Future<String> preview({
    required String source,
    required String branch,
  }) async {
    final reason = worktreeBranchError(branch);
    if (reason != null) throw GitReadFailure(reason);
    if (p.equals(source, p.dirname(source))) {
      throw const GitReadFailure(
        'Cannot create a folder beside the filesystem root.',
      );
    }
    final path = worktreeDestination(source, branch);
    if (utf8.encode(path).length > maxPathBytes) {
      throw const GitReadFailure('The worktree folder path is too long.');
    }
    if (_reservedLeaf.hasMatch(p.basename(path))) {
      throw const GitReadFailure(
        'Choose another name. This folder name is reserved.',
      );
    }
    final parent = p.dirname(path);
    try {
      final kind = await FileSystemEntity.type(parent, followLinks: false);
      if (kind != FileSystemEntityType.notFound &&
          kind != FileSystemEntityType.directory) {
        throw const GitReadFailure(
          'The worktree parent is not a regular folder.',
        );
      }
      final existing = kind == FileSystemEntityType.directory
          ? parent
          : p.dirname(parent);
      if (!p.equals(
        await Directory(existing).resolveSymbolicLinks(),
        existing,
      )) {
        throw const GitReadFailure('The worktree parent is redirected.');
      }
      if (kind == FileSystemEntityType.directory &&
          await FileSystemEntity.type(path, followLinks: false) !=
              FileSystemEntityType.notFound) {
        throw const GitReadFailure(
          'This folder already exists. Change the last part of the branch name; '
          'Kumiko uses it as the folder name.',
        );
      }
    } on FileSystemException catch (error) {
      throw GitReadFailure('Cannot check the worktree folder: $error');
    }
    return path;
  }

  Future<void> create({
    required String source,
    required String base,
    required String commit,
    required String branch,
    required String destination,
    required void Function() beforeWrite,
  }) async {
    final reason = worktreeBranchError(branch);
    if (reason != null) throw GitReadFailure(reason);
    final git = await _reader.installation();
    await _reader.read(source, (read) async {
      await read.checkBranchName(branch);
      String? tip;
      await read.localBranches((name, oid) {
        if (name == base) tip = oid;
        if (worktreeBranchConflict(branch, name)) {
          throw GitReadFailure('$name already exists. Choose a new name.');
        }
      });
      if (tip != commit || await read.localCommit(base) != commit) {
        throw const GitReadFailure('The starting branch changed. Check again.');
      }
    });
    final path = await preview(source: source, branch: branch);
    if (path != destination) {
      throw const GitReadFailure('The worktree folder changed. Check again.');
    }
    beforeWrite();
    await git.addWorktree(source, branch, path, commit);
  }
}
