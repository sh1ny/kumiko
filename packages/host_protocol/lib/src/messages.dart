import 'dart:convert';

import 'package:domain/domain.dart'
    show
        ManagedArgumentConflict,
        ManagedProfileField,
        PermissionLevel,
        ReasoningEffort,
        isValidRuntimeModel,
        maxProfileArgBytes,
        maxProfileArgs,
        maxProfileBytes,
        maxProfileEnv;

/// The profile bounds are owned by `domain` (design D6); the wire parse and
/// the host's validation use the same constants.
export 'package:domain/domain.dart'
    show
        ManagedProfileField,
        PermissionLevel,
        ReasoningEffort,
        maxProfileArgBytes,
        maxProfileArgs,
        maxProfileBytes,
        maxProfileEnv;

part 'codex_messages.dart';
part 'project_messages.dart';

/// Every wire message of the protocol, hand-written, used by both sides
/// (design D5, D8, D10). Parsing failures throw [RpcException] with
/// [ErrorCode.invalidParams].
typedef Json = Map<String, Object?>;

abstract final class Method {
  static const String hello = 'hello';
  static const String channelClose = 'channel/close';
  static const String cleanupState = 'cleanup/state';
  static const String cleanupList = 'cleanup/list';
  static const String cleanupUnits = 'cleanup/units';
  static const String cleanupRetry = 'cleanup/retry';
  static const String cleanupConfirm = 'cleanup/confirm';
  static const String workspaceChanged = 'workspace/changed';
  static const String projectCheck = 'project/check';
  static const String projectList = 'project/list';
  static const String projectOpen = 'project/open';
  static const String projectPreview = 'project/preview';
  static const String projectCreate = 'project/create';
  static const String projectForget = 'project/forget';
  static const String projectPreferences = 'project/preferences';
  static const String workbenchLoad = 'workbench/load';
  static const String workbenchSave = 'workbench/save';
  static const String workspaceOpen = 'workspace/open';
  static const String workspaceList = 'workspace/list';
  static const String testUnitLaunch = 'test/unit.launch';
  static const String testUnitEnd = 'test/unit.end';
  static const String testChannelOpen = 'test/channel.open';
  static const String testChannelStats = 'test/channel.stats';
  static const String testFaultSet = 'test/fault.set';
  static const String testResolveFault = 'test/resolve.fault';
  static const String testResolveRelease = 'test/resolve.release';
  static const String profileList = 'profile/list';
  static const String profileSave = 'profile/save';
  static const String profileRemove = 'profile/remove';
  static const String profileSetDefault = 'profile/setDefault';
  static const String terminalOpen = 'terminal/open';
  static const String terminalAttach = 'terminal/attach';
  static const String terminalResize = 'terminal/resize';
  static const String terminalClose = 'terminal/close';
  static const String terminalRelease = 'terminal/release';
  static const String terminalExited = 'terminal/exited';
  static const String terminalCloseFailed = 'terminal/closeFailed';
  static const String terminalActivity = 'terminal/activity';
  static const String runtimeList = 'runtime/list';
  static const String runtimeSave = 'runtime/save';
  static const String runtimeRemove = 'runtime/remove';
  static const String runtimeSetDefault = 'runtime/setDefault';
  static const String runtimeReset = 'runtime/reset';
  static const String runtimeSetLevel = 'runtime/setLevel';
  static const String agentStart = 'agent/start';
  static const String agentContinue = 'agent/continue';
  static const String agentChildHistory = 'agent/childHistory';
  static const String agentAttach = 'agent/attach';
  static const String agentPrompt = 'agent/prompt';
  static const String agentSteer = 'agent/steer';
  static const String agentQuestionAnswer = 'agent/questionAnswer';
  static const String agentQuestionRequested = 'agent/questionRequested';
  static const String agentQuestionResolved = 'agent/questionResolved';
  static const String agentStop = 'agent/stop';
  static const String testAgentSettingsDeadlineFire =
      'test/agent.settingsDeadline.fire';
  static const String testAgentSettingsDeadlineState =
      'test/agent.settingsDeadline.state';
  static const String agentPermissionReply = 'agent/permissionReply';
  static const String agentClose = 'agent/close';
  static const String agentRelease = 'agent/release';
  static const String agentRecords = 'agent/records';
  static const String agentDraftSave = 'agent/draftSave';
  static const String agentDraftLoad = 'agent/draftLoad';
  static const String agentDraftReset = 'agent/draftReset';
  static const String agentDraftStoreReady = 'agent/draftStoreReady';
  static const String agentState = 'agent/state';
  static const String agentPermissionRequested = 'agent/permissionRequested';
  static const String agentPermissionResolved = 'agent/permissionResolved';
  static const String agentStopResult = 'agent/stopResult';
  static const String agentTurnEnded = 'agent/turnEnded';
  static const String agentExited = 'agent/exited';
  static const String agentCloseFailed = 'agent/closeFailed';
  static const String appQuit = 'app/quit';
  static const String appPreviousExit = 'app/previousExit';
}

abstract final class Capability {
  static const String workbench = 'workbench';
  static const String projectFrame = 'projectFrame';
  static const String testUnits = 'test.units';
  static const String testChannels = 'test.channels';
  static const String testFaults = 'test.faults';
  static const String terminal = 'terminal';
  static const String agent = 'agent';
  static const String codex = 'codex';

  /// New Codex behavior applies only when both peers advertise this capability.
  static const String codexSessionSettings = 'codex-session-settings';
  static const String omp = 'omp';
  static const String ompHistory = 'omp-history';
  static const String agentExtensionsV1 = 'agent-extensions-v1';
  static const String agentStreamOrder = 'agent-stream-order';

  /// Optional normalized tool fields on agent events, the newly mapped Codex
  /// dynamic tool calls and the bounded fixed part of tool events
  /// (agent-transcript-structure D2, D3).
  static const String agentTranscriptV1 = 'agent-transcript-v1';

  /// `app/quit` and `app/previousExit` (app-exit-and-reopen D1, D5).
  static const String lifecycle = 'lifecycle';
}

/// Runtime kinds supported by the host and desktop profile editor.
/// Adding a kind also requires a desktop label and rechecking the
/// `runtime/list` control-message bound, but needs no store migration.
const supportedRuntimeKinds = ['claude-code', 'codex', 'omp'];

/// The capability a method needs; methods not listed need none.
const Map<String, String> methodCapability = {
  Method.workbenchLoad: Capability.projectFrame,
  Method.workbenchSave: Capability.projectFrame,
  Method.workspaceOpen: Capability.projectFrame,
  Method.workspaceList: Capability.projectFrame,
  Method.projectCheck: Capability.projectFrame,
  Method.projectList: Capability.projectFrame,
  Method.projectOpen: Capability.projectFrame,
  Method.projectPreview: Capability.projectFrame,
  Method.projectCreate: Capability.projectFrame,
  Method.projectForget: Capability.projectFrame,
  Method.projectPreferences: Capability.projectFrame,
  Method.testUnitLaunch: Capability.testUnits,
  Method.testUnitEnd: Capability.testUnits,
  Method.testChannelOpen: Capability.testChannels,
  Method.testChannelStats: Capability.testChannels,
  Method.testFaultSet: Capability.testFaults,
  Method.testAgentSettingsDeadlineFire: Capability.testFaults,
  Method.testAgentSettingsDeadlineState: Capability.testFaults,
  Method.testResolveFault: Capability.testFaults,
  Method.testResolveRelease: Capability.testFaults,
  Method.profileList: Capability.terminal,
  Method.profileSave: Capability.terminal,
  Method.profileRemove: Capability.terminal,
  Method.profileSetDefault: Capability.terminal,
  Method.terminalOpen: Capability.terminal,
  Method.terminalAttach: Capability.terminal,
  Method.terminalResize: Capability.terminal,
  Method.terminalClose: Capability.terminal,
  Method.terminalRelease: Capability.terminal,
  Method.terminalActivity: Capability.terminal,
  Method.runtimeList: Capability.agent,
  Method.runtimeSave: Capability.agent,
  Method.runtimeRemove: Capability.agent,
  Method.runtimeSetDefault: Capability.agent,
  Method.runtimeReset: Capability.agent,
  Method.runtimeSetLevel: Capability.agent,
  Method.agentStart: Capability.agent,
  Method.agentContinue: Capability.agent,
  Method.agentChildHistory: Capability.ompHistory,
  Method.agentAttach: Capability.agent,
  Method.agentPrompt: Capability.agent,
  Method.agentSteer: Capability.agentExtensionsV1,
  Method.agentQuestionAnswer: Capability.agentExtensionsV1,
  Method.agentStop: Capability.agent,
  Method.agentPermissionReply: Capability.agent,
  Method.agentClose: Capability.agent,
  Method.agentRelease: Capability.agent,
  Method.agentRecords: Capability.agent,
  Method.agentDraftSave: Capability.agent,
  Method.agentDraftLoad: Capability.agent,
  Method.agentDraftReset: Capability.agent,
  Method.appQuit: Capability.lifecycle,
  Method.appPreviousExit: Capability.lifecycle,
};

/// Error reasons, carried as `error.data.reason`.
abstract final class ErrorCode {
  static const String methodNotAvailable = 'method-not-available';
  static const String protocolError = 'protocol-error';
  static const String invalidParams = 'invalid-params';
  static const String internalError = 'internal-error';
  static const String incompatibleVersion = 'incompatible-version';
  static const String busy = 'busy';
  static const String channelCap = 'channel-cap';
  static const String reconciling = 'reconciling';
  static const String unitCap = 'unit-cap';
  static const String cleanupUnresolved = 'cleanup-unresolved';
  static const String targetUnavailable = 'target-unavailable';
  static const String storeError = 'store-error';
  static const String retryInProgress = 'retry-in-progress';
  static const String outerJobMissing = 'outer-job-missing';
  static const String shuttingDown = 'shutting-down';
  static const String profileLocked = 'profile-locked';
  static const String profileUnavailable = 'profile-unavailable';
  static const String storeMigrationFailed = 'store-migration-failed';
  static const String storeNewer = 'store-newer';
  static const String storeUnreadable = 'store-unreadable';
  static const String layoutInvalid = 'layout-invalid';
  static const String staleRevision = 'stale-revision';
  static const String staleGeneration = 'stale-generation';
  static const String staleRun = 'stale-run';
  static const String resolveTimeout = 'resolve-timeout';
  static const String workspaceCap = 'workspace-cap';
  static const String workspaceInUse = 'workspace-in-use';
  static const String unknownWorkspace = 'unknown-workspace';
  static const String channelLimit = 'channel-limit';
  static const String unknownTerminal = 'unknown-terminal';
  static const String invalidSize = 'invalid-size';
  static const String executableNotFound = 'executable-not-found';
  static const String notExecutable = 'not-executable';
  static const String spawnFailed = 'spawn-failed';
  static const String notAttached = 'not-attached';
  static const String consoleCleanupPending = 'console-cleanup-pending';
  static const String unknownSession = 'unknown-session';
  static const String unknownRequest = 'unknown-request';
  static const String turnRunning = 'turn-running';
  static const String noRuntimeProfile = 'no-runtime-profile';
  static const String readOnlyProfile = 'read-only-profile';
  static const String invalidProfile = 'invalid-profile';
  static const String runtimeArgumentConflict = ManagedArgumentConflict.code;
  static const String builtinBaseReadOnly = 'builtin-base-readonly';
  static const String listTooLarge = 'list-too-large';
  static const String settingsUnqualified = 'settings-unqualified';
  static const String settingsVersionUnsupported =
      'settings-version-unsupported';
  static const String settingsNotApplied = 'settings-not-applied';
  static const String adapterStartFailed = 'adapter-start-failed';
  static const String adapterProtocol = 'adapter-protocol';
  static const String authRequired = 'auth-required';
  static const String resumeUnavailable = 'resume-unavailable';
  static const String workspaceRequired = 'workspace-required';

  /// Draft storage (app-exit-and-reopen design D3, D4, ADR 0014).
  static const String draftTooLarge = 'draft-too-large';
  static const String draftCap = 'draft-cap';
  static const String draftUnavailable = 'draft-unavailable';
  static const String draftStoreInUse = 'draft-store-in-use';

  /// A terminal was opened for a workspace whose directory is unavailable.
  static const String workspaceUnavailable = 'workspace-unavailable';

  /// The JSON-RPC numeric code for [reason].
  static int numeric(String reason) => switch (reason) {
    protocolError => -32600,
    methodNotAvailable => -32601,
    invalidParams => -32602,
    internalError => -32603,
    _ => -32000,
  };
}

/// A JSON-RPC error with a protocol reason and optional structured data (for
/// example the paths of an unreadable store).
class RpcException implements Exception {
  RpcException(this.reason, [this.message = '', this.data = const {}]);

  factory RpcException.fromJson(Json json) {
    final data = json['data'];
    final extra = data is Map<String, Object?>
        ? data
        : const <String, Object?>{};
    return RpcException(
      extra['reason'] is String
          ? extra['reason']! as String
          : ErrorCode.internalError,
      json['message'] is String ? json['message']! as String : '',
      {...extra}..remove('reason'),
    );
  }

  final String reason;
  final String message;
  final Json data;

  Json toJson() => {
    'code': ErrorCode.numeric(reason),
    'message': message,
    'data': {...data, 'reason': reason},
  };

