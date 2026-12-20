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
/// Each run has its own instance, whose [_secrets] keep the run's own secret
/// for the run's whole life, revoked or not. With [keepMatched] (a run's
/// instance), a secret that put a stand-in on an id is kept after it leaves
/// [_secrets], up to [maxKeptSecrets] such secrets, the least recently matched
/// dropped first. So an id holding another grant's secret keeps its stand-in
/// after that grant's retention ends: a call's start and completion reach the
/// desktop under one id. Secrets that matched no id are never kept. With [remember], the instance
/// keeps the native id of each stand-in it sent in a notification or result,
/// with no cap, so a desktop request naming it reaches the runtime with the
/// native id; it is dropped with the run. Transcript records are never
/// answered, so their stand-ins are not kept.
final class DesktopIds {
  DesktopIds(
    this._secrets, {
    this.remember = false,
    this.keepMatched = false,
    bool Function()? markCutItems,
  }) : _markCutItems = markCutItems ?? _never;

  static bool _never() => false;

  /// Whether the desktop negotiated agent-transcript-v1, so a record encoded
  /// again marks each tool content item its bound cuts.
  final bool Function() _markCutItems;

  /// Starts every stand-in.
  static const prefix = 'redacted-';

  final Iterable<String> Function() _secrets;

  /// Whether secrets that put a stand-in on an id are kept once they leave
  /// [_secrets].
  final bool keepMatched;

  /// Most secrets kept by [keepMatched].
  static const maxKeptSecrets = 64;

  /// Kept secrets, least recently matched first, each with its UTF-8 bytes.
  final _kept = <String, List<int>>{};

  void _keep(String secret) {
    if (!keepMatched) return;
    final bytes = _kept.remove(secret) ?? utf8.encode(secret);
    _kept[secret] = bytes;
    if (_kept.length > maxKeptSecrets) _kept.remove(_kept.keys.first);
  }

  /// Whether stand-ins sent through [json] are kept for [fromDesktop].
  final bool remember;
  final _natives = <String, String>{};

  /// [id] as the desktop receives it; kept for [fromDesktopId] when [keep].
  String toDesktop(String id, {bool keep = false}) {
    if (!_needsStandIn(id)) return id;
    final standIn =
        '$prefix${sha256.convert(utf8.encode(id)).toString().substring(0, 32)}';
    if (keep && remember) _natives[standIn] = id;
    return standIn;
  }

  /// The native id of [id], a stand-in this run sent in a notification or
  /// result; else [id] unchanged.
  String fromDesktopId(String id) => _natives[id] ?? id;

  bool _needsStandIn(String id) {
    if (id.startsWith(prefix)) return true;
    for (final secret in _secrets()) {
      if (secret.isNotEmpty && id.contains(secret)) {
        _keep(secret);
        return true;
      }
    }
    for (final secret in _kept.keys) {
      if (id.contains(secret)) {
        _keep(secret);
        return true;
      }
    }
    return false;
  }

  static bool _isIdKey(String key) => key == 'id' || key.endsWith('Id');

  /// A notification or result [value] with every id field mapped by
  /// [toDesktop], its stand-ins kept. Unchanged parts are returned as they
  /// are.
  Object? json(Object? value) => _map(value, (id) => toDesktop(id, keep: true));

  /// [value] as [json] would send it, its stand-ins not kept: for checking
  /// a message's bounds before it is sent.
  Object? preview(Object? value) => _map(value, toDesktop);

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
  /// A mapped record is encoded again from its mapped event, so a stand-in
  /// longer than its native id still leaves the record within the event
  /// bounds: the encoder selects content against the mapped size.
  Iterable<TranscriptRecord> record(TranscriptRecord record) {
    final AgentEvent event;
    switch (record) {
      case TranscriptText(event: final text):
        // Live text is the hot path: its only ids are its thread's.
        if (![
          text.rootThreadId,
          text.threadId,
          text.parentThreadId,
        ].any((id) => id != null && _needsStandIn(id))) {
          return [record];
        }
        event = text;
      case TranscriptLine(:final line):
        if (!_mayHoldId(line)) return [record];
        event = _decode(jsonDecode(utf8.decode(line)) as Json);
    }
    final before = event.toJson();
    final after = _map(before, toDesktop);
    if (identical(after, before)) return [record];
    return TranscriptRecord.project(
      _decode(after! as Json),
      live: record is TranscriptText,
      markCutItems: _markCutItems(),
    );
  }

  /// Decodes an event the host sends, Codex or OMP.
  ///
  /// The two readings differ only in what they accept: an OMP child event
  /// carries a view token and may omit its parent, while a Codex child event
  /// has no ordinal, which an OMP child must have. Mapping ids keeps an
  /// event's kind of identity, so its mapped form decodes the same way.
  static AgentEvent _decode(Json json) {
    try {
      return AgentEvent.fromJson(json);
    } on FormatException {
      return AgentEvent.fromJson(json, allowOmpChildEvents: true);
    }
  }

  bool _mayHoldId(Uint8List line) {
    if (_contains(line, _prefixBytes)) return true;
    for (final secret in _secrets()) {
      if (secret.isNotEmpty && _contains(line, utf8.encode(secret))) {
        return true;
      }
    }
    for (final bytes in _kept.values) {
      if (_contains(line, bytes)) return true;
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
