import 'package:host_protocol/host_protocol.dart';

import 'desktop_ids.dart';

/// What the agent service may use of the desktop connection.
///
/// Every agent notification names the [DesktopIds] it passes, so the service
/// cannot send one unmapped: it holds no raw connection to notify through
/// (D10).
abstract interface class AgentOutbound {
  Negotiated? get negotiated;
  bool get isClosed;
  ChannelReservation reserveChannels(int count);
  ChannelWriter attachOutbound(int id);
  Future<void> closeChannel(int id);

  /// Sends [method] with [params] mapped through [ids].
  void notify(DesktopIds ids, String method, Json params);
}

/// The [AgentOutbound] of a desktop [Connection].
final class ConnectionOutbound implements AgentOutbound {
  ConnectionOutbound(this._connection);
  final Connection _connection;

  @override
  Negotiated? get negotiated => _connection.negotiated;
  @override
  bool get isClosed => _connection.isClosed;
  @override
  ChannelReservation reserveChannels(int count) =>
      _connection.reserveChannels(count);
  @override
  ChannelWriter attachOutbound(int id) => _connection.attachOutbound(id);
  @override
  Future<void> closeChannel(int id) => _connection.closeChannel(id);
  @override
  void notify(DesktopIds ids, String method, Json params) =>
      _connection.notify(method, ids.json(params)! as Json);
}