  @override
  String toString() => 'RpcException($reason): $message';
}

T _req<T>(Json json, String key) {
  final value = json[key];
  if (value is T) return value;
  throw RpcException(ErrorCode.invalidParams, 'missing or invalid "$key"');
}

T? _opt<T>(Json json, String key) {
  final Object? value = json[key];
  if (value == null) return null;
  if (value is T) return value as T;
  throw RpcException(ErrorCode.invalidParams, 'invalid "$key"');
}

List<T> _list<T>(Json json, String key) => [
  for (final e in _req<List<Object?>>(json, key))
    if (e is T)
      e
    else
      throw RpcException(ErrorCode.invalidParams, 'invalid "$key" element'),
];

int _limit(Json json, int max) {
  final limit = _opt<int>(json, 'limit') ?? max;
  if (limit < 1 || limit > max) {
    throw RpcException(ErrorCode.invalidParams, 'limit must be 1..$max');
  }
  return limit;
}

T _enum<T extends Enum>(List<T> values, Json json, String key) {
  final name = _req<String>(json, key);
  for (final v in values) {
    if (v.name == name) return v;
  }
  throw RpcException(ErrorCode.invalidParams, 'unknown $key "$name"');
}

// --- hello ---------------------------------------------------------------

/// Both bundled peers require the managed runtime settings wire format.
const VersionRange protocolVersions = VersionRange(5, 5);

class VersionRange {
  const VersionRange(this.min, this.max);

  factory VersionRange.fromJson(Json json) {
    final range = VersionRange(_req<int>(json, 'min'), _req<int>(json, 'max'));
    if (range.min > range.max) {
      throw RpcException(ErrorCode.invalidParams, 'empty version range');
    }
    return range;
  }

  final int min;
  final int max;

  bool contains(int version) => version >= min && version <= max;

  /// The highest version in both ranges, or null when they do not overlap.
  int? highestCommon(VersionRange other) {
    final high = max < other.max ? max : other.max;
    final low = min > other.min ? min : other.min;
    return high >= low ? high : null;
  }

  Json toJson() => {'min': min, 'max': max};

  @override
  String toString() => '$min..$max';
}

class PriorHost {
  const PriorHost(this.instanceId, {required this.jobTerminated});

  factory PriorHost.fromJson(Json json) => PriorHost(
    _req<String>(json, 'instanceId'),
    jobTerminated: _req<bool>(json, 'jobTerminated'),
  );

  final String instanceId;
  final bool jobTerminated;

  Json toJson() => {'instanceId': instanceId, 'jobTerminated': jobTerminated};
}

class HelloParams {
  HelloParams({
    required this.versions,
    required this.capabilities,
    this.priorHost,
    this.desktopPid,
    this.desktopStartTime,
    this.outerJobHeld,
  });

  factory HelloParams.fromJson(Json json) {
    final prior = _opt<Json>(json, 'priorHost');
    return HelloParams(
      versions: VersionRange.fromJson(_req<Json>(json, 'versions')),
      capabilities: _list<String>(json, 'capabilities').toSet(),
      priorHost: prior == null ? null : PriorHost.fromJson(prior),
      desktopPid: _opt<int>(json, 'desktopPid'),
      desktopStartTime: _opt<int>(json, 'desktopStartTime'),
      outerJobHeld: _opt<bool>(json, 'outerJobHeld'),
    );
  }

  final VersionRange versions;
  final Set<String> capabilities;
  final PriorHost? priorHost;

  /// The desktop's pid and OS start time (`processStartTime`), recorded with
  /// every ledger entry so a later host can tell whether the desktop that
  /// held the Windows job still runs (design D8 b). Optional on the wire.
  final int? desktopPid;
  final int? desktopStartTime;

  /// Windows: the desktop attests it holds the host in its kill-on-close
  /// outer job. Absent or false makes the host refuse launches.
  final bool? outerJobHeld;

  Json toJson() => {
    'versions': versions.toJson(),
    'capabilities': capabilities.toList()..sort(),
    if (priorHost != null) 'priorHost': priorHost!.toJson(),
    if (desktopPid != null) 'desktopPid': desktopPid,
    if (desktopStartTime != null) 'desktopStartTime': desktopStartTime,
    if (outerJobHeld != null) 'outerJobHeld': outerJobHeld,
  };
}

enum HostState {
  reconciling,
  ready;

  static HostState fromJson(Json json, String key) => _enum(values, json, key);
}

/// What the host adds to a hello answer beyond the negotiation.
class HelloInfo {
  const HelloInfo({
    required this.instanceId,
    this.hostVersion = '',
    this.state = HostState.ready,
  });

  const HelloInfo.ready(String instanceId)
    : this(instanceId: instanceId, state: HostState.ready);

  final String instanceId;
  final String hostVersion;
  final HostState state;
}

class Negotiated {
  const Negotiated(this.version, this.capabilities);
  final int version;
  final Set<String> capabilities;
}

/// The session parameters, or null when the ranges do not overlap.
Negotiated? negotiate(
  VersionRange localVersions,
  Set<String> localCapabilities,
  HelloParams remote,
) {
  final version = localVersions.highestCommon(remote.versions);
  if (version == null) return null;
  return Negotiated(
    version,
    localCapabilities.intersection(remote.capabilities),
  );
}

class HelloResult {
  const HelloResult({
    required this.version,
    required this.capabilities,
    required this.instanceId,
    required this.hostVersion,
    required this.state,
  });

  factory HelloResult.fromJson(Json json) => HelloResult(
    version: _req<int>(json, 'version'),
    capabilities: _list<String>(json, 'capabilities').toSet(),
    instanceId: _req<String>(json, 'instanceId'),
    hostVersion: _req<String>(json, 'hostVersion'),
    state: HostState.fromJson(json, 'state'),
  );

  final int version;
  final Set<String> capabilities;
  final String instanceId;
  final String hostVersion;
  final HostState state;

  Json toJson() => {
    'version': version,
    'capabilities': capabilities.toList()..sort(),
    'instanceId': instanceId,
    'hostVersion': hostVersion,
    'state': state.name,
  };
}

RpcException incompatibleVersions(
  VersionRange requester,
  VersionRange responder,
) => RpcException(
  ErrorCode.incompatibleVersion,
  'incompatible protocol versions: desktop $requester, host $responder',
  {'requester': requester.toJson(), 'responder': responder.toJson()},
);

// --- channel/close -------------------------------------------------------

class ChannelCloseParams {
  const ChannelCloseParams(this.channel);
  factory ChannelCloseParams.fromJson(Json json) =>
      ChannelCloseParams(_req<int>(json, 'channel'));
  final int channel;
  Json toJson() => {'channel': channel};
}

// --- cleanup/* -----------------------------------------------------------

const int maxListWorkspaces = 25;
const int maxUnitsPerWorkspaceInList = 10;
const int maxUnitsPage = 100;
const int maxReasonBytes = 256;
const int maxPathBytes = 4096;

/// Unreadable surfaces in one load answer: the 64 workspaces plus Scratch.
const int maxUnreadableSurfaces = 65;

/// [value] cut to at most [maxBytes] of UTF-8, on a character boundary.
String clampUtf8(String value, int maxBytes) {
  final bytes = utf8.encode(value);
  if (bytes.length <= maxBytes) return value;
  var end = maxBytes;
  while (end > 0 && (bytes[end] & 0xC0) == 0x80) {
    end--;
  }
  return utf8.decode(bytes.sublist(0, end));
}

/// UTF-8 bytes [rune] takes inside an encoded JSON string, escapes counted.
int _jsonRuneBytes(int rune) {
  if (rune == 34 ||
      rune == 92 ||
      rune == 8 ||
      rune == 9 ||
      rune == 10 ||
      rune == 12 ||
      rune == 13) {
    return 2;
  }
  if (rune < 32 || (rune >= 0xd800 && rune <= 0xdfff)) return 6;
  return rune < 0x80
      ? 1
      : rune < 0x800
      ? 2
      : rune < 0x10000
      ? 3
      : 4;
}

/// Bytes of [value] as encoded JSON string contents (excluding quotes), with
/// UTF-8 and escaping counted: the measure of the draft bounds.
int jsonStringContentBytes(String value) {
  var bytes = 0;
  for (final rune in value.runes) {
    bytes += _jsonRuneBytes(rune);
  }
  return bytes;
}

/// Prefix bounded by encoded JSON string contents (excluding quotes), counting
/// escapes and preserving code point boundaries in one pass.
String clampJsonString(String value, int maxEncodedBytes) {
  var bytes = 0;
  var end = 0;
  for (final rune in value.runes) {
    final cost = _jsonRuneBytes(rune);
    if (bytes + cost > maxEncodedBytes) break;
    bytes += cost;
    end += rune > 0xffff ? 2 : 1;
  }
  return end == value.length ? value : value.substring(0, end);
}

/// Position in a cleanup listing, keyed by `(target_identity, containment_id)`.
class CleanupCursor {
  const CleanupCursor(this.targetIdentity, this.containmentId);

  factory CleanupCursor.decode(String encoded) {
    try {
      final parts = jsonDecode(utf8.decode(base64Url.decode(encoded)));
      if (parts is List<Object?> &&
          parts.length == 2 &&
          parts[0] is String &&
          parts[1] is String) {
        return CleanupCursor(parts[0]! as String, parts[1]! as String);
      }
    } on FormatException {
      // fall through
    }
    throw RpcException(ErrorCode.invalidParams, 'invalid cursor');
  }

  final String targetIdentity;
  final String containmentId;

  String encode() => base64Url.encode(
    utf8.encode(jsonEncode([targetIdentity, containmentId])),
  );
}

class CleanupState {
  const CleanupState({
    required this.reconciling,
    required this.revision,
    required this.unresolvedWorkspaces,
    required this.unresolvedUnits,
  });

  factory CleanupState.fromJson(Json json) => CleanupState(
    reconciling: _req<bool>(json, 'reconciling'),
    revision: _req<int>(json, 'revision'),
    unresolvedWorkspaces: _req<int>(json, 'unresolvedWorkspaces'),
    unresolvedUnits: _req<int>(json, 'unresolvedUnits'),
  );

  final bool reconciling;
  final int revision;
  final int unresolvedWorkspaces;
  final int unresolvedUnits;

  Json toJson() => {
    'reconciling': reconciling,
    'revision': revision,
    'unresolvedWorkspaces': unresolvedWorkspaces,
    'unresolvedUnits': unresolvedUnits,
  };
}

class CleanupUnit {
  const CleanupUnit({
    required this.containmentId,
    required this.kind,
    this.reason,
    this.pid,
  });

  factory CleanupUnit.fromJson(Json json) => CleanupUnit(
    containmentId: _req<String>(json, 'containmentId'),
    kind: _req<String>(json, 'kind'),
    reason: _opt<String>(json, 'reason'),
    pid: _opt<int>(json, 'pid'),
  );

  final String containmentId;
  final String kind;
  final String? reason;
  final int? pid;

  Json toJson() => {
    'containmentId': containmentId,
    'kind': kind,
    if (reason != null) 'reason': clampUtf8(reason!, maxReasonBytes),
    if (pid != null) 'pid': pid,
  };
}

class CleanupWorkspace {
  CleanupWorkspace({
    required this.targetIdentity,
    required this.targetPath,
    required this.unitCount,
    required this.units,
  }) : assert(units.length <= maxUnitsPerWorkspaceInList);

  factory CleanupWorkspace.fromJson(Json json) => CleanupWorkspace(
    targetIdentity: _req<String>(json, 'targetIdentity'),
    targetPath: _req<String>(json, 'targetPath'),
    unitCount: _req<int>(json, 'unitCount'),
    units: [
      for (final u in _list<Json>(json, 'units')) CleanupUnit.fromJson(u),
    ],
  );

  final String targetIdentity;
  final String targetPath;
  final int unitCount;
  final List<CleanupUnit> units;

  Json toJson() => {
    'targetIdentity': targetIdentity,
    'targetPath': clampUtf8(targetPath, maxPathBytes),
    'unitCount': unitCount,
    'units': [for (final u in units) u.toJson()],
  };
}

class CleanupListParams {
  const CleanupListParams({
    this.cursor,
    this.limit = maxListWorkspaces,
    this.revision,
    this.workspace,
  });

  factory CleanupListParams.fromJson(Json json) => CleanupListParams(
    cursor: _opt<String>(json, 'cursor'),
    limit: _limit(json, maxListWorkspaces),
    revision: _opt<int>(json, 'revision'),
    workspace: _opt<String>(json, 'workspace'),
  );

  final String? cursor;
  final int limit;

  /// The revision the caller last saw; a different current one marks the page
  /// stale.
  final int? revision;

  /// A workspace id (not a `target_identity`): list only that workspace's
  /// cleanup group. Absent lists every group.
  final String? workspace;

  Json toJson() => {
    if (cursor != null) 'cursor': cursor,
    'limit': limit,
    if (revision != null) 'revision': revision,
    if (workspace != null) 'workspace': workspace,
  };
}

class CleanupListResult {
  const CleanupListResult({
    required this.revision,
    required this.stale,
    required this.workspaces,
    this.nextCursor,
  });

  factory CleanupListResult.fromJson(Json json) => CleanupListResult(
    revision: _req<int>(json, 'revision'),
    stale: _req<bool>(json, 'stale'),
    workspaces: [
      for (final w in _list<Json>(json, 'workspaces'))
        CleanupWorkspace.fromJson(w),
    ],
    nextCursor: _opt<String>(json, 'nextCursor'),
  );

