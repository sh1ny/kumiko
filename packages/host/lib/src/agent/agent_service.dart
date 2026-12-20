import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:domain/domain.dart'
    show ManagedArgumentConflict, matchManagedArguments;
import 'package:host_protocol/host_protocol.dart';
import 'package:path/path.dart' as p;
import 'package:process_containment/process_containment.dart';
import 'package:sqlite3/sqlite3.dart';

import '../host_options.dart';
import '../settler.dart';
import '../store/store.dart';
import '../unit_manager.dart';
import '../workspace_service.dart';
import '../workspace_resolver.dart';
import 'acp/acp_client.dart';
import 'codex/codex_auth_signal.dart';
import 'codex/codex_client.dart';
import 'codex/version_probe.dart';
import 'codex/native_home_audit.dart';
import 'tool_file_audit.dart';
import 'runtime_driver.dart';
import 'agent_session.dart';
import 'agent_outbound.dart';
import 'desktop_ids.dart';
import 'adapter_detector.dart';
import 'draft_store.dart';
import 'executable_resolver.dart';
import 'native_version_probe.dart';
import 'omp/omp_client.dart';
import 'omp/omp_driver.dart';
import 'omp/omp_session_file.dart';
import 'transcript_record.dart';
import 'omp/version_probe.dart';
import 'qualification.dart';
import 'qualified_adapters.dart';
import 'runtime_profile_service.dart';
import 'tools/tool_catalog.dart';
import 'tools/tool_endpoint.dart';
import 'tools/tool_service.dart';
import 'tool_secret_redaction.dart';
import 'startup_diagnostics.dart';

/// The captured execution target is never derived again from desktop focus or
/// a mutable workspace row. Continue will compare this durable identity.
class AgentTarget {
  const AgentTarget({
    required this.workspaceId,
    required this.path,
    required this.identity,
    this.host = 'local',
  });
  final String? workspaceId;
  final String path;
  final String identity;
  final String host;
}

/// One native reference only; conversation data never crosses the Store seam.
class AgentSessionRecord {
  const AgentSessionRecord({
    required this.id,
    required this.runtimeKind,
    required this.runtimeProfileId,
    required this.adapter,
    required this.nativeSessionId,
    required this.target,
    required this.createdAt,
    required this.updatedAt,
    this.ompSessionFile,
    this.historyUnconfirmed,
  });
  final String id;
  final String runtimeKind;
  final String? runtimeProfileId;
  final AgentAdapter adapter;
  final String nativeSessionId;
  final AgentTarget target;
  final String createdAt;
  final String updatedAt;
  final String? ompSessionFile;
  final String? historyUnconfirmed;
}

class _StderrRing {
  final _bytes = Uint8List(64 * 1024);
  int _next = 0;
  int _length = 0;
  void add(List<int> bytes) {
    var from = bytes.length > _bytes.length ? bytes.length - _bytes.length : 0;
    while (from < bytes.length) {
      final n = min(bytes.length - from, _bytes.length - _next);
      _bytes.setRange(_next, _next + n, bytes, from);
      _next = (_next + n) % _bytes.length;
      _length = min(_length + n, _bytes.length);
      from += n;
    }
  }

  String tail() {
    final count = min(_length, 4096);
    final bytes = Uint8List(count);
    final start = (_next - count + _bytes.length) % _bytes.length;
    final first = min(count, _bytes.length - start);
    bytes.setRange(0, first, _bytes, start);
    if (first < count) {
      bytes.setRange(first, count, _bytes);
    }
    var boundary = 0;
    while (boundary < count && (bytes[boundary] & 0xc0) == 0x80) {
      boundary++;
    }
    return clampUtf8(
      utf8.decode(Uint8List.sublistView(bytes, boundary), allowMalformed: true),
      4096,
    );
  }
}

/// The client and stderr subscription own the caller-owned pipes even after
/// UnitManager removes its live handle. Failed cleanup retains this owner until
/// containment is confirmed settled, not merely until its leader exits.
class _AgentIO {
  _AgentIO(
    this.launch, {
    String? codexVersion,
    String? ompVersion,
    required String runId,
    required Iterable<String> Function() ompToolSecrets,
    List<(String, String, List<String>)> qualified = qualifiedAdapters,
    Set<CodexAuthSignal> authSignals = const {},
    PermissionLevel? codexPermissions,
    String? codexModel,
    ReasoningEffort? codexEffort,
  }) : client = ompVersion != null
           ? OmpRuntimeDriver(
               OmpClient(
                 input: launch.pipes!.stdout,
                 write: launch.pipes!.stdin.write,
               ),
               ompVersion,
               runId: runId,
               toolSecrets: ompToolSecrets,
             )
           : codexVersion == null
           ? AcpRuntimeDriver(
               AcpClient.pipes(launch.pipes!),
               qualified: qualified,
             )
           : CodexRuntimeDriver(
               CodexClient.pipes(launch.pipes!),
               codexVersion,
               authSignals: authSignals,
               permissions: codexPermissions,
               model: codexModel,
               effort: codexEffort,
             ) {
    errors = launch.pipes!.stderr.listen(
      stderr.add,
      onDone: () {
        if (!errorsDone.isCompleted) errorsDone.complete();
      },
      onError: (Object _) {
        if (!errorsDone.isCompleted) errorsDone.complete();
      },
    );
    launch.unit.exitCode.then((value) => status = value).ignore();
  }
  final UnitLaunch launch;
  final RuntimeDriver client;
  final stderr = _StderrRing();
  final errorsDone = Completer<void>();
  late final StreamSubscription<Uint8List> errors;
  int? status;
  Future<UnitOutcome>? ending;
  Future<void>? disposal;
}

/// Only this queue sits between ACP normalization and ChannelWriter. Per-event
/// admission bounds escaping expansion without materializing the whole line.
/// It gates the next ACP line at 1 MiB; overshoot is at most one bounded event.
/// ACP has released its large-line permit before this consumer can pause.
class AgentEventRelay {
  AgentEventRelay({this.onPauseChanged, this.startBatchTimer = Timer.new});
  final Timer Function(Duration, void Function()) startBatchTimer;
  final void Function(bool paused)? onPauseChanged;
  final Queue<Uint8List> _queue = Queue();
  static const _queueLimit = 1024 * 1024;
  TranscriptText? _text;
  StringBuffer? _continuedText;
  int _textBytes = 0;
  Timer? _textDeadline;
  int _bytes = 0;
  int _reserved = 0;
  int get reservedBytes => _reserved;
  bool reserveEarly(int bytes) {
    if (bytes < 0 || _bytes + _reserved + bytes > _queueLimit) return false;
    _reserved += bytes;
    return true;
  }

  void releaseEarly(int bytes) {
    _reserved = max(0, _reserved - bytes);
    if (_bytes + _reserved < _queueLimit) _wake();
  }

  Future<void> enqueueReserved(RuntimeDelivery delivery) async {
    // A delivery without records passes the test hold: the session queues
    // deliveries in order, so a held empty one would stop the record a test
    // waits for.
    if (delivery.bytes > 0) {
      _noteHeld();
      await _held();
    }
    if (_closed || _sealed) {
      delivery.release();
      return;
    }
    delivery.release();
    for (final record in delivery.admitRecords()) {
      _append(record);
    }
    await _admit();
  }

  int _offset = 0;
  Future<void>? _lastWrite;
  ChannelWriter? _writer;
  Completer<void>? _space;
  bool _pumping = false;
  bool _closed = false;
  bool _sealed = false;
  int _eventCount = 0;
  int get eventCount => _eventCount;
  void Function(Object)? onFailure;
  bool _paused = false;
  bool get isPaused => _paused;
  int get queuedBytes => _bytes;
  int get channelQueuedBytes => _writer?.queuedBytes ?? 0;
  int get channelSentBytes => _writer?.sentBytes ?? 0;

  Completer<void>? _testPause;

  Future<void> _waitForPauseForTesting() {
    if (_paused) return Future.value();
    if (_closed || _sealed) {
      throw RpcException(ErrorCode.unknownSession, 'agent relay has ended');
    }
    return (_testPause ??= Completer<void>()).future;
  }

  void _endTestPauseWait() {
    final waiter = _testPause;
    _testPause = null;
    waiter?.completeError(
      RpcException(
        ErrorCode.unknownSession,
        'agent relay ended before pausing',
      ),
    );
  }

  void _pause(bool value) {
    if (_paused == value) return;
    _paused = value;
    onPauseChanged?.call(value);
    if (value) {
      final waiter = _testPause;
      _testPause = null;
      waiter?.complete();
    }
  }

  /// Holds every record that arrives after [holdForTesting] ([enqueue] and
  /// [enqueueReserved]) before it is mapped and queued, until
  /// [releaseForTesting]; null unless a test holds the relay. A delivery
  /// without records is not held.
  Completer<void>? _testHold;

  void holdForTesting() => _testHold ??= Completer<void>();

  /// Whether records reached the held relay.
  bool _deliveryHeld = false;
  Completer<void>? _heldDelivery;

  void _noteHeld() {
    if (_testHold case final hold? when !hold.isCompleted) {
      _heldDelivery?.complete();
      _heldDelivery = null;
      _deliveryHeld = true;
    }
  }

  /// Completes once records wait in the test hold: the host has read and
  /// admitted them, before mapping.
  Future<void> waitDeliveryHeldForTesting() {
    if (_deliveryHeld) return Future.value();
    if (_closed || _sealed) {
      throw RpcException(ErrorCode.unknownSession, 'agent relay has ended');
    }
    if (_testHold == null) {
      throw RpcException(ErrorCode.invalidParams, 'agent relay is not held');
    }
    return (_heldDelivery ??= Completer<void>()).future;
  }

  void releaseForTesting() {
    if (_testHold case final hold? when !hold.isCompleted) hold.complete();
  }

  Future<void> _held() async {
    if (_testHold case final hold? when !_closed && !_sealed) {
      await hold.future;
    }
  }

  Future<void> _admit() async {
    while (!_closed && !_sealed && _bytes + _reserved >= _queueLimit) {
      _pause(true);
      await (_space ??= Completer<void>()).future;
    }
    _pause(false);
  }

  Future<void> enqueue(Iterable<TranscriptRecord> records) async {
    if (_closed || _sealed) return;
    _noteHeld();
    await _held();
    if (_closed || _sealed) return;
    for (final record in records) {
      await _admit();
      if (_closed || _sealed) return;
      _append(record);
    }
    // Completing enqueue permits the runtime to read its next line. Do not complete
    // while this queue is full, even if the current line had just one event.
    await _admit();
  }

  /// Maps a record's runtime ids as the desktop receives them; every record
  /// passes it before it is queued.
  Iterable<TranscriptRecord> Function(TranscriptRecord) toDesktop = _asIs;
  static Iterable<TranscriptRecord> _asIs(TranscriptRecord record) => [record];

  void _append(TranscriptRecord queued) {
    for (final record in toDesktop(queued)) {
      _appendMapped(record);
    }
  }

  void _appendMapped(TranscriptRecord record) {
    if (record is! TranscriptText) {
      flushText();
      _addLine(record.encode());
      return;
    }
    final previous = _text;
    if (previous != null &&
        previous.identity == record.identity &&
        previous.overhead + _textBytes + record.textBytes <=
            TranscriptText.limit) {
      (_continuedText ??= StringBuffer(
        previous.event.text!,
      )).write(record.event.text!);
      _textBytes += record.textBytes;
      _bytes += record.textBytes;
    } else {
      flushText();
      _text = record;
      _textBytes = record.textBytes;
      _bytes += record.bytes;
      _textDeadline = startBatchTimer(
        const Duration(milliseconds: 32),
        flushText,
      );
    }
    if (_text!.overhead + _textBytes == TranscriptText.limit) flushText();
  }

  /// Admission, not transport delivery: the pending bytes already count
  /// against this relay. Safe even if the desktop is withholding credit.
  void flushText() {
    final text = _text;
    if (text == null) return;
    _textDeadline?.cancel();
    _textDeadline = null;
    _bytes -= text.overhead + _textBytes;
    final line = text.encodeText(
      _continuedText?.toString() ?? text.event.text!,
    );
    _text = null;
    _continuedText = null;
    _textBytes = 0;
    _addLine(line);
    if (_bytes + _reserved < _queueLimit) _wake();
  }

