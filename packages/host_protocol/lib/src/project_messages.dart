part of 'messages.dart';

const int maxProjectPageEntries = 128;
const int maxProjectPageBytes = 256 * 1024;
const int maxHiddenPanelsBytes = 16 * 1024;

/// Generation zero is not a checked target. Freshly loaded folders have no
/// generation or membership until the host publishes a check.
int projectGeneration(Json json) {
  final generation = _req<int>(json, 'generation');
  if (generation <= 0) {
    throw RpcException(ErrorCode.invalidParams, 'invalid generation');
  }
  return generation;
}

String _projectString(Json json, String key) {
  final value = _req<String>(json, key);
  if (value.isEmpty) throw RpcException(ErrorCode.invalidParams, 'empty $key');
  return value;
}

int _projectRevision(Json json) {
  final revision = _req<int>(json, 'revision');
  if (revision < 0) {
    throw RpcException(ErrorCode.invalidParams, 'invalid revision');
  }
  return revision;
}

List<String> _savedIds(Json json, String key) {
  final values = _req<List<Object?>>(json, key);
  if (values.isEmpty) return const [];
  if (values.length > 64) {
    throw RpcException(ErrorCode.invalidParams, 'too many IDs in $key');
  }
  final ids = <String>{};
  for (final value in values) {
    if (value is! String || value.isEmpty || !ids.add(value)) {
      throw RpcException(ErrorCode.invalidParams, 'invalid ID in $key');
    }
  }
  return ids.toList(growable: false);
}

List<String> _hiddenPanels(Json json) {
  final ids = _savedIds(json, 'hiddenPanels');
  // Brackets, quotes and separators, plus the escaped contents of each ID.
  var bytes = 1;
  for (final id in ids) {
    bytes += 3 + jsonStringContentBytes(id);
    if (bytes > maxHiddenPanelsBytes) {
      throw RpcException(ErrorCode.invalidParams, 'hiddenPanels too large');
    }
  }
  return ids;
}

class ProjectPreferencesParams {
  const ProjectPreferencesParams(this.revision);
  factory ProjectPreferencesParams.fromJson(Json json) =>
      ProjectPreferencesParams(_projectRevision(json));

  final int revision;
  Json toJson() => {'revision': revision};
}

class ProjectPreferencesResult {
  const ProjectPreferencesResult(this.hiddenPanels, {this.panelWidths});
  factory ProjectPreferencesResult.fromJson(Json json) =>
      ProjectPreferencesResult(
        _hiddenPanels(json),
        panelWidths: PanelWidths._read(json),
      );

  final List<String> hiddenPanels;

  /// The stored side panel widths at the asked revision; null when an older
  /// host sent none.
  final PanelWidths? panelWidths;

  Json toJson() => {
    'hiddenPanels': hiddenPanels,
    'panelWidths': ?panelWidths?.toJson(),
  };
}

/// The Projects sidebar and Sessions panel widths in logical pixels, sent
/// beside the workbench snapshot (ADR 0023). A null side has no stored width.
/// Values are only finite and positive here; the desktop owns the limits.
class PanelWidths {
  const PanelWidths({this.sidebar, this.sessions});

  final double? sidebar;
  final double? sessions;

  static const _keys = {'sidebar', 'sessions'};

  static PanelWidths? _read(Json json) {
    if (!json.containsKey('panelWidths')) return null;
    final value = json['panelWidths'];
    if (value is! Map<String, Object?>) {
      throw RpcException(ErrorCode.invalidParams, 'invalid "panelWidths"');
    }
    for (final key in value.keys) {
      if (!_keys.contains(key)) {
        throw RpcException(ErrorCode.invalidParams, 'invalid "panelWidths"');
      }
    }
    return PanelWidths(
      sidebar: _width(value, 'sidebar'),
      sessions: _width(value, 'sessions'),
    );
  }

  static double? _width(Map<String, Object?> json, String key) {
    if (!json.containsKey(key)) return null;
    final value = json[key];
    if (value is! num || !value.isFinite || value <= 0) {
      throw RpcException(ErrorCode.invalidParams, 'invalid width "$key"');
    }
    return value.toDouble();
  }

  Json toJson() => {'sidebar': ?sidebar, 'sessions': ?sessions};

  @override
  bool operator ==(Object other) =>
      other is PanelWidths &&
      other.sidebar == sidebar &&
      other.sessions == sessions;

  @override
  int get hashCode => Object.hash(sidebar, sessions);

  @override
  String toString() => 'PanelWidths(sidebar: $sidebar, sessions: $sessions)';
}