  final int revision;
  final bool stale;
  final List<CleanupWorkspace> workspaces;
  final String? nextCursor;

  Json toJson() => {
    'revision': revision,
    'stale': stale,
    'workspaces': [for (final w in workspaces) w.toJson()],
    if (nextCursor != null) 'nextCursor': nextCursor,
  };
}

class CleanupUnitsParams {
  const CleanupUnitsParams({
    required this.workspace,
    this.cursor,
    this.limit = maxUnitsPage,
    this.revision,
  });

  factory CleanupUnitsParams.fromJson(Json json) => CleanupUnitsParams(
    workspace: _req<String>(json, 'workspace'),
    cursor: _opt<String>(json, 'cursor'),
    limit: _limit(json, maxUnitsPage),
    revision: _opt<int>(json, 'revision'),
  );

  /// The workspace's `target_identity`.
  final String workspace;
  final String? cursor;
  final int limit;
  final int? revision;

  Json toJson() => {
    'workspace': workspace,
    if (cursor != null) 'cursor': cursor,
    'limit': limit,
    if (revision != null) 'revision': revision,
  };
}

class CleanupUnitsResult {
  const CleanupUnitsResult({
    required this.revision,
    required this.stale,
    required this.units,
    this.nextCursor,
  });

  factory CleanupUnitsResult.fromJson(Json json) => CleanupUnitsResult(
    revision: _req<int>(json, 'revision'),
    stale: _req<bool>(json, 'stale'),
    units: [
      for (final u in _list<Json>(json, 'units')) CleanupUnit.fromJson(u),
    ],
    nextCursor: _opt<String>(json, 'nextCursor'),
  );

  final int revision;
  final bool stale;
  final List<CleanupUnit> units;
  final String? nextCursor;

  Json toJson() => {
    'revision': revision,
    'stale': stale,
    'units': [for (final u in units) u.toJson()],
    if (nextCursor != null) 'nextCursor': nextCursor,
  };
}

/// Params of `cleanup/retry` and `cleanup/confirm`: they act on every unit of
/// the workspace, whatever was paged.
class CleanupActionParams {
  const CleanupActionParams(this.workspace);
  factory CleanupActionParams.fromJson(Json json) =>
      CleanupActionParams(_req<String>(json, 'workspace'));
  final String workspace;
  Json toJson() => {'workspace': workspace};
}

class CleanupActionResult {
  const CleanupActionResult({
    required this.resolvedUnits,
    required this.unresolvedUnits,
  });

  factory CleanupActionResult.fromJson(Json json) => CleanupActionResult(
    resolvedUnits: _req<int>(json, 'resolvedUnits'),
    unresolvedUnits: _req<int>(json, 'unresolvedUnits'),
  );

  final int resolvedUnits;
  final int unresolvedUnits;

  Json toJson() => {
    'resolvedUnits': resolvedUnits,
    'unresolvedUnits': unresolvedUnits,
  };
}

// --- workbench/* and workspace/* -----------------------------------------

/// A `stale-revision` error carrying the stored layout revision.
RpcException staleRevision(int storedRevision, [String message = '']) =>
    RpcException(ErrorCode.staleRevision, message, {
      'storedRevision': storedRevision,
    });

/// The `storedRevision` of a `stale-revision` error, or null when absent.
int? storedRevisionOf(RpcException e) {
  final v = e.data['storedRevision'];
  return v is int ? v : null;
}

enum Availability {
  checking,
  available,
  unavailable;

  static Availability fromJson(Json json, String key) =>
      _enum(values, json, key);
}

class WorkspaceCleanup {
  const WorkspaceCleanup({required this.groups});

  factory WorkspaceCleanup.fromJson(Json json) =>
      WorkspaceCleanup(groups: _req<int>(json, 'groups'));

  /// Unresolved cleanup groups attributed to the workspace.
  final int groups;

  Json toJson() => {'groups': groups};
}

class WorkspaceRecord {
  const WorkspaceRecord({
    required this.id,
    required this.path,
    required this.label,
    required this.identity,
    required this.availability,
    required this.seq,
    required this.cleanup,
    this.reason,
    this.generation,
    this.membership,
  }) : assert((generation == null) == (membership == null)),
       assert(generation == null || generation > 0);

  factory WorkspaceRecord.fromJson(Json json) {
    final checked =
        json.containsKey('generation') || json.containsKey('membership');
    return WorkspaceRecord(
      id: _req<String>(json, 'id'),
      path: _req<String>(json, 'path'),
      label: _req<String>(json, 'label'),
      identity: _req<String>(json, 'identity'),
      availability: Availability.fromJson(json, 'availability'),
      reason: _opt<String>(json, 'reason'),
      seq: _req<int>(json, 'seq'),
      cleanup: WorkspaceCleanup.fromJson(_req<Json>(json, 'cleanup')),
      generation: checked ? projectGeneration(json) : null,
      membership: checked
          ? ProjectMembership.fromJson(_req<Json>(json, 'membership'))
          : null,
    );
  }

  final String id;
  final String path;
  final String label;
  final String identity;
  final Availability availability;

  /// Why the workspace is unavailable (a reason code or short text).
  final String? reason;

  /// Per-workspace sequence: a later `seq` supersedes an earlier one.
  final int seq;
  final WorkspaceCleanup cleanup;

  /// Absent together until checked. Unlike [seq], this generation is shared
  /// by all members and discoveries of a checked project.
  final int? generation;
  final ProjectMembership? membership;

  Json toJson() => {
    'id': id,
    'path': clampUtf8(path, maxPathBytes),
    'label': label,
    'identity': identity,
    'availability': availability.name,
    if (reason != null) 'reason': clampUtf8(reason!, maxReasonBytes),
    'seq': seq,
    'cleanup': cleanup.toJson(),
    'generation': ?generation,
    'membership': ?membership?.toJson(),
  };
}

/// A stored surface the host did not load, and why (ADR 0021 decision 6).
class UnreadableSurface {
  const UnreadableSurface({required this.workspace, required this.reason});

  factory UnreadableSurface.fromJson(Json json) => UnreadableSurface(
    workspace: _opt<String>(json, 'workspace'),
    reason: _req<String>(json, 'reason'),
  );

  /// The workspace of the surface; null for Scratch.
  final String? workspace;
  final String reason;

  Json toJson() => {
    'workspace': workspace,
    'reason': clampUtf8(reason, maxReasonBytes),
  };
}

/// Read panel preferences separately at this answer's revision.
class WorkbenchLoadResult {
  WorkbenchLoadResult({
    required this.workbench,
    required this.revision,
    required this.workspaces,
    required this.cleanupRevision,
    this.unreadable = const [],
    this.upgradeNotice,
  }) : assert(unreadable.length <= maxUnreadableSurfaces);

  factory WorkbenchLoadResult.fromJson(Json json) {
    final unreadable = _list<Json>(json, 'unreadable');
    if (unreadable.length > maxUnreadableSurfaces) {
      throw RpcException(
        ErrorCode.invalidParams,
        'at most $maxUnreadableSurfaces unreadable surfaces',
      );
    }
    return WorkbenchLoadResult(
      workbench: _req<Json>(json, 'workbench'),
      unreadable: [for (final u in unreadable) UnreadableSurface.fromJson(u)],
      upgradeNotice: _opt<Json>(json, 'upgradeNotice'),
      revision: _req<int>(json, 'revision'),
      workspaces: [
        for (final w in _list<Json>(json, 'workspaces'))
          WorkspaceRecord.fromJson(w),
      ],
      cleanupRevision: _req<int>(json, 'cleanupRevision'),
    );
  }

  /// The readable surfaces and the window state, opaque to the protocol:
  /// `{selected, sidebarCollapsed, surfaces: [{workspace, layout}]}`.
  final Json workbench;

  /// Stored surfaces that were not loaded, kept in the store.
  final List<UnreadableSurface> unreadable;

  /// The notice of the store upgrade, shown until it is dismissed.
  final Json? upgradeNotice;
  final int revision;
  final List<WorkspaceRecord> workspaces;
  final int cleanupRevision;

  Json toJson() => {
    'workbench': workbench,
    'unreadable': [for (final u in unreadable) u.toJson()],
    'upgradeNotice': ?upgradeNotice,
    'revision': revision,
    'workspaces': [for (final w in workspaces) w.toJson()],
    'cleanupRevision': cleanupRevision,
  };
}

/// The whole workbench and its panel preferences under one revision.
class WorkbenchSaveParams {
  const WorkbenchSaveParams({
    required this.workbench,
    required this.revision,
    this.dismissNotice = false,
    this.hiddenPanels = const [],
    this.panelWidths,
  });

  factory WorkbenchSaveParams.fromJson(Json json) => WorkbenchSaveParams(
    workbench: _req<Json>(json, 'workbench'),
    revision: _req<int>(json, 'revision'),
    dismissNotice: _opt<bool>(json, 'dismissNotice') ?? false,
    hiddenPanels: json.containsKey('hiddenPanels')
        ? _hiddenPanels(json)
        : const [],
    panelWidths: PanelWidths._read(json),
  );

  /// Every surface with a tab and the window state, as in
  /// [WorkbenchLoadResult.workbench].
  final Json workbench;

  /// The revision the caller last saw; a different stored one is rejected as
  /// `stale-revision`.
  final int revision;

  /// The user closed the upgrade notice: the save clears it.
  final bool dismissNotice;

  /// Saved workspace IDs, independently budgeted from [workbench].
  final List<String> hiddenPanels;

  /// The side panel widths, saved at this save's revision; null leaves the
  /// stored widths as they are.
  ///
  /// Stored panel widths are checked only as finite positive numbers; the
  /// limits are presentation and may change without a store or protocol
  /// change.
  final PanelWidths? panelWidths;

  Json toJson() => {
    'workbench': workbench,
    'revision': revision,
    'dismissNotice': dismissNotice,
    'hiddenPanels': hiddenPanels,
    'panelWidths': ?panelWidths?.toJson(),
  };
}

class WorkbenchSaveResult {
  const WorkbenchSaveResult(this.revision);
  factory WorkbenchSaveResult.fromJson(Json json) =>
      WorkbenchSaveResult(_req<int>(json, 'revision'));
  final int revision;
  Json toJson() => {'revision': revision};
}

class WorkspaceOpenParams {
  const WorkspaceOpenParams(this.path);

  factory WorkspaceOpenParams.fromJson(Json json) {
    final path = _req<String>(json, 'path');
    if (utf8.encode(path).length > maxPathBytes) {
      throw RpcException(
        ErrorCode.invalidParams,
        'path exceeds $maxPathBytes bytes',
      );
    }
    return WorkspaceOpenParams(path);
  }

  final String path;
  Json toJson() => {'path': path};
}

class WorkspaceOpenResult {
  const WorkspaceOpenResult({
    required this.workspace,
    required this.existing,
    required this.cleanupRevision,
  });

  factory WorkspaceOpenResult.fromJson(Json json) => WorkspaceOpenResult(
    workspace: WorkspaceRecord.fromJson(_req<Json>(json, 'workspace')),
    existing: _req<bool>(json, 'existing'),
    cleanupRevision: _req<int>(json, 'cleanupRevision'),
  );

  final WorkspaceRecord workspace;

  /// True when the path was already a known workspace.
  final bool existing;
  final int cleanupRevision;

  Json toJson() => {
    'workspace': workspace.toJson(),
    'existing': existing,
    'cleanupRevision': cleanupRevision,
  };
}

class WorkspaceListResult {
  const WorkspaceListResult({
    required this.workspaces,
    required this.cleanupRevision,
  });

  factory WorkspaceListResult.fromJson(Json json) => WorkspaceListResult(
    workspaces: [
      for (final w in _list<Json>(json, 'workspaces'))
        WorkspaceRecord.fromJson(w),
    ],
    cleanupRevision: _req<int>(json, 'cleanupRevision'),
  );

  final List<WorkspaceRecord> workspaces;
  final int cleanupRevision;

  Json toJson() => {
    'workspaces': [for (final w in workspaces) w.toJson()],
    'cleanupRevision': cleanupRevision,
  };
}

/// Params of the `workspace/changed` notification.
class WorkspaceChanged {
  const WorkspaceChanged({
    required this.workspace,
    required this.cleanupRevision,
  });

  factory WorkspaceChanged.fromJson(Json json) => WorkspaceChanged(
    workspace: WorkspaceRecord.fromJson(_req<Json>(json, 'workspace')),
    cleanupRevision: _req<int>(json, 'cleanupRevision'),
  );

  final WorkspaceRecord workspace;
  final int cleanupRevision;

  Json toJson() => {
    'workspace': workspace.toJson(),
    'cleanupRevision': cleanupRevision,
  };
}

// --- profile/* and terminal/* --------------------------------------------

const int maxTerminalCols = 1000;
const int maxTerminalRows = 500;

/// `spawn-failed`: the PTY setup or exec failed at [stage] with the operating
/// system error [osError].
RpcException spawnFailed(String stage, int osError, [String message = '']) =>
    RpcException(ErrorCode.spawnFailed, message, {
      'stage': stage,
      'osError': osError,
    });