  void _addLine(Uint8List line) {
    _queue.add(line);
    _bytes += line.length;
    _eventCount++;
    _pump();
  }

  /// OMP Continue does not admit Send before replay crosses the channel.
  Future<void> flush() async {
    flushText();
    while (!_closed && !_sealed && _queue.isNotEmpty) {
      await (_space ??= Completer<void>()).future;
    }
    if (!_closed && !_sealed) await _lastWrite;
  }

  void attach(ChannelWriter writer) {
    _writer = writer;
    _pump();
  }

  void _wake() {
    final space = _space;
    _space = null;
    space?.complete();
  }

  void _pump() {
    if (_closed || _pumping || _writer == null || _queue.isEmpty) return;
    _pumping = true;
    unawaited(_run());
  }

  Future<void> _run() async {
    final writer = _writer!;
    try {
      while (!_closed && _queue.isNotEmpty) {
        await writer.ready;
        if (_closed) return;
        final line = _queue.first;
        final count = min(writer.room, line.length - _offset);
        // This fits the writer's window now: no waiting write retains an
        // additional event buffer outside our byte accounting.
        final write = writer.write(
          Uint8List.sublistView(line, _offset, _offset + count),
        );
        _lastWrite = write;
        write.then<void>(
          (_) {},
          onError: (Object error, StackTrace stack) {
            if (!_closed) onFailure?.call(error);
          },
        );
        _offset += count;
        _bytes -= count;
        if (_offset == line.length) {
          _queue.removeFirst();
          _offset = 0;
        }
        if (_bytes < _queueLimit) _wake();
      }
    } on Object catch (error) {
      if (!_closed) onFailure?.call(error);
    } finally {
      _pumping = false;
    }
  }

  /// Freeze the final accepted-record count without discarding queued output.
  /// A failed producer may have an admission waiting for room; it owns no
  /// accepted record until insertion into the queue above.
  void seal() {
    flushText();
    _sealed = true;
    releaseForTesting();
    _endTestPauseWait();
    _pause(false);
    _wake();
  }

  void close() {
    _closed = true;
    releaseForTesting();
    _endTestPauseWait();
    _textDeadline?.cancel();
    _textDeadline = null;
    _text = null;
    _continuedText = null;
    _textBytes = 0;
    _queue.clear();
    _offset = 0;
    _bytes = 0;
    _pause(false);
    _wake();
  }
}

enum _SettingsFailureKind {
  refused('refused'),
  otherValue('other-value'),
  missingOption('missing-option'),
  malformed('malformed'),
  timeout('timeout'),
  exited('exited');

  const _SettingsFailureKind(this.wire);
  final String wire;
}

final class _SettingsFailure implements Exception {
  const _SettingsFailure(this.field, this.kind, [this.detail]);
  final ManagedProfileField field;
  final _SettingsFailureKind kind;
  final String? detail;

  String get message => kind == _SettingsFailureKind.exited
      ? 'Adapter exited while applying ${field.label}.'
      : '${field.label}: ${kind.wire}${detail == null ? '' : ': $detail'}';
}

ManagedProfileField _fieldForSetting(String id) => switch (id) {
  'model' => ManagedProfileField.model,
  'effort' => ManagedProfileField.reasoningEffort,
  _ => ManagedProfileField.permissions,
};

class _Agent {
  _Agent({
    required this.record,
    required this.io,
    required this.reservation,
    required this.runId,
    required this.runSettings,
    this.mode,
    this.grant,
    this.mcpServers = const [],
  }) : restoring = mode != null;
  final AgentSessionRecord record;
  final _AgentIO io;
  final ChannelReservation reservation;
  final String runId;
  final AgentContinueMode? mode;
  final AgentRunSettings runSettings;
  ManagedProfileField? settingsPhase;
  bool get needsSettings =>
      io.client.acp != null && runSettings.settings is RuntimeSettingsApplied;

  /// This run's tool grant, revoked when the run ends; null without an endpoint.
  final ToolGrant? grant;

  /// The `mcpServers` list every session request of this run carries.
  final List<Json> mcpServers;
  bool restoring;
  final relay = AgentEventRelay();

  /// This run's desktop id mapping.
  late final DesktopIds ids;
  late final AgentSession session;
  Timer? attachTimer;
  bool attached = false;
  bool ending = false;
  bool closeRequested = false;
  Future<OmpHistoryWarning?>? ompGrace;
  bool ompCloseRecorded = false;
  OmpHistoryWarning? ompHistoryWarning;

  /// A prompt is committing its draft removal; no second prompt starts.
  bool sending = false;
  bool exited = false;
  bool closeFailed = false;
  bool consumerClosed = false;
  bool callbacks = true;
  AgentExitedParams? exitNotification;
  int get channel => reservation.ids.single;
}

/// Contained execution and transport owner; AgentSession remains the sole
/// turn/permission/Stop state writer. Cleanup and launch gating remain wholly
/// in the existing UnitManager/Settler/ledger, shared with terminals.
class AgentService {
  AgentService({
    required this.connection,
    required this.profileDirectory,
    required this.units,
    required this.workspaces,
    required this.profiles,
    required this.store,
    required this.options,
    required this.tools,
    required this.drafts,
    this.qualifiedAdaptersOverride,
    this.toolDeliveryFailuresOverride,
  }) {
    drafts.onAvailable = _draftStoreReady;
  }
  final AgentOutbound connection;

  /// Maps runtime ids in agent messages that belong to no run. Each run
  /// has its own mapper, [idsFor], for everything that belongs to it.
  late final _serviceIds = DesktopIds(
    () => _secretsFor(null),
    markCutItems: () => _transcriptFields,
  );

  /// The desktop id mapping of the run [sessionId], or the service's own when
  /// no run has that id. Every agent RPC request and result passes it.
  DesktopIds idsFor(Object? sessionId) =>
      _agents[sessionId]?.ids ?? _serviceIds;

  /// The one path of every agent notification to the desktop.
  void _send(DesktopIds ids, String method, Json params) =>
      connection.notify(ids, method, params);
  final Directory profileDirectory;
  final UnitManager units;
  final WorkspaceService workspaces;
  final RuntimeProfileService profiles;
  final Store store;
  final HostOptions options;
  final List<(String, String, List<String>)>? qualifiedAdaptersOverride;
  final ToolService tools;

  /// Unsent composer drafts; the worker behind it never blocks this isolate.
  final DraftStore drafts;
  final List<(String, String, String)>? toolDeliveryFailuresOverride;
  late final _executables = LaunchExecutableResolver(
    faults: workspaces.resolver.faults,
    timeout: options.resolveTimeout,
  );
  final _starting = <WorkspaceAdmission>{};
  final _continuing = <String, String?>{};
  final _agents = <String, _Agent>{};
  final _io = <_AgentIO>{};
  final _random = Random.secure();
  bool _disposed = false;

  /// Live grants, and the secrets of the most recently revoked ones: every
  /// one is redacted from adapter stderr before it leaves the host.
  final _grants = <ToolGrant>{};
  final _revokedSecrets = Queue<String>();

  void _revoke(ToolGrant? grant) {
    if (grant == null || !_grants.remove(grant)) return;
    _revokedSecrets.add(grant.secret);
    while (_revokedSecrets.length > options.revokedSecretsKept) {
      _revokedSecrets.removeFirst();
    }
    grant.revoke();
  }

  /// Redacts every live and recently revoked secret, and always [own]: the
  /// run's own grant is revoked before its diagnostics are built, and other
  /// revocations may meanwhile have evicted it from the recent ones.
  String _redact(String text, [ToolGrant? own]) {
    return redactToolSecrets(text, _secretsFor(own));
  }

  /// Whether this desktop negotiated agent-transcript-v1, which gates the
  /// normalized tool fields on every route.
  bool get _transcriptFields =>
      connection.negotiated?.capabilities.contains(
        Capability.agentTranscriptV1,
      ) ??
      false;

  /// Every secret [_redact] removes: the run's own, live and kept revoked.
  List<String> _secretsFor(ToolGrant? own) => [
    ?own?.secret,
    for (final g in _grants) g.secret,
    ..._revokedSecrets,
  ];

  /// Read only on demand by the test extension; no transcript or new counters.
  Json snapshot() => {
    for (final entry in _agents.entries)
      entry.key: {
        'ending': entry.value.ending,
        'hasGrant': entry.value.grant?.isLive ?? false,
        'paused': entry.value.relay.isPaused,
        'queuedBytes': entry.value.relay.queuedBytes,
        'reservedBytes': entry.value.relay.reservedBytes,
        'channelQueuedBytes': entry.value.relay.channelQueuedBytes,
        'channelSentBytes': entry.value.relay.channelSentBytes,
        'largeLineOwned': entry.value.io.client.largeLineOwned,
        'largeLineWaiting': entry.value.io.client.largeLineWaiting,
      },
  };

  /// The test entry point can observe backpressure without polling or sleeping.
  /// Holds the run's records from now on, before they are mapped and queued,
  /// until [releaseRelayForTesting] (tests only).
  void holdRelayForTesting(String sessionId) {
    final a = _agents[sessionId];
    if (a == null) throw RpcException(ErrorCode.unknownSession, 'no agent run');
    a.relay.holdForTesting();
  }

  /// Lets a held relay map and queue its records (tests only).
  void releaseRelayForTesting(String sessionId) {
    final a = _agents[sessionId];
    if (a == null) throw RpcException(ErrorCode.unknownSession, 'no agent run');
    a.relay.releaseForTesting();
  }

  /// Completes once records wait in the run's held relay (tests only).
  Future<void> waitForRelayHeldForTesting(String sessionId) {
    final a = _agents[sessionId];
    if (a == null) throw RpcException(ErrorCode.unknownSession, 'no agent run');
    return a.relay.waitDeliveryHeldForTesting();
  }

  Future<void> waitForRelayPauseForTesting(String sessionId) {
    final a = _agents[sessionId];
    if (a == null) throw RpcException(ErrorCode.unknownSession, 'no agent run');
    return a.relay._waitForPauseForTesting();
  }