enum ProjectRowKind { standalone, main, worktree, folder }

/// A standalone check still has a one-member group for project/forget.
/// Only a verified repository member has repository and checkout handles.
class ProjectMembership {
  const ProjectMembership({
    required this.group,
    required this.kind,
    this.repository,
    this.checkout,
    this.relativePath,
    this.branch,
    this.commit,
    this.unborn = false,
  });

  factory ProjectMembership.fromJson(Json json) {
    final kind = _enum(ProjectRowKind.values, json, 'kind');
    final standalone = kind == ProjectRowKind.standalone;
    if (standalone &&
        (json['repository'] != null || json['checkout'] != null)) {
      throw RpcException(ErrorCode.invalidParams, 'standalone has a checkout');
    }
    final unborn = _opt<bool>(json, 'unborn') ?? false;
    return ProjectMembership(
      group: _projectString(json, 'group'),
      kind: kind,
      repository: standalone ? null : _projectString(json, 'repository'),
      checkout: standalone ? null : _projectString(json, 'checkout'),
      relativePath: kind == ProjectRowKind.folder
          ? _projectString(json, 'relativePath')
          : null,
      branch: unborn
          ? _projectString(json, 'branch')
          : _opt<String>(json, 'branch'),
      commit: _opt<String>(json, 'commit'),
      unborn: unborn,
    );
  }

  final String group;
  final ProjectRowKind kind;
  final String? repository;
  final String? checkout;
  final String? relativePath;
  final String? branch;
  final String? commit;
  final bool unborn;

  Json toJson() => {
    'group': group,
    'kind': kind.name,
    'repository': ?repository,
    'checkout': ?checkout,
    'relativePath': ?relativePath,
    'branch': ?branch,
    'commit': ?commit,
    if (unborn) 'unborn': true,
  };
}

class ProjectCheckParams {
  const ProjectCheckParams(this.id);
  factory ProjectCheckParams.fromJson(Json json) =>
      ProjectCheckParams(_projectString(json, 'id'));

  final String id;
  Json toJson() => {'id': id};
}

WorkspaceRecord _checkedWorkspace(Json json) {
  final workspace = WorkspaceRecord.fromJson(_req<Json>(json, 'workspace'));
  if (workspace.generation == null ||
      workspace.availability == Availability.checking) {
    throw RpcException(ErrorCode.invalidParams, 'missing check result');
  }
  return workspace;
}

class ProjectCheckResult {
  const ProjectCheckResult({
    required this.workspace,
    required this.cleanupRevision,
  });
  factory ProjectCheckResult.fromJson(Json json) => ProjectCheckResult(
    workspace: _checkedWorkspace(json),
    cleanupRevision: _req<int>(json, 'cleanupRevision'),
  );

  final WorkspaceRecord workspace;
  final int cleanupRevision;
  Json toJson() => {
    'workspace': workspace.toJson(),
    'cleanupRevision': cleanupRevision,
  };
}

enum ProjectListKind { worktrees, localBranches }

class ProjectListParams {
  const ProjectListParams({
    required this.repository,
    required this.generation,
    required this.kind,
    this.cursor,
  });
  factory ProjectListParams.fromJson(Json json) => ProjectListParams(
    repository: _projectString(json, 'repository'),
    generation: projectGeneration(json),
    kind: _enum(ProjectListKind.values, json, 'kind'),
    cursor: _opt<String>(json, 'cursor'),
  );

  final String repository;
  final int generation;
  final ProjectListKind kind;
  final String? cursor;
  Json toJson() => {
    'repository': repository,
    'generation': generation,
    'kind': kind.name,
    'cursor': ?cursor,
  };
}

/// A worktree or local base. Only worktrees have a path. A bare main is
/// display-only; [savedId] identifies an existing saved checkout, not a child.
class ProjectListEntry {
  const ProjectListEntry({
    required this.handle,
    this.path,
    this.branch,
    this.commit,
    this.main = false,
    this.bare = false,
    this.unborn = false,
    this.savedId,
    this.reason,
  });

  factory ProjectListEntry.fromJson(Json json) {
    final path = _opt<String>(json, 'path');
    final unborn = _opt<bool>(json, 'unborn') ?? false;
    return ProjectListEntry(
      handle: _projectString(json, 'handle'),
      path: path,
      branch: path == null || unborn
          ? _projectString(json, 'branch')
          : _opt<String>(json, 'branch'),
      commit: path == null
          ? _projectString(json, 'commit')
          : _opt<String>(json, 'commit'),
      main: _opt<bool>(json, 'main') ?? false,
      bare: _opt<bool>(json, 'bare') ?? false,
      unborn: unborn,
      savedId: _opt<String>(json, 'savedId'),
      reason: _opt<String>(json, 'reason'),
    );
  }