/// `executable-not-found`: [executable] does not exist ([osError] is the OS
/// code when known).
RpcException executableNotFound(
  String executable, {
  int? osError,
  String message = '',
}) => RpcException(ErrorCode.executableNotFound, message, {
  'executable': executable,
  'osError': ?osError,
});

/// A launch description: separate arguments, never a command string. Built-in
/// profiles have an id starting `builtin:` (design D6).
class ShellProfile {
  const ShellProfile({
    required this.id,
    required this.name,
    required this.executable,
    this.args = const [],
    this.cwd,
    this.env = const {},
  });

  factory ShellProfile.fromJson(Json json) {
    final args = _opt<List<Object?>>(json, 'args') == null
        ? const <String>[]
        : _list<String>(json, 'args');
    if (args.length > maxProfileArgs) {
      throw RpcException(
        ErrorCode.invalidParams,
        'at most $maxProfileArgs arguments',
      );
    }
    for (final a in args) {
      if (utf8.encode(a).length > maxProfileArgBytes) {
        throw RpcException(
          ErrorCode.invalidParams,
          'an argument exceeds $maxProfileArgBytes bytes',
        );
      }
    }
    final rawEnv = _opt<Json>(json, 'env') ?? const <String, Object?>{};
    if (rawEnv.length > maxProfileEnv) {
      throw RpcException(
        ErrorCode.invalidParams,
        'at most $maxProfileEnv environment entries',
      );
    }
    final env = <String, String>{
      for (final e in rawEnv.entries)
        e.key: e.value is String
            ? e.value! as String
            : throw RpcException(
                ErrorCode.invalidParams,
                'environment value of "${e.key}" is not a string',
              ),
    };
    final profile = ShellProfile(
      id: _req<String>(json, 'id'),
      name: _req<String>(json, 'name'),
      executable: _req<String>(json, 'executable'),
      args: args,
      cwd: _opt<String>(json, 'cwd'),
      env: env,
    );
    if (utf8.encode(jsonEncode(profile.toJson())).length > maxProfileBytes) {
      throw RpcException(
        ErrorCode.invalidParams,
        'profile exceeds $maxProfileBytes bytes',
      );
    }
    return profile;
  }

  final String id;
  final String name;
  final String executable;
  final List<String> args;
  final String? cwd;
  final Map<String, String> env;

  bool get isBuiltin => id.startsWith('builtin:');

  Json toJson() => {
    'id': id,
    'name': name,
    'executable': executable,
    'args': args,
    if (cwd != null) 'cwd': cwd,
    'env': env,
  };
}

/// `profile/list` result: every available profile, the default's id, and
/// whether that default is available. A default naming a missing profile is
/// reported with [defaultAvailable] false, never replaced.
class ProfileListResult {
  const ProfileListResult({
    required this.profiles,
    required this.defaultAvailable,
    this.defaultId,
  });

  factory ProfileListResult.fromJson(Json json) => ProfileListResult(
    profiles: [
      for (final p in _list<Json>(json, 'profiles')) ShellProfile.fromJson(p),
    ],
    defaultId: _opt<String>(json, 'defaultId'),
    defaultAvailable: _req<bool>(json, 'defaultAvailable'),
  );

  final List<ShellProfile> profiles;
  final String? defaultId;
  final bool defaultAvailable;

  Json toJson() => {
    'profiles': [for (final p in profiles) p.toJson()],
    if (defaultId != null) 'defaultId': defaultId,
    'defaultAvailable': defaultAvailable,
  };
}

class ProfileSaveParams {
  const ProfileSaveParams(this.profile);
  factory ProfileSaveParams.fromJson(Json json) =>
      ProfileSaveParams(ShellProfile.fromJson(_req<Json>(json, 'profile')));
  final ShellProfile profile;
  Json toJson() => {'profile': profile.toJson()};
}

class ProfileSaveResult {
  const ProfileSaveResult(this.profile);
  factory ProfileSaveResult.fromJson(Json json) =>
      ProfileSaveResult(ShellProfile.fromJson(_req<Json>(json, 'profile')));
  final ShellProfile profile;
  Json toJson() => {'profile': profile.toJson()};
}

class ProfileRemoveParams {
  const ProfileRemoveParams(this.id);
  factory ProfileRemoveParams.fromJson(Json json) =>
      ProfileRemoveParams(_req<String>(json, 'id'));
  final String id;
  Json toJson() => {'id': id};
}

class ProfileSetDefaultParams {
  const ProfileSetDefaultParams(this.id);
  factory ProfileSetDefaultParams.fromJson(Json json) =>
      ProfileSetDefaultParams(_req<String>(json, 'id'));
  final String id;
  Json toJson() => {'id': id};
}

/// Reads `cols` and `rows`: a missing or non-integer value is `invalid-params`,
/// a value outside 1..[maxTerminalCols] x 1..[maxTerminalRows] `invalid-size`.
(int, int) _size(Json json) {
  final cols = _req<int>(json, 'cols');
  final rows = _req<int>(json, 'rows');
  if (cols < 1 ||
      cols > maxTerminalCols ||
      rows < 1 ||
      rows > maxTerminalRows) {
    throw RpcException(
      ErrorCode.invalidSize,
      'size must be 1..$maxTerminalCols columns by 1..$maxTerminalRows rows',
    );
  }
  return (cols, rows);
}

class TerminalOpenParams {
  const TerminalOpenParams({
    required this.profileId,
    required this.cols,
    required this.rows,
    this.workspaceId,
  });

  factory TerminalOpenParams.fromJson(Json json) {
    final (cols, rows) = _size(json);
    return TerminalOpenParams(
      profileId: _req<String>(json, 'profileId'),
      workspaceId: _opt<String>(json, 'workspaceId'),
      cols: cols,
      rows: rows,
    );
  }

  final String profileId;
  final String? workspaceId;
  final int cols;
  final int rows;

  Json toJson() => {
    'profileId': profileId,
    if (workspaceId != null) 'workspaceId': workspaceId,
    'cols': cols,
    'rows': rows,
  };
}

/// The host-allocated ids of a new terminal (design D4). No frame has been
/// sent on either channel yet.
class TerminalOpenResult {
  const TerminalOpenResult({
    required this.terminalId,
    required this.outputChannel,
    required this.inputChannel,
  });

  factory TerminalOpenResult.fromJson(Json json) => TerminalOpenResult(
    terminalId: _req<String>(json, 'terminalId'),
    outputChannel: _req<int>(json, 'outputChannel'),
    inputChannel: _req<int>(json, 'inputChannel'),
  );

  final String terminalId;

  /// Host to desktop.
  final int outputChannel;

  /// Desktop to host.
  final int inputChannel;

  Json toJson() => {
    'terminalId': terminalId,
    'outputChannel': outputChannel,
    'inputChannel': inputChannel,
  };
}

class TerminalAttachParams {
  const TerminalAttachParams(this.terminalId);
  factory TerminalAttachParams.fromJson(Json json) =>
      TerminalAttachParams(_req<String>(json, 'terminalId'));
  final String terminalId;
  Json toJson() => {'terminalId': terminalId};
}

class TerminalResizeParams {
  const TerminalResizeParams({
    required this.terminalId,
    required this.cols,
    required this.rows,
  });

  factory TerminalResizeParams.fromJson(Json json) {
    final (cols, rows) = _size(json);
    return TerminalResizeParams(
      terminalId: _req<String>(json, 'terminalId'),
      cols: cols,
      rows: rows,
    );
  }

  final String terminalId;
  final int cols;
  final int rows;

  Json toJson() => {'terminalId': terminalId, 'cols': cols, 'rows': rows};
}

class TerminalCloseParams {
  const TerminalCloseParams(this.terminalId);
  factory TerminalCloseParams.fromJson(Json json) =>
      TerminalCloseParams(_req<String>(json, 'terminalId'));
  final String terminalId;
  Json toJson() => {'terminalId': terminalId};
}

class TerminalReleaseParams {
  const TerminalReleaseParams(this.terminalId);
  factory TerminalReleaseParams.fromJson(Json json) =>
      TerminalReleaseParams(_req<String>(json, 'terminalId'));
  final String terminalId;
  Json toJson() => {'terminalId': terminalId};
}

enum TerminalExitReason {
  exited('exited'),
  closed('closed'),
  ioError('io-error');

  const TerminalExitReason(this.wire);
  final String wire;
}

/// `terminal/exited`: sent after the last output byte and after cleanup is
/// confirmed. [status] is the exit status when the shell reported one.
class TerminalExited {
  const TerminalExited({
    required this.terminalId,
    required this.reason,
    required this.outputComplete,
    this.status,
  });

  factory TerminalExited.fromJson(Json json) {
    final wire = _req<String>(json, 'reason');
    return TerminalExited(
      terminalId: _req<String>(json, 'terminalId'),
      status: _opt<int>(json, 'status'),
      reason: TerminalExitReason.values.firstWhere(
        (r) => r.wire == wire,
        orElse: () => throw RpcException(
          ErrorCode.invalidParams,
          'unknown reason "$wire"',
        ),
      ),
      outputComplete: _req<bool>(json, 'outputComplete'),
    );
  }

  final String terminalId;
  final int? status;
  final TerminalExitReason reason;
  final bool outputComplete;

  Json toJson() => {
    'terminalId': terminalId,
    'status': ?status,
    'reason': reason.wire,
    'outputComplete': outputComplete,
  };
}

/// `terminal/closeFailed`: cleanup could not be confirmed in time.
class TerminalCloseFailed {
  const TerminalCloseFailed({required this.terminalId, required this.reason});

  factory TerminalCloseFailed.fromJson(Json json) => TerminalCloseFailed(
    terminalId: _req<String>(json, 'terminalId'),
    reason: _req<String>(json, 'reason'),
  );

  final String terminalId;
  final String reason;

  Json toJson() => {
    'terminalId': terminalId,
    'reason': clampUtf8(reason, maxReasonBytes),
  };
}

// --- test/* (test builds only) -------------------------------------------

enum TestFixture {
  tree,
  escaper,
  sleeper,
  stubborn,

  /// Writes its pid report and exits 0 at once (#18).
  reportedExit,
}

/// Bounds of `terminal/activity` (app-exit-and-reopen design D2, ADR 0014):
/// terminals per request, names per terminal and bytes per name.
const int maxActivityTerminalIds = 64;
const int maxActivityProgramNames = 3;
const int maxActivityProgramNameBytes = 64;

/// [name] cut to [maxActivityProgramNameBytes] of UTF-8 on a character
/// boundary.
String activityProgramName(String name) {
  final bytes = utf8.encode(name);
  if (bytes.length <= maxActivityProgramNameBytes) return name;
  var end = maxActivityProgramNameBytes;
  // Back off continuation bytes (10xxxxxx) to the start of a character.
  while (end > 0 && (bytes[end] & 0xC0) == 0x80) {
    end--;
  }
  return utf8.decode(bytes.sublist(0, end));
}

/// `terminal/activity`: what each named terminal runs now.
class TerminalActivityParams {
  const TerminalActivityParams(this.terminalIds);

  factory TerminalActivityParams.fromJson(Json json) {
    final ids = _list<String>(json, 'terminalIds');
    if (ids.length > maxActivityTerminalIds) {
      throw RpcException(
        ErrorCode.invalidParams,
        'at most $maxActivityTerminalIds terminal ids',
      );
    }
    return TerminalActivityParams(ids);
  }

  final List<String> terminalIds;

  Json toJson() => {'terminalIds': terminalIds};
}

/// Busy: the unit holds a process besides its shell, or its leader runs
/// another image. Idle: only the shell. Ended: no such live terminal.
/// Unknown: missing evidence or past the activity deadline.
enum TerminalActivityState { busy, idle, ended, unknown }

class TerminalActivity {
  const TerminalActivity({
    required this.terminalId,
    required this.state,
    this.programs = const [],
    this.processCount = 0,
  });

  factory TerminalActivity.fromJson(Json json) {
    final programs = json['programs'] == null
        ? const <String>[]
        : _list<String>(json, 'programs');
    if (programs.length > maxActivityProgramNames ||
        programs.any(
          (n) => utf8.encode(n).length > maxActivityProgramNameBytes,
        )) {
      throw RpcException(
        ErrorCode.invalidParams,
        'at most $maxActivityProgramNames names of '
        '$maxActivityProgramNameBytes bytes',
      );
    }
    return TerminalActivity(
      terminalId: _req<String>(json, 'terminalId'),
      state: _enum(TerminalActivityState.values, json, 'state'),
      programs: programs,
      processCount: _opt<int>(json, 'processCount') ?? 0,
    );
  }

  final String terminalId;
  final TerminalActivityState state;

  /// Image basenames of up to three programs in ascending pid order, never
  /// arguments.
  final List<String> programs;

  /// How many processes make the terminal busy, named or not.
  final int processCount;

  Json toJson() => {
    'terminalId': terminalId,
    'state': state.name,
    if (programs.isNotEmpty) 'programs': programs,
    if (processCount != 0) 'processCount': processCount,
  };
}

class TerminalActivityResult {
  const TerminalActivityResult(this.terminals);

  factory TerminalActivityResult.fromJson(Json json) => TerminalActivityResult([
    for (final t in _list<Json>(json, 'terminals'))
      TerminalActivity.fromJson(t),
  ]);

  final List<TerminalActivity> terminals;

  Json toJson() => {
    'terminals': [for (final t in terminals) t.toJson()],
  };
}