  /// Passive test-build diagnostic; the release host exposes no test method.
  /// Only counts are returned, including when a canary deliberately fails.
  Future<Json> auditToolFilesForTesting(
    String sessionId,
    List<String> roots,
  ) async {
    _toolAuditStarted = true;
    final a = _agents[sessionId];
    final secret = a?.grant?.secret;
    if (a == null || secret == null || roots.isEmpty || roots.length > 4) {
      throw RpcException(ErrorCode.invalidParams, 'invalid test secret scan');
    }
    final profileRoot = await profileDirectory.resolveSymbolicLinks();
    final allowed = [
      profileRoot,
      await Directory(a.record.target.path).resolveSymbolicLinks(),
    ];
    final nativeAudit = _nativeHomeAudit;
    // The native home is held in canonical form, so each root is compared
    // in that form too (macOS reaches its temp folder through /var). A root
    // that is itself a link is never resolved: the scan below refuses it.
    Future<bool> isNativeHome(String root) async {
      try {
        if (await FileSystemEntity.type(root, followLinks: false) !=
            FileSystemEntityType.directory) {
          return false;
        }
        return p.equals(
          await Directory(root).resolveSymbolicLinks(),
          nativeAudit!.home,
        );
      } on FileSystemException {
        return false;
      }
    }

    var namesNativeHome = false;
    if (nativeAudit != null) {
      for (final root in roots) {
        if (await isNativeHome(root)) namesNativeHome = true;
      }
    }
    if (nativeAudit != null && namesNativeHome) {
      final driver = a.io.client;
      if (driver is! CodexRuntimeDriver || !a.ending) {
        throw RpcException(
          ErrorCode.invalidParams,
          'native audit requires a closed native run',
        );
      }
      final identity = await driver.client.initialize();
      final actualHome = identity.codexHome == null
          ? null
          : await Directory(identity.codexHome!).resolveSymbolicLinks();
      if (actualHome == null || !p.equals(actualHome, nativeAudit.home)) {
        throw RpcException(
          ErrorCode.invalidParams,
          'native audit home differs from initialized run',
        );
      }
      allowed.add(nativeAudit.home);
    }
    var errorCount = 0;
    final rootCategories = <String, int>{'nonDirectory': 0, 'metadataIo': 0};
    final rootIoErrors = AuditIoErrorCounts();
    var includedNative = false;
    final candidates = <String>[];
    for (final root in roots) {
      String canonical;
      try {
        if (await FileSystemEntity.type(root, followLinks: false) !=
            FileSystemEntityType.directory) {
          errorCount++;
          rootCategories['nonDirectory'] = rootCategories['nonDirectory']! + 1;
          continue;
        }
        canonical = await Directory(root).resolveSymbolicLinks();
      } on FileSystemException catch (error) {
        errorCount++;
        rootCategories['metadataIo'] = rootCategories['metadataIo']! + 1;
        rootIoErrors.record(error);
        continue;
      }
      if (!allowed.any(
        (base) => p.equals(base, canonical) || p.isWithin(base, canonical),
      )) {
        throw RpcException(
          ErrorCode.invalidParams,
          'test secret scan must stay in the run target or host profile',
        );
      }
      if (nativeAudit != null && p.equals(canonical, nativeAudit.home)) {
        includedNative = true;
        final (files, errors) = await nativeAudit.changedFiles();
        errorCount += errors;
        candidates.addAll(files.map((file) => file.path));
      } else {
        candidates.add(canonical);
      }
    }
    final result = await ToolFileAudit(budget: _toolAuditBudget).scan(
      candidates,
      secret,
      // The host's own POSIX tool endpoint lives in the profile.
      hostSockets: {
        if (!Platform.isWindows) p.join(profileRoot, ToolEndpoint.socketName),
      },
    );
    result['nativeSelection'] = _nativeSelection.wire;
    result['errorCount'] = (result['errorCount']! as int) + errorCount;
    result['complete'] = result['errorCount'] == 0;
    result['rootErrorCategories'] = rootCategories;
    result['rootIoErrorCategories'] = Map<String, int>.of(rootIoErrors.counts);
    if (includedNative && nativeAudit != null) {
      result['nativeErrorCategories'] = nativeAudit.errorCategories;
      result['nativeBaselineErrorCategories'] =
          nativeAudit.baselineErrorCategories;
      result['nativeIoErrorCategories'] = nativeAudit.ioErrorCategories;
      result['nativeBaselineIoErrorCategories'] =
          nativeAudit.baselineIoErrorCategories;
      result['nativeUnknownArtifactCategories'] =
          nativeAudit.unknownArtifactCategories;
      if (_nativeSelection != NativeSelection.legacy) {
        result['nativeSelectionCounters'] = nativeAudit.selectionCounters;
        result['nativeDetectorLimits'] = nativeAudit.detectorLimits;
      }
    }
    return result;
  }

  NativeHomeAudit? _nativeHomeAudit;
  AuditBudget _toolAuditBudget = AuditBudget.defaults;
  NativeSelection _nativeSelection = NativeSelection.legacy;
  bool _toolAuditPrepared = false;
  bool _toolAuditStarted = false;
  bool _toolAuditRunStarted = false;

  /// The test entrypoint supplies one immutable opt-in home before any native
  /// run. No production RPC reaches this diagnostic or accepts audit roots.
  Future<Json> prepareNativeHomeAuditForTesting(
    String home, {
    String auditProfile = 'default',
    String nativeSelection = 'legacy',
  }) async {
    final AuditBudget budget;
    final NativeSelection selection;
    try {
      budget = AuditBudget.named(auditProfile);
      selection = NativeSelection.named(nativeSelection);
    } on FormatException {
      throw RpcException(
        ErrorCode.invalidParams,
        'invalid audit profile or native selection',
      );
    }
    if (_toolAuditPrepared ||
        _toolAuditStarted ||
        _toolAuditRunStarted ||
        _nativeHomeAudit != null ||
        _agents.isNotEmpty ||
        units.live.isNotEmpty) {
      throw RpcException(
        ErrorCode.invalidParams,
        'native audit preparation must precede runs',
      );
    }
    _toolAuditPrepared = true;
    _toolAuditBudget = budget;
    _nativeSelection = selection;
    final audit = _nativeHomeAudit = await NativeHomeAudit.prepare(
      home,
      selection: selection,
    );
    // Counters only: no names, paths or contents. An incomplete wider baseline
    // stays bound (preparation is once-only), so no caller can fall back.
    return {
      ...budget.echo,
      'nativeSelection': selection.wire,
      'complete': audit.complete,
      'baselineComplete': audit.complete,
      'baselineErrorCount': audit.baselineErrorCount,
      // Fixed category keys with integer counts, so an incomplete baseline
      // can be diagnosed without names or paths.
      'baselineErrorCategories': audit.baselineErrorCategories,
      'baselineIoErrorCategories': audit.baselineIoErrorCategories,
      'files': audit.before.length,
    };
  }

