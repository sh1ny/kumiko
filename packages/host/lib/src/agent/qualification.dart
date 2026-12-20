import 'package:host_protocol/host_protocol.dart';

import 'acp/acp_client.dart';
import 'qualified_adapters.dart';

/// Per-initialize claims, never a persisted assumption about a saved session.
class AdapterClaims {
  AdapterClaims(
    this.capabilities,
    this.unavailableReason, {
    this.settingsQualified = false,
  });
  final List<String> capabilities;

  /// Version evidence only; the session's configuration is its advertisement.
  final bool settingsQualified;

  AdapterClaims withSettings() => AdapterClaims(
    List.unmodifiable([...capabilities, 'settings']),
    unavailableReason,
    settingsQualified: settingsQualified,
  );

  /// Continue's reason when neither load nor resume can be claimed.
  final String? unavailableReason;
  bool get canLoad => capabilities.contains('load');
  bool get canResume => capabilities.contains('resume');
}

const baselineAcpCapabilities = [
  'prompt',
  'streaming',
  'tools',
  'permissions',
  'cancel',
];

AdapterClaims qualifyAdapter(
  AcpInitialization initialization, {
  List<(String, String, List<String>)> qualified = qualifiedAdapters,
}) {
  if (initialization.protocolVersion != 1) {
    throw AcpProtocolException(
      'unsupported ACP protocol version ${initialization.protocolVersion}',
    );
  }
  final capabilities = [...baselineAcpCapabilities];
  final evidence = <String>{};
  if (initialization.adapterVersion != null) {
    for (final (name, version, extras) in qualified) {
      if (name == initialization.adapterName &&
          version == initialization.adapterVersion) {
        evidence.addAll(extras);
      }
    }
  }
  final advertised = initialization.agentCapabilities;
  if (evidence.contains('load') && advertised['loadSession'] == true) {
    capabilities.add('load');
  }
  final sessions = advertised['sessionCapabilities'];
  if (evidence.contains('resume') &&
      sessions is Json &&
      sessions['resume'] is Json) {
    capabilities.add('resume');
  }
  return AdapterClaims(
    List.unmodifiable(capabilities),
    capabilities.contains('load') || capabilities.contains('resume')
        ? null
        : evidence.contains('load') || evidence.contains('resume')
        ? 'not-advertised'
        : 'not-qualified',
    settingsQualified: evidence.contains('settings'),
  );
}