enum TestFault {
  /// `terminal/activity` cannot read any terminal's leader image.
  activityImageUnreadable,

  /// `terminal/activity` reads take 3 s, past the 1 s deadline.
  activityReadSlow,

  /// The draft worker fails a commit (rolled back) while this stays on.
  draftCommitFails,

  /// The draft worker holds a commit open, inside its transaction, until the
  /// fault is turned off.
  draftCommitHangs,

  /// `agent/draftReset` waits, under its reservation, until the fault is
  /// turned off.
  draftResetHangs,

  /// Windows: the pseudo-console close never returns (a stuck closer).
  consoleCloseHangs,
  crashAfterPendingWrite,
  crashAfterSpawnBeforePid,
  identityReadFails,
  killFails,
  layoutSaveFails,
  layoutSaveHangs,
  pendingWriteFails,
  profileWriteFails,

  /// When a runtime mutation sizes its answer, refuse it before commit.
  runtimeListTooLarge,

  /// A terminal's output never reaches end of file after its shell exits.
  ptyNoEof,

  /// The window between a shell's exit and its report is held open for
  /// 600 ms, and input written in it fails as on a closed pseudo-console.
  ptyExitWindow,

  /// A terminal's reader yields a fixed byte sequence before the PTY's own
  /// output (the relay fidelity check).
  ptyScriptedOutput,
  runningWriteFails,

  /// The settlement scan of a failed spawn waits at its start until the
  /// fault is turned off (#18).
  spawnScanHangs,

  /// The next marker scan of the settler throws (#18).
  scanThrows,
  terminateHangs,
}

class TestUnitLaunchParams {
  const TestUnitLaunchParams({required this.target, required this.fixture});

  factory TestUnitLaunchParams.fromJson(Json json) => TestUnitLaunchParams(
    target: _req<String>(json, 'target'),
    fixture: _enum(TestFixture.values, json, 'fixture'),
  );

  final String target;
  final TestFixture fixture;

  Json toJson() => {'target': target, 'fixture': fixture.name};
}

class TestUnitLaunchResult {
  const TestUnitLaunchResult(this.containmentId);
  factory TestUnitLaunchResult.fromJson(Json json) =>
      TestUnitLaunchResult(_req<String>(json, 'containmentId'));
  final String containmentId;
  Json toJson() => {'containmentId': containmentId};
}

class TestUnitEndParams {
  const TestUnitEndParams(this.containmentId);
  factory TestUnitEndParams.fromJson(Json json) =>
      TestUnitEndParams(_req<String>(json, 'containmentId'));
  final String containmentId;
  Json toJson() => {'containmentId': containmentId};
}

/// The outcome of ending a test unit: cleaned (its row is gone), or
/// unresolved with [reason].
class TestUnitEndResult {
  const TestUnitEndResult({required this.cleaned, this.reason});

  factory TestUnitEndResult.fromJson(Json json) => TestUnitEndResult(
    cleaned: _req<bool>(json, 'cleaned'),
    reason: _opt<String>(json, 'reason'),
  );

  final bool cleaned;
  final String? reason;

  Json toJson() => {
    'cleaned': cleaned,
    if (reason != null) 'reason': clampUtf8(reason!, maxReasonBytes),
  };
}

class TestChannelOpenParams {
  const TestChannelOpenParams(
    this.rateBytesPerSec, {
    this.writeBytes = defaultWriteBytes,
  });

  factory TestChannelOpenParams.fromJson(Json json) {
    final write = _opt<int>(json, 'writeBytes') ?? defaultWriteBytes;
    if (write < 1 || write > maxWriteBytes) {
      throw RpcException(
        ErrorCode.invalidParams,
        'writeBytes must be 1..$maxWriteBytes',
      );
    }
    return TestChannelOpenParams(
      _req<int>(json, 'rateBytesPerSec'),
      writeBytes: write,
    );
  }

  static const int defaultWriteBytes = 16 * 1024;
  static const int maxWriteBytes = 4 * 1024 * 1024;

  final int rateBytesPerSec;

  /// The size of each of the producer's writes.
  final int writeBytes;

  Json toJson() => {
    'rateBytesPerSec': rateBytesPerSec,
    'writeBytes': writeBytes,
  };
}

class TestChannelStatsParams {
  const TestChannelStatsParams(this.channel);
  factory TestChannelStatsParams.fromJson(Json json) =>
      TestChannelStatsParams(_req<int>(json, 'channel'));
  final int channel;
  Json toJson() => {'channel': channel};
}

/// What a test channel's producer has read from its source, what of it is on
/// the wire, and what the host's writer holds unsent for it.
class TestChannelStatsResult {
  const TestChannelStatsResult({
    required this.producedBytes,
    required this.sentBytes,
    required this.queuedBytes,
  });

  factory TestChannelStatsResult.fromJson(Json json) => TestChannelStatsResult(
    producedBytes: _req<int>(json, 'producedBytes'),
    sentBytes: _req<int>(json, 'sentBytes'),
    queuedBytes: _req<int>(json, 'queuedBytes'),
  );

  final int producedBytes;

  /// Bytes of the channel on the wire.
  final int sentBytes;
  final int queuedBytes;

  Json toJson() => {
    'producedBytes': producedBytes,
    'sentBytes': sentBytes,
    'queuedBytes': queuedBytes,
  };
}

class TestChannelOpenResult {
  const TestChannelOpenResult(this.channel);
  factory TestChannelOpenResult.fromJson(Json json) =>
      TestChannelOpenResult(_req<int>(json, 'channel'));
  final int channel;
  Json toJson() => {'channel': channel};
}

class TestFaultSetParams {
  const TestFaultSetParams(this.fault, {this.enabled = true});

  factory TestFaultSetParams.fromJson(Json json) => TestFaultSetParams(
    _enum(TestFault.values, json, 'fault'),
    enabled: _opt<bool>(json, 'enabled') ?? true,
  );

  final TestFault fault;
  final bool enabled;

  Json toJson() => {'fault': fault.name, 'enabled': enabled};
}

/// `test/resolve.fault`: the next resolution of [path] is delayed by
/// [delayMs] or hangs until released. Neither set clears the fault.
class TestResolveFaultParams {
  const TestResolveFaultParams(this.path, {this.delayMs, this.hang = false});

  factory TestResolveFaultParams.fromJson(Json json) => TestResolveFaultParams(
    _req<String>(json, 'path'),
    delayMs: _opt<int>(json, 'delayMs'),
    hang: _opt<bool>(json, 'hang') ?? false,
  );

  final String path;
  final int? delayMs;
  final bool hang;

  Json toJson() => {
    'path': path,
    if (delayMs != null) 'delayMs': delayMs,
    'hang': hang,
  };
}

/// `test/resolve.release`: lets every hung resolution of [path] return.
class TestResolveReleaseParams {
  const TestResolveReleaseParams(this.path);
  factory TestResolveReleaseParams.fromJson(Json json) =>
      TestResolveReleaseParams(_req<String>(json, 'path'));
  final String path;
  Json toJson() => {'path': path};
}

// --- runtime profiles and agent sessions (D4-D5) --------------------------

const int maxAgentPromptBytes = 256 * 1024;
const int maxAgentRecordIds = 128;
const int maxPermissionTitleBytes = 4 * 1024;
const int maxPermissionOptions = 16;
const int maxPermissionNameBytes = 256;
const int maxPermissionPreviewBytes = 16 * 1024;

/// Shared `{}` request shape (`runtime/list`).
class EmptyParams {
  const EmptyParams();
  factory EmptyParams.fromJson(Json json) => const EmptyParams();
  Json toJson() => {};
}

/// Shared `{}` acknowledgement for runtime mutations and agent commands.
class EmptyResult {
  const EmptyResult();
  factory EmptyResult.fromJson(Json json) => const EmptyResult();
  Json toJson() => {};
}

/// ACP argv description. Unlike [ShellProfile], cwd is always the workspace.
/// Domain-level executable/env validation belongs to the host, not this DTO.
class RuntimeProfile {
  const RuntimeProfile({
    required this.id,
    required this.name,
    required this.runtimeKind,
    required this.executable,
    this.args = const [],
    this.env = const {},
    this.baseArgs,
    this.program,
    this.model,
    this.reasoningEffort,
    this.permissions,
  });

  factory RuntimeProfile.fromJson(Json json) {
    final kind = _req<String>(json, 'runtimeKind');
    // Share the established shell wire bounds and type checks.
    final shell = ShellProfile.fromJson(json);
    final baseArgs = json['baseArgs'] == null
        ? null
        : _list<String>(json, 'baseArgs');
    if (baseArgs != null &&
        (baseArgs.length > maxProfileArgs ||
            baseArgs.any(
              (arg) => utf8.encode(arg).length > maxProfileArgBytes,
            ))) {
      throw RpcException(ErrorCode.invalidParams, 'invalid "baseArgs"');
    }
    final profile = RuntimeProfile(
      id: shell.id,
      name: shell.name,
      runtimeKind: kind,
      executable: shell.executable,
      args: shell.args,
      env: shell.env,
      baseArgs: baseArgs,
      program: _opt<String>(json, 'program'),
      model: _runtimeModel(json),
      reasoningEffort: _optEnum(
        ReasoningEffort.values,
        json,
        'reasoningEffort',
      ),
      permissions: _optEnum(PermissionLevel.values, json, 'permissions'),
    );
    if (utf8.encode(jsonEncode(profile.toJson())).length > maxProfileBytes) {
      throw RpcException(
        ErrorCode.invalidParams,
        'profile exceeds $maxProfileBytes bytes',
      );
    }
    return profile;
  }

  final String id;
  final String name;
  final String runtimeKind;
  final String executable;
  final List<String> args;
  final Map<String, String> env;
  final List<String>? baseArgs;
  final String? program;
  final String? model;
  final ReasoningEffort? reasoningEffort;
  final PermissionLevel? permissions;
  bool get isBuiltin => id.startsWith('builtin:');

  Json toJson() => {
    'id': id,
    'name': name,
    'runtimeKind': runtimeKind,
    'executable': executable,
    'args': args,
    'env': env,
    'baseArgs': ?baseArgs,
    'program': ?program,
    'model': ?model,
    'reasoningEffort': ?reasoningEffort?.name,
    'permissions': ?permissions?.name,
  };
}

/// Composes the detected base and editable argv for launching or copying.
List<String> launchArgs(RuntimeProfile profile) {
  final base = profile.baseArgs;
  if (base == null || base.isEmpty) return profile.args;
  if (profile.args.isEmpty) return base;
  return [...base, ...profile.args];
}

/// The adapter-owned override for a built-in Claude Code command.
const claudeProgramEnvKey = 'CLAUDE_CODE_EXECUTABLE';

/// Stored overrides only; never the inherited environment or constructed PATH.
Map<String, String> launchEnv(RuntimeProfile profile) => profile.program == null
    ? profile.env
    : {...profile.env, claudeProgramEnvKey: profile.program!};

T? _optEnum<T extends Enum>(List<T> values, Json json, String key) =>
    json[key] == null ? null : _enum(values, json, key);

String? _runtimeModel(Json json) {
  final model = _opt<String>(json, 'model');
  if (model != null && !isValidRuntimeModel(model)) {
    throw RpcException(ErrorCode.invalidParams, 'invalid "model"');
  }
  return model;
}

final _fingerprintPattern = RegExp(r'^[0-9a-f]{64}$');

String _readFingerprint(Json json) {
  final fingerprint = _req<String>(json, 'fingerprint');
  if (fingerprint.length != 64 || !_fingerprintPattern.hasMatch(fingerprint)) {
    throw RpcException(ErrorCode.invalidParams, 'invalid "fingerprint"');
  }
  return fingerprint;
}

/// The native path by which Kumiko applies settings for a runtime.
enum RuntimeSettingsApplication { confirmed, commandLine, codexThread }

sealed class RuntimeSettings {
  const RuntimeSettings();

  factory RuntimeSettings.fromJson(Json json) {
    if (_req<bool>(json, 'applied')) {
      if (json.containsKey('reason') || json.containsKey('adapterVersion')) {
        throw RpcException(ErrorCode.invalidParams, 'invalid applied settings');
      }
      return RuntimeSettingsApplied(
        level: _enum(PermissionLevel.values, json, 'level'),
        inPlaceOf: _optEnum(PermissionLevel.values, json, 'inPlaceOf'),
        nativeMode: _opt<String>(json, 'nativeMode'),
        appliedBy: _enum(RuntimeSettingsApplication.values, json, 'appliedBy'),
      );
    }
    if (const [
      'level',
      'inPlaceOf',
      'appliedBy',
      'nativeMode',
      'model',
      'effort',
    ].any(json.containsKey)) {
      throw RpcException(
        ErrorCode.invalidParams,
        'invalid not-applied settings',
      );
    }
    return RuntimeSettingsNotApplied(
      reason: _req<String>(json, 'reason'),
      adapterVersion: _opt<String>(json, 'adapterVersion'),
    );
  }

  Json toJson();
}

final class RuntimeSettingsApplied extends RuntimeSettings {
  const RuntimeSettingsApplied({
    required this.level,
    this.inPlaceOf,
    this.nativeMode,
    required this.appliedBy,
  });

  final PermissionLevel level;
  final PermissionLevel? inPlaceOf;
  final String? nativeMode;
  final RuntimeSettingsApplication appliedBy;

