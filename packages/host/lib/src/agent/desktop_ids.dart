import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:host_protocol/host_protocol.dart';

import 'transcript_record.dart';

/// The one place where runtime-supplied ids cross between the host and the
/// desktop.
///
/// Every agent message the host sends passes [json] or [record]: control
/// notifications, RPC results and transcript records. Every agent request
/// the desktop sends passes [fromDesktop]. An id field is any JSON value under
/// the key `id` or a key ending in `Id`, at any depth.
///
/// An id that holds a run secret, or that starts with [prefix], reaches the
/// desktop as a stand-in: [prefix] and the first 32 hex digits of the SHA-256
/// of the whole native id. The same native id always gives the same
/// stand-in, so a call's updates and a thread's events still route together.
/// No native id is ever sent as it is when it starts with [prefix], so a
/// native id cannot equal another id's stand-in; two stand-ins collide only
/// if two SHA-256 digests share 128 bits. Any other id is sent unchanged.
///
/// The host keeps the native id of each stand-in it sent, up to
/// [maxRemembered], so a desktop request that names a stand-in reaches the
/// runtime with the native id.
final class DesktopIds {
  DesktopIds(this._secrets);

  /// Starts every stand-in.
  static const prefix = 'redacted-';

  /// Most stand-ins remembered for mapping desktop requests back.
  static const maxRemembered = 4096;

  final Iterable<String> Function() _secrets;
  // Insertion-ordered, so the oldest stand-in is evicted first.
  final _natives = <String, String>{};

  /// [id] as the desktop receives it.
  String toDesktop(String id) {
    if (!_needsStandIn(id)) return id;
    final standIn =
        '$prefix${sha256.convert(utf8.encode(id)).toString().substring(0, 32)}';
    _natives.remove(standIn);
    _natives[standIn] = id;
    if (_natives.length > maxRemembered) _natives.remove(_natives.keys.first);
    return standIn;
  }

  /// The native id of [id], a stand-in this host sent; else [id] unchanged.
  String fromDesktopId(String id) => _natives[id] ?? id;

  bool _needsStandIn(String id) {
    if (id.startsWith(prefix)) return true;
    for (final secret in _secrets()) {
      if (secret.isNotEmpty && id.contains(secret)) return true;
    }
    return false;
  }

  static bool _isIdKey(String key) => key == 'id' || key.endsWith('Id');

  /// [value] with every id field mapped by [toDesktop]. Unchanged parts are
  /// returned as they are.
  Object? json(Object? value) => _map(value, toDesktop);

  /// [params] of a desktop request with every id field mapped back by
  /// [fromDesktopId].
  Json fromDesktop(Json params) => _map(params, fromDesktopId)! as Json;

  static Object? _map(Object? value, String Function(String) id) {
    if (value is Map) {
      Map<String, Object?>? changed;
      for (final entry in value.entries) {
        final key = entry.key as String;
        final before = entry.value;
        final after = before is String && _isIdKey(key)
            ? id(before)
            : _map(before, id);
        if (!identical(after, before) && after != before) {
          changed ??= Map<String, Object?>.of(value.cast<String, Object?>());
          changed[key] = after;
        }
      }
      return changed ?? value;
    }
    if (value is List) {
      List<Object?>? changed;
      for (var i = 0; i < value.length; i++) {
        final before = value[i];
        final after = _map(before, id);
        if (!identical(after, before) && after != before) {
          changed ??= List<Object?>.of(value);
          changed[i] = after;
        }
      }
      return changed ?? value;
    }
    return value;
  }

  /// [record] as the desktop receives it. A record whose bytes hold neither
  /// [prefix] nor a run secret holds no id to map and is returned as it is.
  TranscriptRecord record(TranscriptRecord record) {
    switch (record) {
      case TranscriptText(:final event):
        // Live text is the hot path: its only ids are its thread's.
        if (![
          event.rootThreadId,
          event.threadId,
          event.parentThreadId,
        ].any((id) => id != null && _needsStandIn(id))) {
          return record;
        }
        final before = event.toJson();
        final after = json(before);
        return identical(after, before)
            ? record
            : TranscriptText(AgentEvent.fromJson(after! as Json));
      case TranscriptLine(:final line):
        if (!_mayHoldId(line)) return record;
        final before = jsonDecode(utf8.decode(line)) as Json;
        final after = json(before);
        return identical(after, before)
            ? record
            : TranscriptLine(utf8.encode('${jsonEncode(after)}\n'));
    }
  }

  bool _mayHoldId(Uint8List line) {
    if (_contains(line, _prefixBytes)) return true;
    for (final secret in _secrets()) {
      if (secret.isNotEmpty && _contains(line, utf8.encode(secret))) {
        return true;
      }
    }
    return false;
  }

  static final _prefixBytes = utf8.encode(prefix);

  static bool _contains(Uint8List haystack, List<int> needle) {
    final last = haystack.length - needle.length;
    outer:
    for (var i = 0; i <= last; i++) {
      for (var k = 0; k < needle.length; k++) {
        if (haystack[i + k] != needle[k]) continue outer;
      }
      return true;
    }
    return false;
  }
}