  String _newId() {
    final bytes = List<int>.generate(16, (_) => _random.nextInt(256));
    bytes[6] = (bytes[6] & 15) | 64;
    bytes[8] = (bytes[8] & 63) | 128;
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  void _available() {
    if (_disposed || units.shuttingDown) {
      throw RpcException(ErrorCode.shuttingDown, 'the host is shutting down');
    }
  }

  _Agent _require(String id, {bool allowExited = false}) {
    final a = _agents[id];
    if (a == null || (!allowExited && (a.exited || a.closeFailed))) {
      throw RpcException(
        ErrorCode.unknownSession,
        'there is no live agent session $id',
        {'sessionId': id},
      );
    }
    return a;
  }

  bool _current(_Agent a) =>
      !_disposed && a.callbacks && identical(_agents[a.record.id], a);
  void _notify(_Agent a, String method, Json params) {
    if (_current(a)) _send(a.ids, method, params);
  }

  bool get settingsPaused =>
      _agents.values.any((a) => a.io.client.acp?.settingsPaused == true);

  bool usesWorkspace(String id) =>
      _starting.any((a) => a.record.id == id) ||
      _continuing.containsValue(id) ||
      _agents.values.any((a) => !a.exited && a.record.target.workspaceId == id);

  bool get _codexSettingsPeer => connection.negotiated!.capabilities.contains(
    Capability.codexSessionSettings,
  );

  Future<RuntimeProfile?> _defaultProfile(String kind) async {
    final listed = await profiles.list(codexSettings: _codexSettingsPeer);
    final selected = listed.defaultFor(kind);
    if (selected == null || !selected.available) return null;
    for (final profile in listed.profiles) {
      if (profile.id == selected.profileId && profile.runtimeKind == kind) {
        return profile;
      }
    }
    return null;
  }

  RpcException _noRuntimeProfile(String kind) => RpcException(
    ErrorCode.noRuntimeProfile,
    'Choose or add an available $kind runtime profile.',
  );

  Future<AgentStartResult> start(AgentStartParams params) async {
    _toolAuditRunStarted = true;
    _available();
    if (params.workspaceId.isEmpty) {
      throw RpcException(
        ErrorCode.workspaceRequired,
        'an agent needs a workspace',
      );
    }
    final workspace = workspaces.row(params.workspaceId);
    if (workspace == null) {
      throw RpcException(
        ErrorCode.workspaceUnavailable,
        'the selected workspace is unavailable',
        {'workspaceId': params.workspaceId},
      );
    }
    final admission = WorkspaceAdmission(workspaces, workspace);
    _starting.add(admission);
    try {
      return await _start(params, admission);
    } finally {
      _starting.remove(admission);
    }
  }

  Future<AgentStartResult> _start(
    AgentStartParams params,
    WorkspaceAdmission admission,
  ) async {
    final workspace = admission.record;
    final resolved = await workspaces.resolver.resolve(
      workspace.path,
      queue: false,
    );
    _available();
    if (resolved is ResolveBusy || resolved is ResolveStarved) {
      throw RpcException(ErrorCode.busy, 'workspace resolution is busy');
    }
    if (resolved is! ResolveFound) {
      throw RpcException(
        ErrorCode.workspaceUnavailable,
        'the selected workspace is unavailable',
        {'workspaceId': params.workspaceId},
      );
    }
    final target = AgentTarget(
      workspaceId: workspace.id,
      path: resolved.directory.realPath,
      identity: resolved.directory.id,
    );
    final kind = params.runtimeKind ?? 'claude-code';
    final wanted = params.runtimeProfileId;
    final profile = wanted == null
        ? await _defaultProfile(kind)
        : await profiles.find(wanted);
    if (profile == null ||
        (params.runtimeKind != null && profile.runtimeKind != kind)) {
      throw _noRuntimeProfile(kind);
    }
    final (a, adapter, claims) = await _open(
      target,
      profile,
      admission: admission,
      startAnyway: params.startAnyway,
    );
    return AgentStartResult(
      sessionId: a.record.id,
      eventChannel: a.channel,
      adapter: adapter,
      capabilities: claims.capabilities,
      tools: a.session.tools,
    );
  }

  RpcException _resumeUnavailable(
    String reason,
    String message, {
    AgentTools? tools,
  }) => RpcException(ErrorCode.resumeUnavailable, message, {
    'resumeReason': reason,
    'tools': ?tools?.toJson(),
  });

  AgentSessionRecord? _record(String id) {
    try {
      final rows = store.select('SELECT * FROM agent_session WHERE id = ?', [
        id,
      ]);
      if (rows.isEmpty) return null;
      final r = rows.single;
      return AgentSessionRecord(
        id: r['id'] as String,
        runtimeKind: r['runtime_kind'] as String,
        runtimeProfileId: r['runtime_profile_id'] as String?,
        adapter: AgentAdapter(
          name: r['adapter_name'] as String,
          version: r['adapter_version'] as String,
        ),
        nativeSessionId: r['native_session_id'] as String,
        target: AgentTarget(
          workspaceId: r['workspace_id'] as String?,
          host: r['target_host'] as String,
          path: r['target_path'] as String,
          identity: r['target_identity'] as String,
        ),
        createdAt: r['created_at'] as String,
        updatedAt: r['updated_at'] as String,
        ompSessionFile: r['omp_session_file'] as String?,
        historyUnconfirmed: r['omp_history_unconfirmed'] as String?,
      );
    } on SqliteException {
      throw RpcException(
        ErrorCode.storeError,
        'could not read the saved agent session reference',
      );
    }
  }

  Future<AgentRecordsResult> records(AgentRecordsParams params) async {
    _available();
    if (params.sessionIds.length > maxAgentRecordIds) {
      throw RpcException(
        ErrorCode.invalidParams,
        'at most $maxAgentRecordIds session ids',
      );
    }
    // Start each check without queueing: the shared resolver admits at most
    // four calls, including timed-out calls that still own their slots. A batch
    // cannot multiply the timeout by its number of saved panes.
    final records = await Future.wait([
      for (final id in params.sessionIds.toSet()) _inspectRecord(id),
    ]);
    return fitRecords(records, budget: recordsAnswerBudget);
  }

  Future<MapEntry<String, AgentRecord>> _inspectRecord(String id) async {
    final record = _record(id);
    final result = record == null
        ? null
        : await workspaces.resolver.resolve(record.target.path, queue: false);
    final omp = record?.runtimeKind == 'omp' && _ompHistoryPeer;
    return MapEntry(
      id,
      AgentRecord(
        known: record != null,
        targetPath: record?.target.path,
        adapterVersion: record?.adapter.version,
        continueUnavailable: omp && record!.ompSessionFile == null
            ? ompLocatorUnavailable
            : null,
        historyUnconfirmed: omp ? record!.historyUnconfirmed : null,
        workspace: record?.target.workspaceId,
        workspaceAvailable:
            result is ResolveFound &&
            result.directory.id == record!.target.identity,
      ),
    );
  }

  bool get _ompHistoryPeer =>
      connection.negotiated?.capabilities.contains(Capability.ompHistory) ==
      true;

  Future<void> _checkContinueTarget(AgentTarget saved) async {
    final result = await workspaces.resolver.resolve(saved.path, queue: false);
    final ResolvedDirectory target;
    switch (result) {
      case ResolveFound(:final directory):
        target = directory;
      case ResolveMissing():
        throw _resumeUnavailable(
          'target-missing',
          'the saved session target is missing',
        );
      case ResolveTimedOut():
        throw _resumeUnavailable(
          'target-missing',
          'the saved session target did not answer in time',
        );
      case ResolveBusy() || ResolveStarved():
        throw RpcException(
          ErrorCode.busy,
          'the host is resolving too many folders',
        );
    }
    if (target.id != saved.identity) {
      throw _resumeUnavailable(
        'target-changed',
        'the saved session target has changed',
      );
    }
    if (units.ledger.isUnresolved(identity: saved.identity, path: saved.path)) {
      throw _resumeUnavailable(
        'cleanup-unresolved',
        'cleanup of the saved session target is unresolved',
      );
    }
  }

  Future<AgentContinueResult> continueSession(
    AgentContinueParams params,
  ) async {
    _toolAuditRunStarted = true;
    _available();
    final record = _record(params.sessionId);
    if (record == null) {
      throw _resumeUnavailable(
        'unknown-record',
        'the saved session is unknown',
      );
    }
    if (record.runtimeKind == 'omp') {
      requireOmpCapabilities(connection.negotiated!.capabilities);
      if (!_ompHistoryPeer) {
        throw RpcException(
          ErrorCode.methodNotAvailable,
          'OMP Continue requires omp-history',
        );
      }
      if (ompSessionPath(record.ompSessionFile) == null) {
        throw _resumeUnavailable(
          ompLocatorUnavailable,
          'The saved OMP native session file is unavailable.',
        );
      }
    }
    if (record.runtimeKind == 'codex') {
      _requireCodexPeer();
    }
    final previous = _agents[record.id];
    if (_continuing.containsKey(record.id) ||
        (previous != null && !previous.exited)) {
      throw RpcException(
        ErrorCode.turnRunning,
        'the saved session is already open',
        {'sessionId': record.id},
      );
    }
    // Reserve before target resolution's first await. A second request cannot
    // resolve or spawn while this record is being initialized.
    _continuing[record.id] = record.target.workspaceId;
    try {
      // Detached history keeps its original target. Only a still-saved
      // workspace adds a project check; never look up a substitute by path.
      final id = record.target.workspaceId;
      final row = id == null ? null : workspaces.row(id);
      final admission = row == null
          ? null
          : WorkspaceAdmission(workspaces, row);
      await _checkContinueTarget(record.target);
      _available();
      if (previous != null) _forget(previous);
      final wanted = params.runtimeProfileId ?? record.runtimeProfileId;
      var profile = wanted == null ? null : await profiles.find(wanted);
      if (profile?.runtimeKind != record.runtimeKind &&
          params.runtimeProfileId == null) {
        profile = await _defaultProfile(record.runtimeKind);
      }
      if (profile == null || profile.runtimeKind != record.runtimeKind) {
        throw _noRuntimeProfile(record.runtimeKind);
      }
      _available();
      final (a, adapter, claims) = await _open(
        record.target,
        profile,
        admission: admission,
        saved: record,
      );
      return AgentContinueResult(
        eventChannel: a.channel,
        adapter: adapter,
        capabilities: claims.capabilities,
        mode: a.mode!,
        tools: a.session.tools,
      );
    } on RpcException catch (error) {
      if (error.reason != ErrorCode.workspaceUnavailable) rethrow;
      throw _resumeUnavailable(ErrorCode.workspaceUnavailable, error.message);
    } finally {
      _continuing.remove(record.id);
    }
  }

  /// Node-based Claude runtimes need their resolved Node directory on PATH,
  /// including editable copies of detected profiles under a minimal desktop
  /// environment. Keep inherited PATH host-private rather than serializing it
  /// into a bounded profile. Explicit overrides retain their normal authority.
  Map<String, String> _launchEnvironment(
    LaunchPlan plan,
    String executable, {
    String? program,
  }) {
    final profile = plan.profile;
    if (profile.runtimeKind == 'codex') {
      return nativeCodexLaunchEnvironment(profile, executable);
    }
    final overrides = program == null || program == profile.program
        ? plan.env
        : {...plan.env, claudeProgramEnvKey: program};
    if (profile.runtimeKind != 'claude-code') return overrides;
    final windows = Platform.isWindows;
    final name = executable.substring(
      max(executable.lastIndexOf('/'), executable.lastIndexOf('\\')) + 1,
    );
    if (windows ? name.toLowerCase() != 'node.exe' : name != 'node') {
      return overrides;
    }
    for (final key in overrides.keys) {
      if (windows ? key.toUpperCase() == 'PATH' : key == 'PATH') {
        return overrides;
      }
    }
    final inherited =
        Platform.environment['PATH'] ?? Platform.environment['Path'] ?? '';
    final nodeDir = File(executable).parent.path;
    final separator = windows ? ';' : ':';
    return {
      'PATH': '$nodeDir${inherited.isEmpty ? '' : '$separator$inherited'}',
      ...overrides,
    };
  }

  /// Start and Continue share exactly the contained launch, initialization,
  /// reservation, callback ownership and failed-attempt cleanup path. Check
  /// managed arguments before any probe or process; OMP's settings go before
  /// every profile argument on both launch paths (C14).
  Future<(_Agent, AgentAdapter, AdapterClaims)> _open(
    AgentTarget target,
    RuntimeProfile profile, {
    required WorkspaceAdmission? admission,
    AgentSessionRecord? saved,
    bool startAnyway = false,
  }) async {
    if (profile.runtimeKind == 'codex') {
      _requireCodexPeer();
    }
    // Capture one launch plan for Start or Continue (C17). Every later step
    // uses this plan; profile or level edits only affect a future run.
    final codexSettings = profile.runtimeKind == 'codex' && _codexSettingsPeer;
    final plan = profiles.capture(profile, codexSettings: codexSettings);
    final omp = profile.runtimeKind == 'omp';
    for (final match in matchManagedArguments(
      profile.runtimeKind,
      plan.args,
      codexSettings: codexSettings,
    )) {
      final issue = ManagedArgumentConflict(match.argument);
      throw RpcException(
        ErrorCode.runtimeArgumentConflict,
        issue.message,
        issue.data,
      );
    }
    final args = plan.processArgs;
    final resumeFile = omp ? saved?.ompSessionFile : null;
    final incompatible = resumeFile == null
        ? null
        : incompatibleOmpContinueArgument(args);
    if (incompatible != null) {
      throw RpcException(
        ErrorCode.noRuntimeProfile,
        'Choose an OMP RPC profile with compatible Continue options. Not allowed: ${clampUtf8(_redact(incompatible), 256)}.',
        {'resumeReason': 'omp-profile-incompatible'},
      );
    }
    if (omp) requireOmpCapabilities(connection.negotiated!.capabilities);
    if (!supportedRuntimeKinds.contains(profile.runtimeKind)) {
      throw RpcException(
        ErrorCode.invalidProfile,
        'Unsupported runtime kind ${profile.runtimeKind}',
      );
    }
    // Profile detection may have awaited. Continue rechecks through the bounded
    // resolver; UnitManager verifies the captured identity before spawn for both.
    if (saved != null) await _checkContinueTarget(target);
    final executable = await _executables.resolve(profile.executable);
    final command = profile.program;
    final program = command == null
        ? null
        : await _executables.resolve(command);
    final environment = _launchEnvironment(plan, executable, program: program);
    final executableFile = File(executable);
    final identity = await executableFile.stat();
    String? codexVersion;
    String? ompVersion;
    if (omp) {
      try {
        ompVersion = await probeNativeVersion(
          units,
          profileDirectory,
          [
            executable,
            ...(options.ompProbeArgs ?? const ['--version']),
          ],
          options,
          runtimeName: 'OMP',
          parse: (output) => parseOmpVersion(output, requireSettings: true),
          environment: ompProbeEnvironment(Platform.environment),
        );
      } on OmpSettingsVersionException catch (error) {
        throw RpcException(
          ErrorCode.settingsVersionUnsupported,
          error.message,
          {'version': error.version, 'minimum': error.minimum},
        );
      } on NativeVersionProbeException catch (error) {
        throw RpcException(ErrorCode.adapterProtocol, error.message);
      }
      final again = await executableFile.stat();
      if (again.size != identity.size ||
          again.modified != identity.modified ||
          await _executables.resolve(profile.executable) != executable) {
        throw RpcException(
          ErrorCode.adapterProtocol,
          'OMP executable changed after version probe',
        );
      }
    }
    if (profile.runtimeKind == 'codex') {
      try {
        codexVersion = await probeCodexVersion(
          units,
          profileDirectory,
          executable,
          options,
          resolutionEnvironment: environment,
        );
      } on CodexProtocolException catch (e) {
        throw RpcException(ErrorCode.adapterProtocol, e.message);
      }
      final again = await executableFile.stat();
      if (again.size != identity.size ||
          again.modified != identity.modified ||
          await _executables.resolve(profile.executable) != executable) {
        throw RpcException(
          ErrorCode.adapterProtocol,
          'Codex executable changed after version probe',
        );
      }
    }
    if (resumeFile != null) {
      final failure = await workspaces.resolver.inspect<String?>(
        () => probeOmpSessionFile(
          resumeFile,
          saved!.nativeSessionId,
          target.identity,
        ),
        busy: ErrorCode.busy,
        timedOut: ompLocatorUnavailable,
      );
      if (failure == ErrorCode.busy) {
        throw RpcException(
          ErrorCode.busy,
          'The host is resolving too many paths.',
        );
      }
      if (failure != null) {
        throw _resumeUnavailable(
          failure,
          'The saved OMP native session file could not be verified.',
        );
      }
      await _checkContinueTarget(target);
    }
    final permission = codexSettings
        ? (plan.settings as RuntimeSettingsApplied).level
        : null;
    final privateTemp =
        Platform.isWindows &&
        profile.runtimeKind == 'codex' &&
        (permission == PermissionLevel.acceptEdits ||
            permission == PermissionLevel.approveForMe);
    if (privateTemp) await units.codexTemp!.prepare();
    _available();
    final reservation = connection.reserveChannels(1);
    _AgentIO? io;
    ToolGrant? grant;
    String? toolsUnavailableReason;
    _Agent? live;
    var stage = 'spawn';
    final runId = _newId();
    try {
      // The grant exists before the adapter starts, so a bridge that races
      // `session/new` can authenticate and wait for the record. Without an
      // endpoint the adapter gets no `kumiko` entry at all.
      final endpoint = tools.endpoint;
      if (!omp && endpoint != null) {
        grant = tools.register(
          target: target.path,
          role: ToolRole.coding,
          runtime: profile.runtimeKind,
          profile: profile.id,
          onAuthenticated: () {
            final a = live;
            if (a != null && _current(a)) a.session.toolsAuthenticated();
          },
          onCallSucceeded: () {
            final a = live;
            if (a != null && _current(a)) a.session.toolsCalled();
          },
          onConnectionLimit: profile.runtimeKind != 'codex'
              ? null
              : () {
                  final a = live;
                  if (a != null && _current(a)) _toolConnectionLimit(a);
                },
        );
        _grants.add(grant);
      }
      final launch = await units.launch(
        target: target.path,
        expectedIdentity: target.identity,
        admission: admission,
        kind: 'agent',
        argv: [
          executable,
          ...args,
          if (resumeFile != null) ...['--resume', resumeFile],
        ],
        workingDirectory: target.path,
        environment: environment,
        inheritParentEnvironment: profile.runtimeKind != 'codex',
        privateTemp: privateTemp,
        pipes: true,
      );
      io = _AgentIO(
        launch,
        codexVersion: codexVersion,
        ompVersion: ompVersion,
        runId: runId,
        ompToolSecrets: () => _secretsFor(null),
        qualified: qualifiedAdaptersOverride ?? qualifiedAdapters,
        authSignals: options.codexAuthSignatures,
        codexPermissions: codexSettings
            ? (plan.settings as RuntimeSettingsApplied).level
            : null,
        codexModel: codexSettings ? plan.profile.model : null,
        codexEffort: codexSettings ? plan.profile.reasoningEffort : null,
      );
      io.client.transcriptFields = _transcriptFields;
      if (io.client case final CodexRuntimeDriver driver) {
        driver.onMalformedHook = () =>
            units.log.event('codex-hook-malformed', ids: {'unit': launch.id});
      }
      final acp = io.client.acp;
      if (acp != null) {
        acp.onModels = profiles.reportClaudeModels;
        acp.settingsTimer = options.settingsTimer;
      }
      _io.add(io);
      final mcpServers = <Json>[
        if (grant != null)
          {
            'name': 'kumiko',
            'command': Platform.resolvedExecutable,
            'args': ['--mcp-bridge'],
            'env': [
              {'name': 'KUMIKO_TOOL_ENDPOINT', 'value': endpoint!},
              {'name': 'KUMIKO_TOOL_SECRET', 'value': grant.secret},
              {'name': unitMarkerVariable, 'value': launch.id},
            ],
          },
      ];
      _available();
      stage = 'initialize';
      if (io.client case final OmpRuntimeDriver driver) {
        stage = 'ready';
        await driver.waitReady();
        stage = 'session';
      }
      final initialization = await io.client.initialize();
      _available();
      var claims = initialization.claims;
      final adapter = AgentAdapter(
        name: initialization.name,
        version: initialization.version,
      );
      grant?.setAdapter(adapter.name, adapter.version);
      var runSettings = plan.runSettings();
      if (acp != null) {
        if (claims.settingsQualified) {
          acp.desiredSettings = {
            'mode': (plan.settings as RuntimeSettingsApplied).nativeMode!,
            'model': ?profile.model,
            'effort': ?profile.reasoningEffort?.name,
          };
        } else if (saved == null) {
          if (!startAnyway) {
            throw RpcException(
              ErrorCode.settingsUnqualified,
              'Settings are not qualified for ${adapter.name} ${adapter.version}.',
              {'adapterName': adapter.name, 'adapterVersion': adapter.version},
            );
          }
          claims = AdapterClaims(baselineAcpCapabilities, 'not-qualified');
          runSettings = plan.runSettings(
            without: RuntimeSettingsNotApplied(
              reason: 'adapter-unqualified',
              adapterVersion: adapter.version,
            ),
          );
        } else if (claims.canLoad || claims.canResume) {
          throw _resumeUnavailable(
            'not-qualified',
            'Adapter ${adapter.name} version ${adapter.version} is not qualified to apply settings on Continue.',
          );
        }
      }
      // A Codex version with a recorded delivery failure (such as a canary
      // found in runtime-written files) never receives a secret again (ADR
      // 0015 decision 8): revoke the unused grant; chat continues without
      // tools. Claude ACP keeps its record advisory: an observed call wins.
      final refused = grant == null || profile.runtimeKind != 'codex'
          ? null
          : _deliveryFailure(adapter);
      if (refused != null) {
        toolsUnavailableReason = refused;
        _revoke(grant);
        grant = null;
        mcpServers.clear();
      }
      if (grant != null) {
        stage = 'tools/config';
        final unavailable = await io.client.prepareTools(
          target.path,
          mcpServers: mcpServers,
        );
        _available();
        if (unavailable != null) {
          toolsUnavailableReason = clampUtf8(_redact(unavailable, grant), 4096);
          _revoke(grant);
          grant = null;
          mcpServers.clear();
        }
      }
      late final _Agent a;
      if (saved == null) {
        final startingIo = io;
        void created(String native) {
          _available();
          final reply = acp?.settingsReply;
          if (acp != null && reply != null && acp.desiredSettings.isNotEmpty) {
            if (acp.desiredSettings.keys.every(
              (id) => reply.options[id]?.offered == true,
            )) {
              claims = claims.withSettings();
            }
          }
          final now = DateTime.now().toUtc().toIso8601String();
          final record = AgentSessionRecord(
            id: _newId(),
            runtimeKind: profile.runtimeKind,
            runtimeProfileId: profile.id,
            adapter: adapter,
            nativeSessionId: native,
            target: target,
            createdAt: now,
            updatedAt: now,
            ompSessionFile: switch (startingIo.client) {
              final OmpRuntimeDriver driver => driver.sessionFile,
              _ => null,
            },
          );
          stage = 'record';
          _insert(record);
          a = _registerNativeSession(
            record: record,
            io: startingIo,
            reservation: reservation,
            runId: runId,
            claims: claims,
            runSettings: runSettings,
            grant: grant,
            mcpServers: mcpServers,
            toolsUnavailableReason: toolsUnavailableReason,
          );
          live = a;
        }

        if (startingIo.client case final OmpRuntimeDriver driver) {
          stage = 'session';
          final native = await driver.newSession(target.path);
          _available();
          stage = 'subagents';
          await driver.configureChildren(views: _ompHistoryPeer);
          _available();
          stage = 'tools/config';
          final reason = await _configureOmpTools(driver, adapter);
          if (driver.isClosed) {
            throw driver.failure ??
                OmpProtocolException('OMP tool transport closed');
          }
          toolsUnavailableReason = reason;
          created(native);
        } else {
          stage = 'session/new';
          await startingIo.client.newSession(
            target.path,
            mcpServers: mcpServers,
            onCreated: created,
          );
        }
      } else if (io.client case final OmpRuntimeDriver driver) {
        stage = 'history';
        final mode = await driver.prepareContinue(
          saved.nativeSessionId,
          resumeFile!,
        );
        claims = AdapterClaims([
          ...OmpRuntimeDriver.rootCapabilities,
          'resume',
          if (mode == AgentContinueMode.load) 'load',
        ], null);
        _available();
        stage = 'subagents';
        await driver.configureChildren(views: _ompHistoryPeer);
        _available();
        stage = 'tools/config';
        toolsUnavailableReason = await _configureOmpTools(
          driver,
          adapter,
          reopening: true,
        );
        if (driver.isClosed) {
          throw OmpProtocolException('OMP tool transport closed');
        }
        _available();
        a = _registerNativeSession(
          record: saved,
          io: io,
          reservation: reservation,
          runId: runId,
          claims: claims,
          runSettings: runSettings,
          mode: mode,
          toolsUnavailableReason: toolsUnavailableReason,
        );
        live = a;
      } else {
        if (!claims.canLoad && !claims.canResume) {
          throw _resumeUnavailable(
            claims.unavailableReason!,
            'Adapter ${adapter.name} version ${adapter.version} cannot continue this session: ${claims.unavailableReason}.',
            tools: toolsUnavailableReason == null
                ? _startTools(grant, adapter)
                : AgentTools(
                    AgentToolsStatus.unavailable,
                    reason: toolsUnavailableReason,
                  ),
          );
        }
        a = _registerNativeSession(
          record: saved,
          io: io,
          reservation: reservation,
          runId: runId,
          claims: claims,
          runSettings: runSettings,
          mode: claims.canLoad
              ? AgentContinueMode.load
              : AgentContinueMode.resume,
          grant: grant,
          mcpServers: mcpServers,
          toolsUnavailableReason: toolsUnavailableReason,
        );
        live = a;
      }
      return (a, adapter, claims);
    } on Object catch (error) {
      // An attempt that never produced a session releases its secret; calls
      // still waiting for the record answer session unavailable.
      if (live == null) _revoke(grant);
      if (io != null) {
        final outcome = await _end(io);
        await io.client.close();
        if (outcome.cleaned) {
          try {
            await _disposeIo(io);
          } on Object {
            // Containment is already settled. Preserve the actual start
            // failure rather than replacing it with an endpoint-close error.
          }
        }
      }
      reservation.release();
      if (error is UnitTargetChanged) {
        if (saved != null) {
          throw _resumeUnavailable(
            'target-changed',
            'the saved session target changed while the adapter was starting',
          );
        }
        throw RpcException(
          ErrorCode.workspaceUnavailable,
          'the workspace target changed while the adapter was starting',
        );
      }
      if (resumeFile != null && error is! RpcException) {
        throw _resumeUnavailable(
          'omp-native-reopen-unverified',
          'OMP could not verify the saved conversation ($stage).',
        );
      }
      if (error is RpcException) {
        if (error.reason == ErrorCode.targetUnavailable) {
          if (saved != null) {
            throw _resumeUnavailable('target-missing', error.message);
          }
          throw RpcException(
            ErrorCode.workspaceUnavailable,
            error.message,
            error.data,
          );
        }
        if (saved != null && error.reason == ErrorCode.cleanupUnresolved) {
          throw _resumeUnavailable('cleanup-unresolved', error.message);
        }
        rethrow;
      }
      final tail = _redact(io?.stderr.tail() ?? '', grant);
      final status = io?.status;
      if (error is CodexProtocolException || error is OmpProtocolException) {
        final message = _redact(
          error is OmpProtocolException
              ? '$stage: ${error.message}'
              : (error as CodexProtocolException).message,
          grant,
        );
        throw RpcException(
          ErrorCode.adapterProtocol,
          clampUtf8(
            '$message${status == null ? '' : ' (exit status $status)'}${tail.isEmpty ? '' : '\n$tail'}',
            4096,
          ),
          {
            'stage': stage,
            'detail': clampUtf8(tail.isEmpty ? message : tail, 4096),
            'status': ?status,
          },
        );
      }
      if (error is AcpProtocolException) {
        throw RpcException(
          ErrorCode.adapterProtocol,
          _redact(error.message, grant),
          {'stage': stage},
        );
      }
      final reason =
          error is CodexRemoteException && error.isAuthenticationRequired
          ? ErrorCode.authRequired
          : stage == 'session/new' &&
                error is AcpRemoteException &&
                error.isAuthenticationRequired
          ? ErrorCode.authRequired
          : stage == 'initialize' && tail.startsWith('unit-exec:')
          ? status == 127
                ? ErrorCode.executableNotFound
                : status == 126
                ? ErrorCode.notExecutable
                : ErrorCode.adapterStartFailed
          : ErrorCode.adapterStartFailed;
      final message = _redact(
        error is AcpRemoteException
            ? error.message
            : error is CodexRemoteException
            ? error.message
            : error.toString(),
        grant,
      );
      final nativeMessage = error is AcpRemoteException
          ? clampUtf8(_redact(error.message, grant), 4096)
          : error is CodexRemoteException
          ? clampUtf8(_redact(error.message, grant), 4096)
          : null;
      final context =
          codexSettings &&
              stage == 'session/new' &&
              error is CodexRemoteException &&
              !error.isAuthenticationRequired
          ? 'Codex ${(plan.settings as RuntimeSettingsApplied).level.name}: '
          : '';
      throw RpcException(
        reason,
        clampUtf8(
          '$context$message${status == null ? '' : ' (exit status $status)'}${tail.isEmpty ? '' : '\n$tail'}',
          4096,
        ),
        {
          'stage': stage,
          'detail': tail.isEmpty ? clampUtf8(message, 4096) : tail,
          'status': ?status,
          if (error is AcpRemoteException) 'nativeCode': error.code,
          if (error is CodexRemoteException) 'nativeCode': error.code,
          'nativeMessage': ?nativeMessage,
          if (error is AcpRemoteException &&
              (error.messageTruncated ||
                  nativeMessage != _redact(error.message, grant)))
            'nativeMessageTruncated': true,
          if (error is CodexRemoteException && error.messageTruncated)
            'nativeMessageTruncated': true,
        },
      );
    }
  }

  Future<String?> _configureOmpTools(
    OmpRuntimeDriver driver,
    AgentAdapter adapter, {
    bool reopening = false,
  }) async {
    final recorded = _deliveryFailure(adapter);
    if (recorded != null) return clampUtf8(_redact(recorded), 4096);
    final reason = await driver.registerHostTools(ToolRole.coding);
    if (reason == null) return null;
    return reopening
        ? 'OMP tool registration was unavailable for the continued run.'
        : clampUtf8(_redact(reason), 4096);
  }

  _Agent _registerNativeSession({
    required AgentSessionRecord record,
    required _AgentIO io,
    required ChannelReservation reservation,
    required String runId,
    required AdapterClaims claims,
    required AgentRunSettings runSettings,
    AgentContinueMode? mode,
    ToolGrant? grant,
    List<Json> mcpServers = const [],
    String? toolsUnavailableReason,
  }) {
    final a = _Agent(
      record: record,
      io: io,
      reservation: reservation,
      runId: runId,
      mode: mode,
      grant: grant,
      runSettings: runSettings,
      mcpServers: mcpServers,
    );
    // The run's own secret stays mapped after its grant is revoked: records
    // can still drain after native exit (D10).
    a.ids = DesktopIds(
      () => _secretsFor(grant),
      keepMatched: true,
      remember: true,
      markCutItems: () => _transcriptFields,
    );
    _agents[record.id] = a;
    // A saved Codex record is not a native binding until thread/resume and
    // bounded history restoration succeed. Early bridge calls keep waiting.
    if (record.runtimeKind != 'codex' || mode == null) grant?.bind(record.id);
    a.relay.onFailure = (error) => _fail(a, error);
    a.relay.toDesktop = a.ids.record;
    final nativeTools = switch (io.client) {
      final OmpRuntimeDriver driver when driver.hostToolsRegistered => driver,
      _ => null,
    };
    a.session = AgentSession(
      sessionId: record.id,
      driver: io.client,
      transcriptFields: _transcriptFields,
      runId:
          record.runtimeKind == 'codex' ||
              (record.runtimeKind == 'omp' && _ompHistoryPeer)
          ? a.runId
          : null,
      claims: claims,
      nativeSessionId: record.nativeSessionId,
      tools: toolsUnavailableReason != null
          ? AgentTools(
              AgentToolsStatus.unavailable,
              reason: toolsUnavailableReason,
            )
          : nativeTools != null
          ? const AgentTools(AgentToolsStatus.notYetUsed)
          : _startTools(grant, record.adapter),
      toolsAuthenticated: grant?.everAuthenticated ?? false,
      redact: (text) => _redact(text, grant),
      redactStreaming: (text) =>
          redactToolSecrets(text, _secretsFor(grant), clippedBoundaries: false),
      secrets: () => _secretsFor(grant),
      enqueueEvents: a.relay.enqueue,
      deadlineFactory: options.agentStopDeadline,
      reserveEarly: a.relay.reserveEarly,
      releaseEarly: a.relay.releaseEarly,
      enqueueReserved: a.relay.enqueueReserved,
      onState: (p) {
        _notify(a, Method.agentState, p.toJson());
        if (p.state == AgentState.failed) {
          // The constructor publishes starting before its assignment.
          unawaited(
            Future<void>(
              () => _fail(a, a.session.failure ?? const AcpClosedException()),
            ),
          );
        }
      },
      onQuestionRequested: (p) =>
          _notify(a, Method.agentQuestionRequested, p.toJson()),
      desktopView: (params) => a.ids.preview(params)! as Json,
      onQuestionResolved: (p) =>
          _notify(a, Method.agentQuestionResolved, p.toJson()),
      onPermissionBoundary: () {
        a.relay.flushText();
        return connection.negotiated!.capabilities.contains(
              Capability.agentStreamOrder,
            )
            ? a.relay.eventCount
            : null;
      },
      onPermissionRequested: (p) =>
          _notify(a, Method.agentPermissionRequested, p.toJson()),
      onPermissionResolved: (p) =>
          _notify(a, Method.agentPermissionResolved, p.toJson()),
      onStopResult: (p) => _notify(a, Method.agentStopResult, p.toJson()),
      onTurnEnded: (p) => _notify(a, Method.agentTurnEnded, p.toJson()),
    );
    if (nativeTools != null) {
      nativeTools.bindHostTools(
        ToolRunFacts(
          sessionId: record.id,
          role: ToolRole.coding,
          runtime: record.runtimeKind,
          adapter: record.adapter.name,
          version: record.adapter.version,
          target: record.target.path,
        ),
        onSucceeded: () {
          if (_current(a) && !a.ending && !a.exited) a.session.toolsCalled();
        },
      );
    }
    if (io.client case final CodexRuntimeDriver driver) {
      driver.onHookSnapshot = (snapshot) async {
        if (_current(a) && !a.ending && !a.exited) {
          await a.session.reportCodexHooks(snapshot);
        }
      };
    }
    if (mode == null && io.client.acp == null) {
      a.session.ready(nativeSessionId: record.nativeSessionId);
    }
    if (record.runtimeKind == 'codex' &&
        grant?.connectionLimitReached == true) {
      _toolConnectionLimit(a);
    }
    a.attachTimer = Timer(options.attachTimeout, () {
      if (!_current(a) || a.attached) return;
      // Expiry owns abandonment even if failure settlement already owns
      // teardown. Its completion must still relinquish this reservation.
      a.consumerClosed = true;
      a.relay.close();
      if (a.exited || a.closeFailed) {
        _forget(a);
      } else {
        _beginClose(a, attachTimeout: true);
      }
    });
    unawaited(_watchExit(a));
    return a;
  }

  void _toolConnectionLimit(_Agent a) {
    a.session
        .notice(
          'Kumiko child tools unavailable: bridge connection capacity reached.',
        )
        .ignore();
  }

  /// The tools status a run starts with (design D6), seeded from what the
  /// grant already saw during `session/new`.
  AgentTools _startTools(ToolGrant? grant, AgentAdapter adapter) {
    if (grant == null) {
      return AgentTools(
        AgentToolsStatus.unavailable,
        reason: tools.unavailableReason ?? 'endpoint-unavailable: not started',
      );
    }
    if (grant.everCalled) return const AgentTools(AgentToolsStatus.connected);
    if (_deliveryFailure(adapter) case final reason?) {
      return AgentTools(AgentToolsStatus.unavailable, reason: reason);
    }
    return const AgentTools(AgentToolsStatus.notYetUsed);
  }

  /// The recorded tool delivery failure for exactly this adapter version.
  String? _deliveryFailure(AgentAdapter adapter) {
    for (final (name, version, text)
        in toolDeliveryFailuresOverride ?? toolDeliveryFailures) {
      if (name == adapter.name && version == adapter.version) {
        return 'for $name $version: $text';
      }
    }
    return null;
  }

  void _insert(AgentSessionRecord r) {
    try {
      store.execute('BEGIN IMMEDIATE');
      try {
        store.execute(
          'INSERT INTO agent_session(id, runtime_kind, runtime_profile_id, adapter_name, adapter_version, native_session_id, role, target_host, target_path, target_identity, workspace_id, created_at, updated_at, omp_session_file) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
          [
            r.id,
            r.runtimeKind,
            r.runtimeProfileId,
            r.adapter.name,
            r.adapter.version,
            r.nativeSessionId,
            'coding',
            r.target.host,
            r.target.path,
            r.target.identity,
            r.target.workspaceId,
            r.createdAt,
            r.updatedAt,
            r.ompSessionFile,
          ],
        );
        store.execute('COMMIT');
      } on Object {
        store.execute('ROLLBACK');
        rethrow;
      }
    } on SqliteException {
      throw RpcException(
        ErrorCode.storeError,
        'could not save the native agent session reference',
      );
    }
  }

  void attach(AgentSessionParams params) {
    final a = _require(params.sessionId, allowExited: true);
    // Failure settlement still owns the returned channel and its accepted
    // transcript. The first attach is valid throughout that interval, not
    // only after the final exit notification has been assembled. Explicit
    // close transitions to closing and must continue to refuse attach.
    final earlyExit = !a.attached && a.session.state == AgentState.failed;
    if (a.consumerClosed || (a.ending && !earlyExit)) {
      throw RpcException(ErrorCode.unknownSession, 'session is closing');
    }
    if (a.attached) {
      throw RpcException(ErrorCode.invalidParams, 'session already attached');
    }
    a.attached = true;
    a.attachTimer?.cancel();
    final writer = connection.attachOutbound(a.channel);
    a.relay.attach(writer);
    unawaited(
      writer.closed.then((_) {
        if (!identical(_agents[a.record.id], a) || _disposed) return;
        a.consumerClosed = true;
        a.relay.close();
        // A receiver may intentionally cancel after every byte was flushed,
        // leaving no failed write to reveal that it abandoned this channel.
        if (a.exited || a.closeFailed) {
          _forget(a);
        } else if (!a.ending && !connection.isClosed) {
          _beginClose(a, attachTimeout: true);
        }
      }),
    );
    unawaited(
      Future<void>(() {
        if (!_current(a)) return;
        a.session.publishState();
        if (!a.ending && !a.exited) {
          unawaited(_attachRuntime(a));
        }
        final exit = a.exitNotification;
        if (earlyExit && exit != null) {
          _notify(a, Method.agentExited, exit.toJson());
          a.callbacks = false;
          a.session.dispose();
        }
      }),
    );
  }

  Future<void> _attachRuntime(_Agent a) async {
    try {
      // Negotiated Codex Continue must check the resume answer and restore
      // history before publishing settings. Start already checked the thread.
      final codex = a.io.client;
      if (codex is CodexRuntimeDriver && codex.permissions != null) {
        if (a.mode == null) {
          await _reportCodexSettings(a, codex);
          if (_current(a) && !a.ending && !a.exited) {
            unawaited(
              codex.prepareSandbox((state, reason) {
                if (_current(a) && !a.ending && !a.exited) {
                  a.session.reportCodexPreparation(state, reason);
                }
              }),
            );
          }
        }
      } else if (!a.needsSettings) {
        await a.session.reportSettings(a.runSettings);
      }
      if (!_current(a) || a.ending) return;
      if (a.mode != null) {
        await _restore(a);
      } else if (a.io.client.acp case final acp?) {
        if (a.needsSettings) await _applySettings(a, acp);
        if (_current(a) && !a.ending) {
          a.session.ready(nativeSessionId: a.record.nativeSessionId);
        }
      } else if (a.io.client case final OmpRuntimeDriver driver) {
        await driver.attachChildren();
      }
    } on Object catch (error) {
      if (_current(a) && !a.ending) await _finishFailure(a, error);
    }
  }

  Future<void> _reportCodexSettings(_Agent a, CodexRuntimeDriver driver) =>
      a.session.reportSettings(
        AgentRunSettings(
          settings: a.runSettings.settings,
          fingerprint: a.runSettings.fingerprint,
          model: a.runSettings.model,
          effort: a.runSettings.effort,
          codex: driver.verifiedSettings!,
        ),
      );

  /// Send the captured values after attach (and after restoration for
  /// Continue). Each phase owns a deadline, and the final reply has to
  /// confirm all choices together before the run can become ready (C3).
  Future<void> _applySettings(_Agent a, AcpClient acp) async {
    final wanted = acp.desiredSettings;
    a.session.applyingSettings();
    AcpOptionConfirmation offered(String id, AcpSettingsReply? reply) {
      final field = _fieldForSetting(id);
      final option = reply?.options[id];
      if (reply?.malformed == true || option?.malformed == true) {
        throw _SettingsFailure(field, _SettingsFailureKind.malformed);
      }
      if (option == null || !option.offered) {
        throw _SettingsFailure(
          field,
          _SettingsFailureKind.missingOption,
          wanted[id],
        );
      }
      return option;
    }

    void confirmed(String id, AcpOptionConfirmation option) {
      if (!option.confirmed) {
        throw _SettingsFailure(
          _fieldForSetting(id),
          _SettingsFailureKind.otherValue,
          'requested ${wanted[id]}, reported ${option.reported}',
        );
      }
    }

    final advertised = acp.settingsReply;
    if (advertised != null || a.mode == null) {
      for (final id in wanted.keys) {
        offered(id, advertised);
      }
    }

    for (final entry in wanted.entries) {
      final id = entry.key;
      final field = a.settingsPhase = _fieldForSetting(id);
      final before = acp.settingsReply;
      if (id != 'mode') offered(id, before);
      try {
        await acp.setConfigOption(
          a.record.nativeSessionId,
          id,
          entry.value,
          timeout: options.settingsTimeout,
        );
      } on TimeoutException {
        throw _SettingsFailure(field, _SettingsFailureKind.timeout);
      } on AcpRemoteException catch (error) {
        throw _SettingsFailure(
          field,
          _SettingsFailureKind.refused,
          error.messageTruncated
              ? '${error.message} [truncated]'
              : error.message,
        );
      } on AcpProtocolException catch (error) {
        throw _SettingsFailure(
          field,
          _SettingsFailureKind.malformed,
          error.message,
        );
      }
      if (!_current(a) || a.ending) return;
      final after = acp.settingsReply;
      if (after == null) {
        throw _SettingsFailure(
          field,
          _SettingsFailureKind.malformed,
          'configOptions missing from settings response',
        );
      }
      confirmed(id, offered(id, after));
      if (before == null) {
        // Only a restore may defer advertisement to its first settings reply.
        for (final id in wanted.keys) {
          offered(id, after);
        }
      }
    }
    for (final id in wanted.keys) {
      confirmed(id, offered(id, acp.settingsReply));
    }
    a.settingsPhase = null;
    await a.session.reportSettings(a.runSettings);
  }

  Future<void> _restore(_Agent a) async {
    try {
      if (a.io.client case final OmpRuntimeDriver driver) {
        if (a.mode == AgentContinueMode.load) {
          await driver.loadSession(
            a.record.nativeSessionId,
            a.record.target.path,
          );
        } else {
          await driver.resumeSession(
            a.record.nativeSessionId,
            a.record.target.path,
          );
        }
        await a.relay.flush();
        if (!_current(a) || a.ending) return;
        await driver.attachChildren();
      } else if (a.mode == AgentContinueMode.load) {
        await a.session.replayStarted();
        if (!_current(a) || a.ending) return;
        await a.io.client.loadSession(
          a.record.nativeSessionId,
          a.record.target.path,
          mcpServers: a.mcpServers,
        );
        if (!_current(a) || a.ending) return;
        await a.session.replayEnded();
      } else {
        await a.session.notice('earlier messages not shown');
        if (!_current(a) || a.ending) return;
        await a.io.client.resumeSession(
          a.record.nativeSessionId,
          a.record.target.path,
          mcpServers: a.mcpServers,
        );
      }
      if (!_current(a) || a.ending) return;
      if (a.needsSettings) await _applySettings(a, a.io.client.acp!);
      final driver = a.io.client;
      if (driver is CodexRuntimeDriver && driver.permissions != null) {
        await _reportCodexSettings(a, driver);
      }
      if (_current(a) && !a.ending) {
        if (a.record.runtimeKind == 'codex') a.grant?.bind(a.record.id);
        a.session.ready(nativeSessionId: a.record.nativeSessionId);
        a.restoring = false;
      }
    } on Object catch (error) {
      if (_current(a) && !a.ending) await _finishFailure(a, error);
    }
  }

  Future<AgentChildHistoryResult> childHistory(AgentChildHistoryParams params) {
    requireOmpCapabilities(connection.negotiated!.capabilities);
    final a = _requireRun(params.sessionId, params.runId);
    final driver = a.io.client;
    if (driver is! OmpRuntimeDriver || !_ompHistoryPeer) {
      throw RpcException(
        ErrorCode.methodNotAvailable,
        'OMP child history is unavailable.',
      );
    }
    return driver.childHistory(
      params,
      inspect: (path) => workspaces.resolver.inspect<int?>(
        () => inspectOmpChildFile(path),
        busy: null,
        timedOut: null,
      ),
      current: () =>
          _current(a) &&
          !a.ending &&
          !a.exited &&
          a.attached &&
          !a.consumerClosed &&
          !a.restoring,
    );
  }

  /// Validates, commits the removal of the draft the prompt carries, and only
  /// then dispatches (design D4): a failed or late commit refuses the prompt,
  /// so a sent text is never left stored. Everything before the first await
  /// runs in arrival order, so a later `agent/draftSave` queues behind the
  /// removal. A retry carries no draft fields and removes nothing.
  Future<void> prompt(AgentPromptParams params) async {
    final a = _require(params.sessionId);
    a.session.checkCanPrompt(params.text);
    final revision = params.draftRevision;
    if (revision == null) {
      if (a.sending && a.io.client is OmpRuntimeDriver) {
        throw RpcException(ErrorCode.turnRunning, 'OMP Send is pending');
      }
      final admission = a.session.acceptPrompt(params.text);
      if (admission != null) await admission;
      return;
    }
    if (a.sending) {
      throw RpcException(
        ErrorCode.turnRunning,
        'a turn is already running or the session is unavailable',
      );
    }
    a.sending = true;
    final int removed;
    try {
      removed = await drafts.commitSend(
        params.sessionId,
        revision,
        synced: params.draftSynced ?? false,
      );
    } finally {
      a.sending = false;
    }
    try {
      _available();
      final again = _require(params.sessionId);
      final admission = again.session.acceptPrompt(params.text);
      if (admission != null) await admission;
    } on Object {
      // Refused after its draft was removed (design D4), for example at full
      // native input: put the text back unless a newer revision was saved.
      try {
        await drafts.restoreSend(params.sessionId, params.text, removed);
      } on Object {
        // The desktop keeps the text and saves it again.
      }
      rethrow;
    }
  }

  Future<AgentDraftSaveResult> draftSave(AgentDraftSaveParams params) async {
    _available();
    _requireRecord(params.sessionId);
    return AgentDraftSaveResult(
      await drafts.save(params.sessionId, params.text, params.revision),
    );
  }

  Future<AgentDraftLoadResult> draftLoad(AgentSessionParams params) async {
    _available();
    _requireRecord(params.sessionId);
    final loaded = await drafts.load(params.sessionId);
    return AgentDraftLoadResult(revision: loaded.revision, text: loaded.text);
  }

  Future<void> draftReset() async {
    _available();
    await drafts.reset();
  }

  void _requireRecord(String id) {
    if (_record(id) == null) {
      throw RpcException(
        ErrorCode.unknownSession,
        'there is no agent session $id',
        {'sessionId': id},
      );
    }
  }

  /// The store opened or answers again: tell a desktop that can use it.
  void _draftStoreReady() {
    if (_disposed) return;
    if (connection.negotiated?.capabilities.contains(Capability.agent) ??
        false) {
      _send(_serviceIds, Method.agentDraftStoreReady, <String, Object?>{});
    }
  }

  /// Read only on demand by the test extension.
  Json draftSnapshot() => {
    'phase': drafts.phase.name,
    'notResponding': drafts.notResponding,
    'pending': drafts.pending,
    'workersSpawned': drafts.workersSpawned,
    'disabledReason': drafts.disabledReason,
    'pragmas': drafts.pragmas,
    'heldCommit': drafts.heldCommit,
    'openHeld': drafts.openHeld,
  };

  /// `test/draft.expire`: see [DraftStore.expirePending].
  int expireDrafts() => drafts.expirePending();

  /// `test/draft.releaseOpen`: see [DraftStore.releaseOpen].
  bool releaseDraftOpen() => drafts.releaseOpen();

  void _requireCodexPeer() =>
      requireCodexCapabilities(connection.negotiated?.capabilities ?? const {});

  _Agent _extensionRun(String sessionId, String runId) {
    _requireCodexPeer();
    return _requireRun(sessionId, runId);
  }

  _Agent _requireRun(String sessionId, String runId) {
    final a = _require(sessionId);
    if (a.ending || a.runId != runId) {
      throw RpcException(
        ErrorCode.staleRun,
        'the native run is no longer current',
      );
    }
    return a;
  }

  Future<void> steer(AgentSteerParams params) async {
    final a = _extensionRun(params.sessionId, params.runId);
    a.session.checkCanSteer(params.expectedTurnId, params.text);
    if (a.sending) {
      throw RpcException(
        ErrorCode.turnRunning,
        'another input is being admitted',
      );
    }
    final delivery = a.session.prepareSteer(params.expectedTurnId, params.text);
    int? removed;
    try {
      if (params.draftRevision != null) {
        a.sending = true;
        try {
          removed = await drafts.commitSend(
            params.sessionId,
            params.draftRevision!,
            synced: params.draftSynced ?? false,
          );
        } finally {
          a.sending = false;
        }
      }
      final current = _extensionRun(params.sessionId, params.runId);
      final revision = removed;
      current.session.acceptSteer(
        params.expectedTurnId,
        params.text,
        delivery,
        restoreDraft: revision == null
            ? null
            : () => drafts.restoreSend(params.sessionId, params.text, revision),
      );
    } on Object {
      delivery.release();
      if (removed != null) {
        // Refused after its draft was removed (design D4): put the text back
        // unless a newer revision was saved meanwhile.
        try {
          await drafts.restoreSend(params.sessionId, params.text, removed);
        } on Object {
          // The desktop keeps the text and saves it again.
        }
      }
      rethrow;
    }
  }

  void questionAnswer(AgentQuestionAnswerParams params) {
    final a = _extensionRun(params.sessionId, params.runId);
    a.session.questionAnswer(params);
  }

  void stop(AgentSessionParams params) {
    final a = _require(params.sessionId);
    if (a.ending) {
      throw RpcException(ErrorCode.unknownSession, 'session is closing');
    }
    a.session.stop();
  }

  void permissionReply(AgentPermissionReplyParams params) {
    final a = _require(params.sessionId);
    a.session.permissionReply(params.requestId, params.optionId);
  }

  void close(AgentSessionParams params) {
    final a = _require(params.sessionId);
    if (a.closeRequested) return;
    a.closeRequested = true;
    if (!a.ending) {
      _beginClose(a);
    } else {
      // Failure settlement still owns cleanup. Preserve dismissal without
      // starting another teardown, and abandon any credit-blocked transcript.
      a.attachTimer?.cancel();
      a.session.beginClosing();
      a.relay.close();
    }
  }

  void release(AgentSessionParams params) {
    final a = _require(params.sessionId, allowExited: true);
    if (!a.exited) {
      throw RpcException(ErrorCode.invalidParams, 'session has not exited');
    }
    _forget(a);
  }

  void _prepareClose(_Agent a) {
    a.ending = true;
    _revoke(a.grant);
    a.attachTimer?.cancel();
    a.relay.close();
    a.session.beginClosing();
  }

  void _beginClose(_Agent a, {bool attachTimeout = false}) {
    if (!_current(a) || a.ending || a.exited || connection.isClosed) return;
    final running = switch (a.session.state) {
      AgentState.running ||
      AgentState.waitingApproval ||
      AgentState.stopping => true,
      _ => false,
    };
    _prepareClose(a);
    final driver = a.io.client;
    final graceful = driver is OmpRuntimeDriver && a.attached;
    if (graceful) {
      a.ompGrace = Future(() => _runOmpGrace(a, driver));
    }
    // Schedule on the event queue, not a microtask: the close result is
    // written before an idle unit can settle and publish its exit.
    unawaited(
      Future<void>(() async {
        if (!_current(a)) return;
        if (graceful) {
          final warning = await a.ompGrace!;
          _recordOmpClose(a, warning);
        } else if (driver is! OmpRuntimeDriver && running && !attachTimeout) {
          await Future<void>.delayed(const Duration(seconds: 2));
        }
        if (!_current(a)) return;
        if (connection.isClosed && units.shuttingDown) return;
        final outcome = await _end(a.io);
        await a.io.client.close();
        if (outcome.cleaned) {
          await _disposeIo(a.io);
        }
        if (!_current(a)) return;
        if (outcome.cleaned) {
          a.exited = true;
          a.session.ended();
          _notify(
            a,
            Method.agentExited,
            AgentExitedParams(
              sessionId: a.record.id,
              reason: AgentExitReason.closed,
              eventCount: a.relay.eventCount,
              status: a.io.status,
              historyUnconfirmed: _ompHistoryPeer ? a.ompHistoryWarning : null,
            ).toJson(),
          );
          if (attachTimeout || a.consumerClosed) _forget(a);
        } else {
          a.closeFailed = true;
          _notify(
            a,
            Method.agentCloseFailed,
            AgentCloseFailedParams(
              sessionId: a.record.id,
              reason: outcome.reason ?? 'cleanup-unresolved',
              historyUnconfirmed: _ompHistoryPeer ? a.ompHistoryWarning : null,
            ).toJson(),
          );
          _forget(a);
        }
      }).catchError((Object error) {
        if (_current(a)) {
          a.closeFailed = true;
          _notify(
            a,
            Method.agentCloseFailed,
            AgentCloseFailedParams(
              sessionId: a.record.id,
              reason: 'agent-io-close-failed',
              historyUnconfirmed: _ompHistoryPeer ? a.ompHistoryWarning : null,
            ).toJson(),
          );
          _forget(a);
        }
      }),
    );
  }

  Future<OmpHistoryWarning?> _runOmpGrace(
    _Agent a,
    OmpRuntimeDriver driver,
  ) async {
    if (!_current(a)) return OmpHistoryWarning.nativeEofUnconfirmed;
    const grace = Duration(seconds: 2);
    if (driver.waitForCloseQuiescence() case final work?) {
      try {
        await options.limitOmpClose(work, grace);
      } on TimeoutException {
        // Even unconfirmed cancellation gets the independent EOF grace.
      }
    }
    if (!_current(a)) return OmpHistoryWarning.nativeEofUnconfirmed;
    final client = driver.client;
    final couldObserve = a.io.status == null && !client.isClosed;
    driver.stopNativeWrites();
    if (couldObserve) client.expectShutdownEof();
    int? status;
    try {
      await options.limitOmpClose(
        Future.wait<void>([
          a.io.launch.pipes!.stdin.close(),
          client.done,
          a.io.launch.unit.exitCode.then<void>((code) => status = code),
        ]),
        grace,
      );
    } on TimeoutException {
      return OmpHistoryWarning.nativeEofUnconfirmed;
    } on Object {
      return OmpHistoryWarning.nativeTransportFailed;
    }
    if (client.failure != null) return OmpHistoryWarning.nativeTransportFailed;
    if (!client.shutdownEofObserved) {
      return OmpHistoryWarning.nativeEofUnconfirmed;
    }
    if (status != 0) return OmpHistoryWarning.nativeExitNonzero;
    return a.record.ompSessionFile == null
        ? OmpHistoryWarning.noNativePersistence
        : null;
  }

  void _recordOmpClose(_Agent a, OmpHistoryWarning? warning) {
    if (!_current(a) || a.ompCloseRecorded) return;
    a.ompCloseRecorded = true;
    a.ompHistoryWarning = warning;
    // Replay may still be pending on desktop credit. Let verified OMP shut
    // down, but an interrupted Continue does not clear an earlier warning.
    if (warning == null && a.restoring) return;
    if (warning?.name == a.record.historyUnconfirmed) return;
    try {
      store.execute(
        'UPDATE agent_session SET omp_history_unconfirmed = ? WHERE id = ?',
        [warning?.name, a.record.id],
      );
    } on SqliteException {
      a.ompHistoryWarning = OmpHistoryWarning.storeWriteFailed;
      units.log.event('omp-history-warning', code: 'store-write-failed');
    }
  }

  /// Ordinary `app/quit` followed by input EOF authorizes the same native
  /// phase as confirmed close. A channel abandoned by a lost desktop does not.
  Future<void> gracefulOmpQuit(Duration budget) async {
    final roots = [
      for (final a in _agents.values)
        if (a.attached &&
            !a.exited &&
            !a.closeFailed &&
            a.io.client is OmpRuntimeDriver &&
            (!a.ending || a.ompGrace != null))
          a,
    ];
    for (final a in roots) {
      if (!a.ending) {
        _prepareClose(a);
        a.ompGrace = _runOmpGrace(a, a.io.client as OmpRuntimeDriver);
      }
    }
    await Future.wait([for (final a in roots) _finishOmpQuit(a, budget)]);
  }

  Future<void> _finishOmpQuit(_Agent a, Duration budget) async {
    final OmpHistoryWarning? warning;
    try {
      warning = await options.limitOmpClose(a.ompGrace!, budget);
    } on TimeoutException {
      _recordOmpClose(a, OmpHistoryWarning.nativeEofUnconfirmed);
      return;
    }
    _recordOmpClose(a, warning);
  }

  Future<UnitOutcome> _end(_AgentIO io) => io.ending ??= () async {
    final id = io.launch.id;
    if (!units.live.containsKey(id)) {
      final row = units.ledger.unit(id);
      return row == null
          ? const UnitOutcome.cleaned()
          : UnitOutcome.unresolved(row.reason ?? 'cleanup-unresolved');
    }
    try {
      return await units.end(id).timeout(options.settleDeadline);
    } on TimeoutException {
      if (units.ledger.unit(id) != null) {
        units.ledger.markUnresolved(id, 'settlement-deadline');
        units.onUnresolved();
      }
      return const UnitOutcome.unresolved('settlement-deadline');
    } on Object {
      if (units.ledger.unit(id) != null) {
        units.ledger.markUnresolved(id, 'end-failed');
        units.onUnresolved();
      }
      return const UnitOutcome.unresolved('end-failed');
    }
  }();

  Future<void> _watchExit(_Agent a) async {
    // EOF is independently terminal even if the adapter keeps running, or if
    // output closed just before AgentSession installed its failure callback.
    // Explicit close/failure settlement already owns teardown when ending.
    unawaited(
      a.io.client.done.then((_) {
        if (!_current(a) || a.ending) return;
        final error = a.io.client.failure ?? const AcpClosedException();
        a.session.fail(error);
        _fail(a, error);
      }),
    );
    final status = await a.io.launch.unit.exitCode;
    a.io.status = status;
    if (!_current(a) || a.ending) return;
    // Native exit is authoritative even when ACP is still admitting an
    // expanded final update under backpressure. Retire choices without native
    // replies: stdin has closed, but the ACP reader must drain through EOF.
    a.session.observeExit();
    // The run is over: its secret stops working now, not once the transcript
    // has drained (that can wait on desktop credit indefinitely).
    _revoke(a.grant);
    // EOF owns the separate final-count lifecycle: buffered updates must
    // finish normalization/admission before sealing or disposing their pipes.
    await a.io.client.done;
    if (!_current(a) || a.ending) return;
    await _finishFailure(a, a.io.client.failure ?? const AcpClosedException());
  }

  void _fail(_Agent a, Object error) {
    if (!_current(a) || a.ending || a.exited || a.closeFailed) return;
    // A real leader exit publishes Failed immediately, but its ACP reader may
    // still be admitting accepted final updates under credit backpressure.
    // Only that synthetic pre-EOF failure waits for lossless drain. Actual
    // EOF (including a still-live leader) always starts containment settlement.
    if (error is AcpClosedException &&
        a.io.status != null &&
        !a.io.client.isClosed) {
      return;
    }
    unawaited(_finishFailure(a, error));
  }

  Future<void> _finishFailure(_Agent a, Object error) async {
    if (!_current(a) || a.ending || connection.isClosed) return;
    final restoring = a.restoring;
    final settingsFailure = switch (error) {
      final _SettingsFailure failure => failure,
      _
          when a.settingsPhase != null &&
              (error is AcpClosedException || a.io.status != null) =>
        _SettingsFailure(a.settingsPhase!, _SettingsFailureKind.exited),
      AcpProtocolException(:final message) when a.settingsPhase != null =>
        _SettingsFailure(
          a.settingsPhase!,
          _SettingsFailureKind.malformed,
          message,
        ),
      _ => null,
    };
    a.ending = true;
    _revoke(a.grant);
    if (a.attached) a.attachTimer?.cancel();
    a.session.fail(error);
    var outcome = await _end(a.io);
    await a.io.client.close();
    if (outcome.cleaned) {
      try {
        await _disposeIo(a.io);
      } on Object {
        outcome = const UnitOutcome.unresolved('agent-io-close-failed');
      }
    }
    if (!_current(a)) return;
    if (!outcome.cleaned) {
      a.closeFailed = true;
      _notify(
        a,
        Method.agentCloseFailed,
        AgentCloseFailedParams(
          sessionId: a.record.id,
          reason: outcome.reason ?? 'cleanup-unresolved',
        ).toJson(),
      );
      _forget(a);
    } else {
      // ACP EOF joins adapter updates, but canonical user/turn/notice records
      // also use the session's FIFO. Join accepted work before sealing the
      // count, unless explicit dismissal closed the relay to abandon it.
      // Enqueue errors remain failures, not false successful exits.
      await a.session.eventsEnqueued.then<void>((_) {}, onError: (Object _) {});
      if (!_current(a)) return;
      a.exited = true;
      if (a.closeRequested) a.session.ended();
      a.session.dispose();
      a.relay.seal();
      final protocolMessage = error is AcpProtocolException
          ? error.message
          : error is CodexProtocolException
          ? error.message
          : error is OmpProtocolException
          ? error.message
          : null;
      final exited = a.exitNotification = AgentExitedParams(
        sessionId: a.record.id,
        reason: a.closeRequested
            ? AgentExitReason.closed
            : AgentExitReason.failed,
        eventCount: a.relay.eventCount,
        status: a.io.status,
        error: settingsFailure != null
            ? settingsFailure.kind == _SettingsFailureKind.exited
                  ? 'adapter-exited'
                  : ErrorCode.settingsNotApplied
            : restoring
            ? ErrorCode.resumeUnavailable
            : protocolMessage != null
            ? ErrorCode.adapterProtocol
            : 'adapter-exited',
        resumeReason: restoring && settingsFailure == null
            ? error is AcpRemoteException && error.isAuthenticationRequired
                  ? ErrorCode.authRequired
                  : 'adapter-error'
            : null,
        message: settingsFailure != null
            ? clampUtf8(_redact(settingsFailure.message, a.grant), 4096)
            : restoring
            ? error is AcpRemoteException && error.messageTruncated
                  ? '${clampUtf8(_redact(error.message, a.grant), 4096 - ' [truncated]'.length)} [truncated]'
                  : clampUtf8(
                      _redact(
                        error is AcpRemoteException
                            ? error.message
                            : error.toString(),
                        a.grant,
                      ),
                      4096,
                    )
            : protocolMessage != null
            ? _redact(protocolMessage, a.grant)
            : null,
      );
      _notify(a, Method.agentExited, exited.toJson());
      if (a.consumerClosed) _forget(a);
    }
    if (a.attached) {
      a.callbacks = false;
      a.session.dispose();
    }
  }

  Future<void> _disposeIo(_AgentIO io) => io.disposal ??= () async {
    await io.client.close();
    // Settlement precedes this operation. Drain stderr through EOF before
    // capturing a start-error tail; close() also unblocks paused stdout.
    final observedStatus = await drainStartupDiagnostics(
      stderrDone: io.errorsDone.future,
      exitCode: io.launch.unit.exitCode,
      budget: options.postExitReadDeadline,
      knownStatus: io.status,
    );
    io.status = observedStatus ?? io.status;
    await io.launch.pipes!.close();
    await io.errors.cancel();
    _io.remove(io);
  }();

  void _forget(_Agent a) {
    _revoke(a.grant);
    a.callbacks = false;
    a.attachTimer?.cancel();
    a.session.dispose();
    a.relay.close();
    _agents.remove(a.record.id);
    a.reservation.release();
    if (a.attached) connection.closeChannel(a.channel).ignore();
  }

  /// Host calls this before the *shared* units.shutdown. Closing ACP cancels
  /// pending initialize/new/prompt work without disposing blocked native I/O.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    drafts.dispose();
    for (final grant in _grants.toList()) {
      _revoke(grant);
    }
    for (final a in _agents.values) {
      a.callbacks = false;
      a.attachTimer?.cancel();
      a.session.dispose();
      a.relay.close();
      a.reservation.release();
    }
    for (final io in _io) {
      io.client.close().ignore();
    }
  }