  @override
  Json toJson() => {
    'applied': true,
    'level': level.name,
    'inPlaceOf': ?inPlaceOf?.name,
    'nativeMode': ?nativeMode,
    'appliedBy': appliedBy.name,
  };
}

final class RuntimeSettingsNotApplied extends RuntimeSettings {
  const RuntimeSettingsNotApplied({required this.reason, this.adapterVersion});

  final String reason;
  final String? adapterVersion;

  @override
  Json toJson() => {
    'applied': false,
    'reason': reason,
    'adapterVersion': ?adapterVersion,
  };
}

/// Reports a managed flag once without repeating argument values.
class RuntimeManagedArgument {
  const RuntimeManagedArgument(
    this.flag,
    this.field,
    this.count,
    this.convertible,
  );

  factory RuntimeManagedArgument.fromJson(Json json) {
    final count = _req<int>(json, 'count');
    if (count < 1 || count > maxProfileArgs) {
      throw RpcException(
        ErrorCode.invalidParams,
        'invalid managed argument count',
      );
    }
    return RuntimeManagedArgument(
      _req<String>(json, 'flag'),
      _enum(ManagedProfileField.values, json, 'field'),
      count,
      _req<bool>(json, 'convertible'),
    );
  }

  final String flag;
  final ManagedProfileField field;
  final int count;
  final bool convertible;

  Json toJson() => {
    'flag': flag,
    'field': field.name,
    'count': count,
    'convertible': convertible,
  };
}

class RuntimeProfileStatus {
  const RuntimeProfileStatus({
    required this.settings,
    required this.edited,
    required this.fingerprint,
    this.managedArguments = const [],
  });

  factory RuntimeProfileStatus.fromJson(Json json) => RuntimeProfileStatus(
    settings: RuntimeSettings.fromJson(_req<Json>(json, 'settings')),
    edited: _req<bool>(json, 'edited'),
    fingerprint: _readFingerprint(json),
    managedArguments: _list<Json>(
      json,
      'managedArguments',
    ).map(RuntimeManagedArgument.fromJson).toList(),
  );

  final RuntimeSettings settings;
  final bool edited;
  final String fingerprint;
  final List<RuntimeManagedArgument> managedArguments;

  Json toJson() => {
    'settings': settings.toJson(),
    'edited': edited,
    'fingerprint': fingerprint,
    'managedArguments': [for (final entry in managedArguments) entry.toJson()],
  };
}

enum RuntimeRetainedEditReason {
  notDetected('not-detected'),
  overLimit('over-limit');

  const RuntimeRetainedEditReason(this.wire);

  final String wire;
}

class RuntimeRetainedEdit {
  const RuntimeRetainedEdit({
    required this.id,
    required this.name,
    required this.runtimeKind,
    required this.reason,
  });

  factory RuntimeRetainedEdit.fromJson(Json json) {
    final wire = _req<String>(json, 'reason');
    final reason = RuntimeRetainedEditReason.values
        .where((value) => value.wire == wire)
        .firstOrNull;
    if (reason == null) {
      throw RpcException(
        ErrorCode.invalidParams,
        'invalid retained edit reason',
      );
    }
    return RuntimeRetainedEdit(
      id: _req<String>(json, 'id'),
      name: _req<String>(json, 'name'),
      runtimeKind: _req<String>(json, 'runtimeKind'),
      reason: reason,
    );
  }

  final String id;
  final String name;
  final String runtimeKind;
  final RuntimeRetainedEditReason reason;

  Json toJson() => {
    'id': id,
    'name': name,
    'runtimeKind': runtimeKind,
    'reason': reason.wire,
  };
}

/// The resolved settings reported by one run on its event channel.
class AgentRunSettings {
  const AgentRunSettings({
    required this.settings,
    required this.fingerprint,
    this.model,
    this.effort,
    this.codex,
  });

  factory AgentRunSettings.fromJson(Json json) {
    final settings = RuntimeSettings.fromJson(json);
    final codex = _opt<Json>(json, 'codex');
    final codexApplied =
        settings is RuntimeSettingsApplied &&
        settings.appliedBy == RuntimeSettingsApplication.codexThread;
    if ((codex != null) != codexApplied) {
      throw RpcException(ErrorCode.invalidParams, 'invalid Codex run settings');
    }
    return AgentRunSettings(
      settings: settings,
      fingerprint: _readFingerprint(json),
      model: _runtimeModel(json),
      effort: _optEnum(ReasoningEffort.values, json, 'effort'),
      codex: codex == null ? null : CodexRunDetails.fromJson(codex),
    );
  }

  final RuntimeSettings settings;
  final String fingerprint;
  final String? model;
  final ReasoningEffort? effort;
  final CodexRunDetails? codex;

  Json toJson() => settings.toJson()
    ..remove('nativeMode')
    ..addAll({
      'fingerprint': fingerprint,
      'model': ?model,
      'effort': ?effort?.name,
      'codex': ?codex?.toJson(),
    });
}

class RuntimeDefault {
  const RuntimeDefault({
    required this.runtimeKind,
    required this.available,
    this.profileId,
    this.profileName,
    this.reason,
  });

  factory RuntimeDefault.fromJson(Json json) => RuntimeDefault(
    runtimeKind: _req<String>(json, 'runtimeKind'),
    available: _req<bool>(json, 'available'),
    profileId: _opt<String>(json, 'profileId'),
    profileName: _opt<String>(json, 'profileName'),
    reason: _opt<String>(json, 'reason'),
  );

  final String runtimeKind;
  final bool available;
  final String? profileId;
  final String? profileName;
  final String? reason;

  Json toJson() => {
    'runtimeKind': runtimeKind,
    'available': available,
    'profileId': ?profileId,
    'profileName': ?profileName,
    'reason': ?reason,
  };
}

class RuntimeListResult {
  const RuntimeListResult({
    required this.profiles,
    required this.defaults,
    this.generation = 1,
    this.level = PermissionLevel.fullAccess,
    this.statuses = const {},
    this.retainedEdits = const [],
    this.models = const {},
  });

  factory RuntimeListResult.fromJson(Json json) {
    final generation = _req<int>(json, 'generation');
    if (generation < 1) {
      throw RpcException(
        ErrorCode.invalidParams,
        'invalid runtime list generation',
      );
    }
    final statuses = _req<Json>(json, 'statuses');
    final models = _req<Json>(json, 'models');
    return RuntimeListResult(
      generation: generation,
      level: _enum(PermissionLevel.values, json, 'level'),
      profiles: [
        for (final p in _list<Json>(json, 'profiles'))
          RuntimeProfile.fromJson(p),
      ],
      defaults: [
        for (final d in _list<Json>(json, 'defaults'))
          RuntimeDefault.fromJson(d),
      ],
      statuses: {
        for (final id in statuses.keys)
          id: RuntimeProfileStatus.fromJson(_req<Json>(statuses, id)),
      },
      retainedEdits: [
        for (final e in _list<Json>(json, 'retainedEdits'))
          RuntimeRetainedEdit.fromJson(e),
      ],
      models: {
        for (final kind in models.keys) kind: _list<String>(models, kind),
      },
    );
  }

  final int generation;
  final PermissionLevel level;
  final List<RuntimeProfile> profiles;
  final List<RuntimeDefault> defaults;
  final Map<String, RuntimeProfileStatus> statuses;
  final List<RuntimeRetainedEdit> retainedEdits;
  final Map<String, List<String>> models;

  RuntimeDefault? defaultFor(String runtimeKind) {
    for (final entry in defaults) {
      if (entry.runtimeKind == runtimeKind) return entry;
    }
    return null;
  }

  Json toJson() => {
    'generation': generation,
    'level': level.name,
    'profiles': [for (final p in profiles) p.toJson()],
    'defaults': [for (final d in defaults) d.toJson()],
    'statuses': {for (final e in statuses.entries) e.key: e.value.toJson()},
    'retainedEdits': [for (final e in retainedEdits) e.toJson()],
    'models': models,
  };
}

class RuntimeSaveParams {
  const RuntimeSaveParams(this.profile, {this.makeDefault = false});

  factory RuntimeSaveParams.fromJson(Json json) => RuntimeSaveParams(
    RuntimeProfile.fromJson(_req<Json>(json, 'profile')),
    makeDefault: _opt<bool>(json, 'makeDefault') ?? false,
  );

  final RuntimeProfile profile;
  final bool makeDefault;

  Json toJson() => {
    'profile': profile.toJson(),
    if (makeDefault) 'makeDefault': true,
  };
}

class RuntimeResetParams {
  const RuntimeResetParams(this.id);
  factory RuntimeResetParams.fromJson(Json json) =>
      RuntimeResetParams(_req<String>(json, 'id'));
  final String id;
  Json toJson() => {'id': id};
}

class RuntimeSetLevelParams {
  const RuntimeSetLevelParams(this.level);
  factory RuntimeSetLevelParams.fromJson(Json json) =>
      RuntimeSetLevelParams(_enum(PermissionLevel.values, json, 'level'));
  final PermissionLevel level;
  Json toJson() => {'level': level.name};
}

class RuntimeRemoveParams {
  const RuntimeRemoveParams(this.id);
  factory RuntimeRemoveParams.fromJson(Json json) =>
      RuntimeRemoveParams(_req<String>(json, 'id'));
  final String id;
  Json toJson() => {'id': id};
}

class RuntimeSetDefaultParams {
  const RuntimeSetDefaultParams(this.id, this.runtimeKind);
  factory RuntimeSetDefaultParams.fromJson(Json json) =>
      RuntimeSetDefaultParams(
        _req<String>(json, 'id'),
        _req<String>(json, 'runtimeKind'),
      );
  final String id;
  final String runtimeKind;
  Json toJson() => {'id': id, 'runtimeKind': runtimeKind};
}

class AgentStartParams {
  const AgentStartParams({
    required this.workspaceId,
    this.runtimeProfileId,
    this.runtimeKind,
    this.startAnyway = false,
  });

  factory AgentStartParams.fromJson(Json json) => AgentStartParams(
    workspaceId: _req<String>(json, 'workspaceId'),
    runtimeProfileId: _opt<String>(json, 'runtimeProfileId'),
    runtimeKind: _opt<String>(json, 'runtimeKind'),
    startAnyway: _opt<bool>(json, 'startAnyway') ?? false,
  );

  final String? runtimeKind;
  final String workspaceId;
  final String? runtimeProfileId;
  final bool startAnyway;

  Json toJson() => {
    'workspaceId': workspaceId,
    'runtimeKind': ?runtimeKind,
    'runtimeProfileId': ?runtimeProfileId,
    if (startAnyway) 'startAnyway': true,
  };
}

/// Request shape for attach, stop, close and release.
class AgentSessionParams {
  const AgentSessionParams(this.sessionId);
  factory AgentSessionParams.fromJson(Json json) =>
      AgentSessionParams(_req<String>(json, 'sessionId'));
  final String sessionId;
  Json toJson() => {'sessionId': sessionId};
}

/// Continue may explicitly select a compatible profile without changing the default.
class AgentContinueParams extends AgentSessionParams {
  const AgentContinueParams(super.sessionId, {this.runtimeProfileId});
  factory AgentContinueParams.fromJson(Json json) => AgentContinueParams(
    _req<String>(json, 'sessionId'),
    runtimeProfileId: _opt<String>(json, 'runtimeProfileId'),
  );
  final String? runtimeProfileId;
  @override
  Json toJson() => {
    'sessionId': sessionId,
    'runtimeProfileId': ?runtimeProfileId,
  };
}

class AgentAdapter {
  const AgentAdapter({required this.name, required this.version});
  factory AgentAdapter.fromJson(Json json) => AgentAdapter(
    name: _req<String>(json, 'name'),
    version: _req<String>(json, 'version'),
  );
  final String name;
  final String version;
  Json toJson() => {'name': name, 'version': version};
}

int _eventChannel(Json json) {
  final id = _req<int>(json, 'eventChannel');
  if (id < 1 || id > 0xffffffff) {
    throw RpcException(ErrorCode.invalidParams, 'invalid eventChannel');
  }
  return id;
}

/// Kumiko tools status of one live session run. `unknown` is only ever a
/// decode result for a status string this build does not recognise.
enum AgentToolsStatus {
  notYetUsed,
  connected,
  notStarted,
  unavailable,
  unknown,
}

/// Additive `tools: {status, reason?}` object. Decoding never throws: a
/// missing, malformed or unrecognised value must not break agent control.
class AgentTools {
  const AgentTools(this.status, {this.reason});
  final AgentToolsStatus status;
  final String? reason;

  static AgentTools? fromJsonField(Json json) {
    final Object? raw = json['tools'];
    if (raw == null) return null;
    if (raw is! Map<String, Object?>) {
      return const AgentTools(AgentToolsStatus.unknown);
    }
    final name = raw['status'];
    final reason = raw['reason'];
    return AgentTools(
      AgentToolsStatus.values
              .where((s) => s != AgentToolsStatus.unknown)
              .where((s) => s.name == name)
              .firstOrNull ??
          AgentToolsStatus.unknown,
      reason: reason is String ? reason : null,
    );
  }

  Json toJson() => {'status': status.name, 'reason': ?reason};
}