  final String handle;
  final String? path;
  final String? branch;
  final String? commit;
  final bool main;
  final bool bare;
  final bool unborn;
  final String? savedId;
  final String? reason;
  Json toJson() => {
    'handle': handle,
    'path': ?path,
    'branch': ?branch,
    'commit': ?commit,
    if (main) 'main': true,
    if (bare) 'bare': true,
    if (unborn) 'unborn': true,
    'savedId': ?savedId,
    'reason': ?reason,
  };
}

class ProjectListResult {
  const ProjectListResult({
    required this.generation,
    required this.entries,
    this.nextCursor,
  });

  factory ProjectListResult.fromJson(Json json) {
    _checkBounds(json);
    return ProjectListResult(
      generation: projectGeneration(json),
      entries: [
        for (final entry in _list<Json>(json, 'entries'))
          ProjectListEntry.fromJson(entry),
      ],
      nextCursor: _opt<String>(json, 'nextCursor'),
    );
  }

  static void _checkBounds(Json json) {
    if (_req<List<Object?>>(json, 'entries').length > maxProjectPageEntries ||
        JsonUtf8Encoder().convert(json).length > maxProjectPageBytes) {
      throw RpcException(ErrorCode.invalidParams, 'project page too large');
    }
  }

  final int generation;
  final List<ProjectListEntry> entries;
  final String? nextCursor;
  Json toJson() {
    final json = {
      'generation': generation,
      'entries': [for (final entry in entries) entry.toJson()],
      'nextCursor': ?nextCursor,
    };
    _checkBounds(json);
    return json;
  }
}

class ProjectOpenParams {
  const ProjectOpenParams({required this.handle, required this.generation});
  factory ProjectOpenParams.fromJson(Json json) => ProjectOpenParams(
    handle: _projectString(json, 'handle'),
    generation: projectGeneration(json),
  );

  final String handle;
  final int generation;
  Json toJson() => {'handle': handle, 'generation': generation};
}

/// A discovery open, unlike a picker open, must identify a verified checkout.
class ProjectOpenResult {
  const ProjectOpenResult({
    required this.workspace,
    required this.existing,
    required this.cleanupRevision,
  });
  factory ProjectOpenResult.fromJson(Json json) {
    final workspace = _checkedWorkspace(json);
    final kind = workspace.membership!.kind;
    if (workspace.availability != Availability.available ||
        (kind != ProjectRowKind.main && kind != ProjectRowKind.worktree)) {
      throw RpcException(ErrorCode.invalidParams, 'not a verified checkout');
    }
    return ProjectOpenResult(
      workspace: workspace,
      existing: _req<bool>(json, 'existing'),
      cleanupRevision: _req<int>(json, 'cleanupRevision'),
    );
  }

  final WorkspaceRecord workspace;
  final bool existing;
  final int cleanupRevision;
  Json toJson() => {
    'workspace': workspace.toJson(),
    'existing': existing,
    'cleanupRevision': cleanupRevision,
  };
}

class ProjectPreviewParams {
  const ProjectPreviewParams({
    required this.repository,
    required this.generation,
    required this.branch,
  });

  factory ProjectPreviewParams.fromJson(Json json) => ProjectPreviewParams(
    repository: _projectString(json, 'repository'),
    generation: projectGeneration(json),
    branch: _projectString(json, 'branch'),
  );

  final String repository;
  final int generation;
  final String branch;

  Json toJson() => {
    'repository': repository,
    'generation': generation,
    'branch': branch,
  };
}

class ProjectPreviewResult {
  const ProjectPreviewResult({
    required this.generation,
    required this.destination,
    this.branchError,
    this.destinationError,
  });

  factory ProjectPreviewResult.fromJson(Json json) {
    final branchError = _opt<String>(json, 'branchError');
    final destinationError = _opt<String>(json, 'destinationError');
    return ProjectPreviewResult(
      generation: projectGeneration(json),
      destination: branchError == null && destinationError == null
          ? _projectString(json, 'destination')
          : _req<String>(json, 'destination'),
      branchError: branchError,
      destinationError: destinationError,
    );
  }

  final int generation;
  final String destination;
  final String? branchError;
  final String? destinationError;