  /// After shared shutdown, join only I/O whose containment actually ended.
  /// An unresolved live unit keeps its ledger and native ownership until the
  /// host exits; never hang shutdown joining its still-blocked native read.
  Future<void> finishShutdown() async {
    await Future.wait([
      for (final io in _io.toList())
        if (!units.live.containsKey(io.launch.id) &&
            units.ledger.unit(io.launch.id) == null)
          _disposeIo(io),
    ]);
  }
}

/// Bytes a saved-session answer may take, leaving room in the control
/// message for the JSON-RPC envelope around it.
const int recordsAnswerBudget = maxControlMessage - 1024;

/// The answer holding [records] in order while it fits [budget] encoded
/// bytes; the rest are named as held back for the desktop to ask again
/// (project-surfaces design D11). The first record is always answered, so
/// each answer makes progress.
AgentRecordsResult fitRecords(
  List<MapEntry<String, AgentRecord>> records, {
  required int budget,
}) {
  int size(Object? json) => utf8.encode(jsonEncode(json)).length;
  // `{"records":{},"heldBack":[]}` plus a separator per entry.
  var used = size(const AgentRecordsResult({}).toJson());
  final kept = <String, AgentRecord>{};
  final heldBack = <String>[];
  for (final e in records) {
    final entry = size(e.key) + 1 + size(e.value.toJson()) + 1;
    final named = size(e.key) + 1;
    if (heldBack.isEmpty && (kept.isEmpty || used + entry <= budget)) {
      kept[e.key] = e.value;
      used += entry;
    } else {
      heldBack.add(e.key);
      used += named;
    }
  }
  // Names of held-back ids also take room: give back answered records until
  // the whole answer fits.
  while (kept.length > 1 && used > budget) {
    final last = kept.keys.last;
    final value = kept.remove(last)!;
    used -= size(last) + 1 + size(value.toJson()) + 1;
    heldBack.insert(0, last);
    used += size(last) + 1;
  }
  return AgentRecordsResult(kept, heldBack: heldBack);
}