class AgentStartResult {
  const AgentStartResult({
    required this.sessionId,
    required this.eventChannel,
    required this.adapter,
    required this.capabilities,
    this.tools,
  });
  factory AgentStartResult.fromJson(Json json) => AgentStartResult(
    sessionId: _req<String>(json, 'sessionId'),
    eventChannel: _eventChannel(json),
    adapter: AgentAdapter.fromJson(_req<Json>(json, 'adapter')),
    capabilities: _list<String>(json, 'capabilities'),
    tools: AgentTools.fromJsonField(json),
  );
  final String sessionId;
  final int eventChannel;
  final AgentAdapter adapter;
  final List<String> capabilities;
  final AgentTools? tools;
  Json toJson() => {
    'sessionId': sessionId,
    'eventChannel': eventChannel,
    'adapter': adapter.toJson(),
    'capabilities': capabilities,
    'tools': ?tools?.toJson(),
  };
}

const maxAgentChildKeyBytes = 128;

class AgentChildHistoryParams {
  const AgentChildHistoryParams({
    required this.sessionId,
    required this.runId,
    required this.childKey,
    required this.viewToken,
  });
  factory AgentChildHistoryParams.fromJson(Json json) {
    String key(String name) {
      final value = _req<String>(json, name);
      if (value.isEmpty ||
          value.length > maxAgentChildKeyBytes ||
          jsonStringContentBytes(value) > maxAgentChildKeyBytes) {
        throw RpcException(
          ErrorCode.invalidParams,
          'invalid child history $name',
        );
      }
      return value;
    }

    return AgentChildHistoryParams(
      sessionId: key('sessionId'),
      runId: key('runId'),
      childKey: key('childKey'),
      viewToken: key('viewToken'),
    );
  }

  final String sessionId, runId, childKey, viewToken;
  Json toJson() => {
    'sessionId': sessionId,
    'runId': runId,
    'childKey': childKey,
    'viewToken': viewToken,
  };
}

enum AgentChildHistoryStatus { queued, unavailable }

class AgentChildHistoryResult {
  const AgentChildHistoryResult(this.status, {this.reason});
  factory AgentChildHistoryResult.fromJson(Json json) =>
      AgentChildHistoryResult(
        _enum(AgentChildHistoryStatus.values, json, 'status'),
        reason: _opt<String>(json, 'reason'),
      );
  final AgentChildHistoryStatus status;
  final String? reason;
  Json toJson() => {'status': status.name, 'reason': ?reason};
}

enum AgentContinueMode { load, resume }

class AgentContinueResult {
  const AgentContinueResult({
    required this.eventChannel,
    required this.adapter,
    required this.capabilities,
    required this.mode,
    this.tools,
  });
  factory AgentContinueResult.fromJson(Json json) => AgentContinueResult(
    eventChannel: _eventChannel(json),
    adapter: AgentAdapter.fromJson(_req<Json>(json, 'adapter')),
    capabilities: _list<String>(json, 'capabilities'),
    mode: _enum(AgentContinueMode.values, json, 'mode'),
    tools: AgentTools.fromJsonField(json),
  );
  final int eventChannel;
  final AgentAdapter adapter;
  final List<String> capabilities;
  final AgentContinueMode mode;
  final AgentTools? tools;
  Json toJson() => {
    'eventChannel': eventChannel,
    'adapter': adapter.toJson(),
    'capabilities': capabilities,
    'mode': mode.name,
    'tools': ?tools?.toJson(),
  };
}

class AgentPromptParams {
  const AgentPromptParams({
    required this.sessionId,
    required this.text,
    this.draftRevision,
    this.draftSynced,
  });
  factory AgentPromptParams.fromJson(Json json) {
    final text = _req<String>(json, 'text');
    if (utf8.encode(text).length > maxAgentPromptBytes) {
      throw RpcException(
        ErrorCode.invalidParams,
        'prompt exceeds $maxAgentPromptBytes bytes',
      );
    }
    final revision = _opt<int>(json, 'draftRevision');
    if (revision != null && revision < 0) {
      throw RpcException(ErrorCode.invalidParams, 'invalid "draftRevision"');
    }
    return AgentPromptParams(
      sessionId: _req<String>(json, 'sessionId'),
      text: text,
      draftRevision: revision,
      draftSynced: _opt<bool>(json, 'draftSynced'),
    );
  }
  final String sessionId;
  final String text;

  /// The composer revision whose text is sent (ADR 0014 decision 11); absent
  /// for a Retry, which neither reads nor removes the stored draft.
  final int? draftRevision;

  /// Whether the link had learned the stored revision when it sent. Absent
  /// reads as unsynced.
  final bool? draftSynced;
  Json toJson() => {
    'sessionId': sessionId,
    'text': text,
    'draftRevision': ?draftRevision,
    'draftSynced': ?draftSynced,
  };
}

// --- unsent drafts (app-exit-and-reopen design D3, D4; ADR 0014) ----------

/// One draft's text, as encoded JSON string contents (design D3).
const int maxDraftBytes = 256 * 1024;

/// All stored drafts together, summed over their `bytes`.
const int maxStoredDraftBytes = 32 * 1024 * 1024;

/// `agent/draftSave`: the composer text of one session at one revision. Empty
/// text clears the draft.
class AgentDraftSaveParams {
  const AgentDraftSaveParams({
    required this.sessionId,
    required this.text,
    required this.revision,
  });
  factory AgentDraftSaveParams.fromJson(Json json) {
    final text = _req<String>(json, 'text');
    final revision = _req<int>(json, 'revision');
    if (revision < 0) {
      throw RpcException(ErrorCode.invalidParams, 'invalid "revision"');
    }
    if (jsonStringContentBytes(text) > maxDraftBytes) {
      throw RpcException(
        ErrorCode.draftTooLarge,
        'a draft is at most $maxDraftBytes bytes',
      );
    }
    return AgentDraftSaveParams(
      sessionId: _req<String>(json, 'sessionId'),
      text: text,
      revision: revision,
    );
  }
  final String sessionId;
  final String text;
  final int revision;
  Json toJson() => {'sessionId': sessionId, 'text': text, 'revision': revision};
}

/// The acknowledgement of a save: the stored revision.
class AgentDraftSaveResult {
  const AgentDraftSaveResult(this.revision);
  factory AgentDraftSaveResult.fromJson(Json json) =>
      AgentDraftSaveResult(_req<int>(json, 'revision'));
  final int revision;
  Json toJson() => {'revision': revision};
}

/// `agent/draftLoad` answers the stored text (absent when none) and the
/// stored revision, which is 0 for a session never saved.
class AgentDraftLoadResult {
  const AgentDraftLoadResult({required this.revision, this.text});
  factory AgentDraftLoadResult.fromJson(Json json) => AgentDraftLoadResult(
    revision: _req<int>(json, 'revision'),
    text: _opt<String>(json, 'text'),
  );
  final int revision;
  final String? text;
  Json toJson() => {'revision': revision, 'text': ?text};
}

class AgentPermissionReplyParams {
  const AgentPermissionReplyParams({
    required this.sessionId,
    required this.requestId,
    required this.optionId,
  });
  factory AgentPermissionReplyParams.fromJson(Json json) =>
      AgentPermissionReplyParams(
        sessionId: _req<String>(json, 'sessionId'),
        requestId: _req<String>(json, 'requestId'),
        optionId: _req<String>(json, 'optionId'),
      );
  final String sessionId;
  final String requestId;
  final String optionId;
  Json toJson() => {
    'sessionId': sessionId,
    'requestId': requestId,
    'optionId': optionId,
  };
}

class AgentRecordsParams {
  const AgentRecordsParams(this.sessionIds);
  factory AgentRecordsParams.fromJson(Json json) {
    final ids = _list<String>(json, 'sessionIds');
    if (ids.length > maxAgentRecordIds) {
      throw RpcException(
        ErrorCode.invalidParams,
        'at most $maxAgentRecordIds session ids',
      );
    }
    return AgentRecordsParams(ids);
  }
  final List<String> sessionIds;
  Json toJson() => {'sessionIds': sessionIds};
}

class AgentRecord {
  const AgentRecord({
    required this.known,
    required this.workspaceAvailable,
    this.targetPath,
    this.adapterVersion,
    this.continueUnavailable,
    this.historyUnconfirmed,
    this.workspace,
  });
  factory AgentRecord.fromJson(Json json) => AgentRecord(
    known: _req<bool>(json, 'known'),
    workspaceAvailable: _req<bool>(json, 'workspaceAvailable'),
    workspace: _opt<String>(json, 'workspace'),
    targetPath: _opt<String>(json, 'targetPath'),
    adapterVersion: _opt<String>(json, 'adapterVersion'),
    continueUnavailable: _opt<String>(json, 'continueUnavailable'),
    historyUnconfirmed: _opt<String>(json, 'historyUnconfirmed'),
  );
  final bool known;
  final bool workspaceAvailable;
  final String? targetPath;
  final String? adapterVersion;
  final String? continueUnavailable;
  final String? historyUnconfirmed;

  /// The workspace the session started in; null when it has none (design
  /// D11).
  final String? workspace;
  Json toJson() => {
    'known': known,
    'workspaceAvailable': workspaceAvailable,
    'workspace': ?workspace,
    'targetPath': ?targetPath,
    'adapterVersion': ?adapterVersion,
    'continueUnavailable': ?continueUnavailable,
    'historyUnconfirmed': ?historyUnconfirmed,
  };
}

/// Map keyed by requested Kumiko session id (not an array with implicit order).
///
/// The host answers with the records that fit one control message and names
/// the requested ids it held back; the desktop asks again for those.
class AgentRecordsResult {
  const AgentRecordsResult(this.records, {this.heldBack = const []});
  factory AgentRecordsResult.fromJson(Json json) {
    final heldBack = _list<String>(json, 'heldBack');
    if (heldBack.length > maxAgentRecordIds) {
      throw RpcException(
        ErrorCode.invalidParams,
        'at most $maxAgentRecordIds held-back ids',
      );
    }
    return AgentRecordsResult({
      for (final entry in _req<Json>(json, 'records').entries)
        entry.key: AgentRecord.fromJson(
          entry.value is Json
              ? entry.value! as Json
              : throw RpcException(ErrorCode.invalidParams, 'invalid record'),
        ),
    }, heldBack: heldBack);
  }
  final Map<String, AgentRecord> records;
  final List<String> heldBack;
  Json toJson() => {
    'records': {for (final e in records.entries) e.key: e.value.toJson()},
    'heldBack': heldBack,
  };
}

enum AgentState {
  starting,
  idle,
  running,
  waitingApproval,
  stopping,
  closing,
  ended,
  failed,
}

class AgentDelegated {
  const AgentDelegated({
    this.activeChildren = 0,
    this.waitingRequests = 0,
    this.incomplete = false,
    this.nativeWork = false,
    this.childVisibilityUnavailable = false,
  });
  factory AgentDelegated.fromJson(Json json) {
    final active = _req<int>(json, 'activeChildren');
    final waiting = _req<int>(json, 'waitingRequests');
    if (active < 0 || active > 64 || waiting < 0 || waiting > 16) {
      throw RpcException(
        ErrorCode.invalidParams,
        'delegated summary exceeds capacity',
      );
    }
    return AgentDelegated(
      activeChildren: active,
      waitingRequests: waiting,
      incomplete: _req<bool>(json, 'incomplete'),
      nativeWork: _opt<bool>(json, 'nativeWork') ?? false,
      childVisibilityUnavailable:
          _opt<bool>(json, 'childVisibilityUnavailable') ?? false,
    );
  }
  final int activeChildren, waitingRequests;
  final bool incomplete, nativeWork, childVisibilityUnavailable;
  bool get hasWork =>
      activeChildren > 0 || waitingRequests > 0 || incomplete || nativeWork;
  Json toJson() {
    final json = <String, Object?>{
      'activeChildren': activeChildren,
      'waitingRequests': waitingRequests,
      'incomplete': incomplete,
      if (nativeWork) 'nativeWork': true,
      if (childVisibilityUnavailable) 'childVisibilityUnavailable': true,
    };
    AgentDelegated.fromJson(json);
    return json;
  }
}

class AgentStateParams {
  const AgentStateParams({
    required this.sessionId,
    required this.seq,
    required this.state,
    this.tools,
    this.runId,
    this.turnId,
    this.delegated,
    this.applyingSettings = false,
  });
  factory AgentStateParams.fromJson(Json json) {
    final runId = _codexOptionalId(json, 'runId');
    final turnId = _codexOptionalId(json, 'turnId');
    if (turnId != null && runId == null) {
      throw RpcException(ErrorCode.invalidParams, 'turnId requires runId');
    }
    return AgentStateParams(
      sessionId: _req<String>(json, 'sessionId'),
      seq: _req<int>(json, 'seq'),
      state: _enum(AgentState.values, json, 'state'),
      tools: AgentTools.fromJsonField(json),
      runId: runId,
      turnId: turnId,
      applyingSettings: _opt<bool>(json, 'applyingSettings') ?? false,
      delegated: json['delegated'] == null
          ? null
          : AgentDelegated.fromJson(_req<Json>(json, 'delegated')),
    );
  }
  final String sessionId;
  final int seq;
  final AgentState state;
  final AgentTools? tools;
  final String? runId;
  final String? turnId;
  final AgentDelegated? delegated;
  final bool applyingSettings;
  Json toJson() {
    final json = <String, Object?>{
      'sessionId': sessionId,
      'seq': seq,
      'state': state.name,
      'tools': ?tools?.toJson(),
      'runId': ?runId,
      'turnId': ?turnId,
      'delegated': ?delegated?.toJson(),
      if (applyingSettings) 'applyingSettings': true,
    };
    _codexOptionalId(json, 'runId');
    _codexOptionalId(json, 'turnId');
    if (turnId != null && runId == null) {
      throw RpcException(ErrorCode.invalidParams, 'turnId requires runId');
    }
    return json;
  }
}