  Json toJson() => {
    'generation': generation,
    'destination': destination,
    if (branchError != null) 'branchError': branchError,
    if (destinationError != null) 'destinationError': destinationError,
  };
}

class ProjectCreateParams {
  const ProjectCreateParams({
    required this.repository,
    required this.generation,
    required this.base,
    required this.branch,
    required this.destination,
  });
  factory ProjectCreateParams.fromJson(Json json) => ProjectCreateParams(
    repository: _projectString(json, 'repository'),
    generation: projectGeneration(json),
    base: _projectString(json, 'base'),
    branch: _projectString(json, 'branch'),
    destination: _projectString(json, 'destination'),
  );

  final String repository;
  final int generation;
  final String base;
  final String branch;
  final String destination;
  Json toJson() => {
    'repository': repository,
    'generation': generation,
    'base': base,
    'branch': branch,
    'destination': destination,
  };
}

enum ProjectCreateOutcome { opened, refused, createdNotOpened, unknown }

class ProjectCreateResult {
  const ProjectCreateResult({
    required this.generation,
    required this.outcome,
    required this.path,
    this.opened,
    this.reason,
    this.gitExitCode,
  });
  factory ProjectCreateResult.fromJson(Json json) {
    final outcome = _enum(ProjectCreateOutcome.values, json, 'outcome');
    final success = outcome == ProjectCreateOutcome.opened;
    final exit = _opt<int>(json, 'gitExitCode');
    if (exit != null &&
        (outcome != ProjectCreateOutcome.unknown || exit == 0)) {
      throw RpcException(ErrorCode.invalidParams, 'unexpected Git failure');
    }
    if (!success && json['opened'] != null) {
      throw RpcException(ErrorCode.invalidParams, 'unexpected opened checkout');
    }
    return ProjectCreateResult(
      generation: projectGeneration(json),
      outcome: outcome,
      path: _projectString(json, 'path'),
      opened: success
          ? ProjectOpenResult.fromJson(_req<Json>(json, 'opened'))
          : null,
      reason: success ? null : _projectString(json, 'reason'),
      gitExitCode: exit,
    );
  }

  final int generation;
  final ProjectCreateOutcome outcome;
  final String path;
  final ProjectOpenResult? opened;
  final String? reason;
  // A nonzero Git exit is known even when the filesystem outcome isn't.
  final int? gitExitCode;
  Json toJson() => {
    'generation': generation,
    'outcome': outcome.name,
    'path': path,
    'opened': ?opened?.toJson(),
    'reason': ?reason,
    'gitExitCode': ?gitExitCode,
  };
}

List<String> _groupIds(Json json, String key) {
  final ids = _savedIds(json, key);
  if (ids.isEmpty) throw RpcException(ErrorCode.invalidParams, 'empty $key');
  return ids;
}

class ProjectForgetParams {
  const ProjectForgetParams({
    required this.group,
    required this.generation,
    required this.revision,
    required this.ids,
    required this.acknowledgedUnreadable,
  });
  factory ProjectForgetParams.fromJson(Json json) {
    final ids = _groupIds(json, 'ids');
    final acknowledged = _savedIds(json, 'acknowledgedUnreadable');
    if (!acknowledged.every(ids.contains)) {
      throw RpcException(
        ErrorCode.invalidParams,
        'acknowledgement outside group',
      );
    }
    return ProjectForgetParams(
      group: _projectString(json, 'group'),
      generation: projectGeneration(json),
      revision: _projectRevision(json),
      ids: ids,
      acknowledgedUnreadable: acknowledged,
    );
  }

  final String group;
  final int generation;
  final int revision;
  final List<String> ids;
  final List<String> acknowledgedUnreadable;
  Json toJson() => {
    'group': group,
    'generation': generation,
    'revision': revision,
    'ids': ids,
    'acknowledgedUnreadable': acknowledgedUnreadable,
  };
}

class ProjectForgetResult {
  const ProjectForgetResult({
    required this.generation,
    required this.revision,
    required this.removed,
    required this.selected,
  });
  factory ProjectForgetResult.fromJson(Json json) => ProjectForgetResult(
    generation: projectGeneration(json),
    revision: _projectRevision(json),
    removed: _groupIds(json, 'removed'),
    selected: json.containsKey('selected')
        ? _opt<String>(json, 'selected')
        : throw RpcException(ErrorCode.invalidParams, 'missing selection'),
  );

  final int generation;
  final int revision;
  final List<String> removed;
  final String? selected;
  Json toJson() => {
    'generation': generation,
    'revision': revision,
    'removed': removed,
    'selected': selected,
  };
}
