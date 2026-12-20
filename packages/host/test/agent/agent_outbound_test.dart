import 'dart:io';

import 'package:host/src/agent/agent_outbound.dart';
import 'package:host/src/agent/agent_service.dart';
import 'package:host/src/agent/desktop_ids.dart';
import 'package:host/src/agent/draft_store.dart';
import 'package:host/src/agent/runtime_profile_service.dart';
import 'package:host/src/agent/tools/tool_service.dart';
import 'package:host/src/host_faults.dart';
import 'package:host/src/host_log.dart';
import 'package:host/src/host_options.dart';
import 'package:host/src/ledger.dart';
import 'package:host/src/profile_lock.dart';
import 'package:host/src/settler.dart';
import 'package:host/src/store/store.dart';
import 'package:host/src/unit_manager.dart';
import 'package:host/src/workspace_resolver.dart';
import 'package:host/src/workspace_service.dart';
import 'package:host_protocol/host_protocol.dart';
import 'package:test/test.dart';

/// Records what the agent service sends, mapped as the connection maps it.
final class RecordingOutbound implements AgentOutbound {
  final sent = <(String, Json)>[];

  @override
  Negotiated? negotiated = const Negotiated(1, {Capability.agent});
  @override
  bool get isClosed => false;
  @override
  ChannelReservation reserveChannels(int count) => throw UnimplementedError();
  @override
  ChannelWriter attachOutbound(int id) => throw UnimplementedError();
  @override
  Future<void> closeChannel(int id) async {}
  @override
  void notify(DesktopIds ids, String method, Json params) =>
      sent.add((method, ids.json(params)! as Json));
}

void main() {
  late Directory profile;
  late ProfileLock lock;
  late Store store;
  late DraftStore drafts;
  late RecordingOutbound outbound;

  setUp(() async {
    profile = Directory.systemTemp.createTempSync('kumiko_agent_outbound_');
    lock = (await ProfileLock.tryAcquire(profile))!;
    store = Store.open(profile, lock);
    final ledger = Ledger(store);
    final log = HostLog.open(profile, version: 'test');
    final faults = HostFaults();
    const options = HostOptions();
    final resolver = WorkspaceResolver(faults: faults);
    drafts = DraftStore(
      file: File('${profile.path}${Platform.pathSeparator}drafts.sqlite'),
      faults: faults,
    );
    outbound = RecordingOutbound();
    AgentService(
      connection: outbound,
      profileDirectory: profile,
      units: UnitManager(
        ledger: ledger,
        log: log,
        faults: faults,
        settler: Settler(ledger: ledger, log: log, faults: faults),
        options: options,
        resolver: resolver,
      ),
      workspaces: WorkspaceService(
        store: store,
        ledger: ledger,
        log: log,
        options: options,
        resolver: resolver,
        notify: (_, _) {},
      ),
      profiles: RuntimeProfileService(
        store: store,
        log: log,
        faults: faults,
        options: options,
      ),
      store: store,
      options: options,
      tools: ToolService(),
      drafts: drafts,
    );
  });

  tearDown(() async {
    store.close();
    await lock.release();
    profile.deleteSync(recursive: true);
  });

  test('the draft store notification goes through the agent outbound', () {
    drafts.onAvailable!();
    expect(
      [for (final (method, _) in outbound.sent) method],
      [Method.agentDraftStoreReady],
    );
    expect(outbound.sent.single.$2, isEmpty);
  });

  test('without the agent capability no draft store notification is sent', () {
    outbound.negotiated = const Negotiated(1, {});
    drafts.onAvailable!();
    expect(outbound.sent, isEmpty);
  });
}