class AgentPermissionOption {
  const AgentPermissionOption({
    required this.optionId,
    required this.name,
    required this.kind,
  });
  factory AgentPermissionOption.fromJson(Json json) => AgentPermissionOption(
    optionId: _req<String>(json, 'optionId'),
    name: _req<String>(json, 'name'),
    kind: _req<String>(json, 'kind'),
  );
  final String optionId;
  final String name;
  final String kind;
  Json toJson() => {'optionId': optionId, 'name': name, 'kind': kind};
}

/// Clamps display strings in both directions, with an explicit loss marker.
/// Identifiers are never shortened: the runtime must receive its exact optionId.
class AgentPermissionRequestedParams {
  factory AgentPermissionRequestedParams({
    required String sessionId,
    required String requestId,
    required String title,
    required List<AgentPermissionOption> options,
    String? preview,
    bool truncated = false,
    int? afterEventCount,
    int reserve = 0,
  }) {
    if (afterEventCount != null && afterEventCount < 0) {
      throw RpcException(
        ErrorCode.invalidParams,
        'negative permission position',
      );
    }
    // [reserve] is bytes the notification grows by after it is built: a host
    // whose id mapping lengthens option ids on the way out sizes for that.
    if (reserve < 0) {
      throw RpcException(ErrorCode.invalidParams, 'negative reserve');
    }
    final boundedTitle = clampUtf8(title, maxPermissionTitleBytes);
    final boundedPreview = preview == null
        ? null
        : clampUtf8(preview, maxPermissionPreviewBytes);
    final boundedOptions = [
      for (final o in options.take(maxPermissionOptions))
        AgentPermissionOption(
          optionId: o.optionId,
          name: clampUtf8(o.name, maxPermissionNameBytes),
          kind: o.kind,
        ),
    ];
    var changed =
        truncated ||
        boundedTitle != title ||
        boundedPreview != preview ||
        options.length > maxPermissionOptions;
    for (var i = 0; i < boundedOptions.length; i++) {
      if (boundedOptions[i].name != options[i].name) changed = true;
    }
    // Raw UTF-8 display caps alone do not bound JSON: control characters can
    // expand sixfold. Distribute the remaining encoded budget across display
    // fields, preserving every option identifier and kind exactly.
    final skeleton = {
      'sessionId': sessionId,
      'requestId': requestId,
      'title': '',
      'options': [
        for (final o in boundedOptions)
          {'optionId': o.optionId, 'name': '', 'kind': o.kind},
      ],
      if (preview != null) 'preview': '',
      'afterEventCount': ?afterEventCount,
      'truncated': true,
    };
    var remaining =
        64 * 1024 - reserve - utf8.encode(jsonEncode(skeleton)).length;
    if (remaining < 0) {
      throw RpcException(
        ErrorCode.invalidParams,
        'permission metadata exceeds the 64 KiB (65536 byte) notification limit',
      );
    }
    String fit(String text) {
      final bounded = clampJsonString(text, remaining);
      remaining -= utf8.encode(jsonEncode(bounded)).length - 2;
      if (bounded != text) changed = true;
      return bounded;
    }

    final finalTitle = fit(boundedTitle);
    final finalOptions = [
      for (final o in boundedOptions)
        AgentPermissionOption(
          optionId: o.optionId,
          name: fit(o.name),
          kind: o.kind,
        ),
    ];
    final finalPreview = boundedPreview == null ? null : fit(boundedPreview);
    return AgentPermissionRequestedParams._(
      sessionId,
      requestId,
      finalTitle,
      finalOptions,
      finalPreview,
      changed,
      afterEventCount,
    );
  }

  const AgentPermissionRequestedParams._(
    this.sessionId,
    this.requestId,
    this.title,
    this.options,
    this.preview,
    this.truncated,
    this.afterEventCount,
  );

  factory AgentPermissionRequestedParams.fromJson(Json json) =>
      AgentPermissionRequestedParams(
        sessionId: _req<String>(json, 'sessionId'),
        requestId: _req<String>(json, 'requestId'),
        title: _req<String>(json, 'title'),
        preview: _opt<String>(json, 'preview'),
        options: [
          for (final o in _list<Json>(json, 'options'))
            AgentPermissionOption.fromJson(o),
        ],
        truncated: _opt<bool>(json, 'truncated') ?? false,
        afterEventCount: switch (json['afterEventCount']) {
          final int count when count >= 0 => count,
          _ => null,
        },
      );
  final String sessionId;
  final String requestId;
  final String title;
  final String? preview;
  final List<AgentPermissionOption> options;
  final bool truncated;

  /// Position in the session's data stream, not permission authority. The
  /// receiver treats absent or malformed values as missing after negotiation.
  final int? afterEventCount;
  Json toJson() => {
    'sessionId': sessionId,
    'requestId': requestId,
    'title': title,
    'options': [for (final o in options) o.toJson()],
    'preview': ?preview,
    if (truncated) 'truncated': true,
    'afterEventCount': ?afterEventCount,
  };
}

enum AgentPermissionOutcome { selected, cancelled }

class AgentPermissionResolvedParams {
  const AgentPermissionResolvedParams({
    required this.sessionId,
    required this.requestId,
    required this.outcome,
    this.optionId,
  });
  factory AgentPermissionResolvedParams.fromJson(Json json) =>
      AgentPermissionResolvedParams(
        sessionId: _req<String>(json, 'sessionId'),
        requestId: _req<String>(json, 'requestId'),
        outcome: _enum(AgentPermissionOutcome.values, json, 'outcome'),
        optionId: _opt<String>(json, 'optionId'),
      );
  final String sessionId;
  final String requestId;
  final AgentPermissionOutcome outcome;
  final String? optionId;
  Json toJson() => {
    'sessionId': sessionId,
    'requestId': requestId,
    'outcome': outcome.name,
    'optionId': ?optionId,
  };
}

enum AgentStopOutcome {
  stopped,
  finishedFirst,
  endedWithError,
  notConfirmed,
  notRunning,
}

class AgentStopResultParams {
  const AgentStopResultParams({
    required this.sessionId,
    required this.outcome,
    this.stopReason,
    this.message,
    this.late = false,
  });
  factory AgentStopResultParams.fromJson(Json json) => AgentStopResultParams(
    sessionId: _req<String>(json, 'sessionId'),
    outcome: _enum(AgentStopOutcome.values, json, 'outcome'),
    stopReason: _opt<String>(json, 'stopReason'),
    message: _opt<String>(json, 'message'),
    late: _opt<bool>(json, 'late') ?? false,
  );
  final String sessionId;
  final AgentStopOutcome outcome;
  final String? stopReason;
  final String? message;
  final bool late;
  Json toJson() => {
    'sessionId': sessionId,
    'outcome': outcome.name,
    'stopReason': ?stopReason,
    'message': ?message,
    if (late) 'late': true,
  };
}

class AgentTurnEndedParams {
  const AgentTurnEndedParams({
    required this.sessionId,
    this.stopReason,
    this.error,
    this.message,
    this.nativeCode,
    this.nativeMessage,
    this.nativeMessageTruncated = false,
  });
  factory AgentTurnEndedParams.fromJson(Json json) => AgentTurnEndedParams(
    sessionId: _req<String>(json, 'sessionId'),
    stopReason: _opt<String>(json, 'stopReason'),
    error: _opt<String>(json, 'error'),
    message: _opt<String>(json, 'message'),
    nativeCode: _opt<int>(json, 'nativeCode'),
    nativeMessage: _opt<String>(json, 'nativeMessage'),
    nativeMessageTruncated: _opt<bool>(json, 'nativeMessageTruncated') ?? false,
  );
  final String sessionId;
  final String? stopReason;
  final String? error;
  final String? message;
  final int? nativeCode;

  /// Native diagnostic, bounded to 4 KiB by the host, not a classifier result.
  final String? nativeMessage;
  final bool nativeMessageTruncated;
  Json toJson() => {
    'sessionId': sessionId,
    'stopReason': ?stopReason,
    'error': ?error,
    'message': ?message,
    'nativeCode': ?nativeCode,
    'nativeMessage': ?nativeMessage,
    if (nativeMessageTruncated) 'nativeMessageTruncated': true,
  };
}

enum AgentExitReason { closed, ended, failed }

/// OMP's persistence evidence, independent of contained process settlement.
enum OmpHistoryWarning {
  noNativePersistence,
  nativeEofUnconfirmed,
  nativeExitNonzero,
  nativeTransportFailed,
  storeWriteFailed,
}

OmpHistoryWarning? _ompHistoryWarning(Json json) =>
    json['historyUnconfirmed'] == null
    ? null
    : _enum(OmpHistoryWarning.values, json, 'historyUnconfirmed');

class AgentExitedParams {
  const AgentExitedParams({
    required this.sessionId,
    required this.reason,
    required this.eventCount,
    this.status,
    this.error,
    this.resumeReason,
    this.message,
    this.historyUnconfirmed,
  });
  factory AgentExitedParams.fromJson(Json json) => AgentExitedParams(
    sessionId: _req<String>(json, 'sessionId'),
    reason: _enum(AgentExitReason.values, json, 'reason'),
    eventCount: _finalEventCount(json),
    status: _opt<int>(json, 'status'),
    error: _opt<String>(json, 'error'),
    resumeReason: _opt<String>(json, 'resumeReason'),
    message: _opt<String>(json, 'message'),
    historyUnconfirmed: _ompHistoryWarning(json),
  );
  final String sessionId;
  final AgentExitReason reason;

  /// Final number of accepted NDJSON records on this run's event channel.
  /// Failed exit is priority control; release waits for this many consumed
  /// events, not for channel close (which deliberately discards queued data).
  final int eventCount;
  final int? status;
  final String? error;
  final String? resumeReason;
  final String? message;
  final OmpHistoryWarning? historyUnconfirmed;
  Json toJson() => {
    'sessionId': sessionId,
    'reason': reason.name,
    'eventCount': eventCount,
    'status': ?status,
    'error': ?error,
    'resumeReason': ?resumeReason,
    'message': ?message,
    'historyUnconfirmed': ?historyUnconfirmed?.name,
  };
}

int _finalEventCount(Json json) {
  final count = _req<int>(json, 'eventCount');
  if (count < 0) {
    throw RpcException(
      ErrorCode.invalidParams,
      'eventCount must be nonnegative',
    );
  }
  return count;
}

class AgentCloseFailedParams {
  const AgentCloseFailedParams({
    required this.sessionId,
    required this.reason,
    this.message,
    this.historyUnconfirmed,
  });
  factory AgentCloseFailedParams.fromJson(Json json) => AgentCloseFailedParams(
    sessionId: _req<String>(json, 'sessionId'),
    reason: _req<String>(json, 'reason'),
    message: _opt<String>(json, 'message'),
    historyUnconfirmed: _ompHistoryWarning(json),
  );
  final String sessionId;
  final String reason;
  final String? message;
  final OmpHistoryWarning? historyUnconfirmed;
  Json toJson() => {
    'sessionId': sessionId,
    'reason': reason,
    'message': ?message,
    'historyUnconfirmed': ?historyUnconfirmed?.name,
  };
}

// --- app/quit, app/previousExit -------------------------------------------

/// How the immediately previous host instance ended (design D5): [quit] when
/// the desktop announced a quit before closing the connection, [unexpected]
/// for any other end, [none] when there was no earlier instance or its row
/// could not be read.
enum PreviousExitKind { quit, unexpected, none }

/// The `app/previousExit` result: the snapshot the host took at lock time,
/// before reconciliation.
class PreviousExitResult {
  const PreviousExitResult({required this.kind, this.openedAt});

  factory PreviousExitResult.fromJson(Json json) {
    final opened = _opt<String>(json, 'openedAt');
    final DateTime? openedAt = opened == null
        ? null
        : DateTime.tryParse(opened);
    if (opened != null && openedAt == null) {
      throw RpcException(ErrorCode.invalidParams, 'invalid "openedAt"');
    }
    return PreviousExitResult(
      kind: _enum(PreviousExitKind.values, json, 'kind'),
      openedAt: openedAt,
    );
  }

  final PreviousExitKind kind;

  /// When the previous instance started; null for [PreviousExitKind.none].
  final DateTime? openedAt;

  Json toJson() => {
    'kind': kind.name,
    if (openedAt != null) 'openedAt': openedAt!.toUtc().toIso8601String(),
  };
}

RpcException adapterStartFailed(String stage, String detail) => RpcException(
  ErrorCode.adapterStartFailed,
  detail,
  {'stage': stage, 'detail': detail},
);

/// `data.reason` remains the protocol error. The continuation subreason is
/// [resumeReason], shared with [AgentExitedParams].
RpcException resumeUnavailable(String resumeReason, {String? detail}) =>
    RpcException(ErrorCode.resumeUnavailable, detail ?? '', {
      'resumeReason': resumeReason,
      'detail': ?detail,
    });
