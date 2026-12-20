import 'package:host_protocol/host_protocol.dart';

/// The latest Codex session statuses, independent of bounded chat history.
final class CodexSessionStatus {
  String? preparation;
  String? sessionHooks;
  String? turnHooks;

  bool get visible =>
      preparation != null || sessionHooks != null || turnHooks != null;

  void accept(AgentEvent event) {
    final fields = event.toJson();
    if (event.kind == AgentEventKind.preparation) {
      final state = CodexPreparationState.values.byName(
        fields['state']! as String,
      );
      final label = switch (state) {
        CodexPreparationState.running => 'Preparing Codex sandbox',
        CodexPreparationState.done => null,
        CodexPreparationState.failed => 'Codex sandbox preparation failed',
        CodexPreparationState.unsupported =>
          'Codex sandbox preparation unavailable',
        CodexPreparationState.skipped => 'Skipped Codex sandbox preparation',
        CodexPreparationState.busy =>
          'Skipped Codex sandbox preparation (busy)',
        CodexPreparationState.notAnswered =>
          'Codex sandbox preparation did not answer',
      };
      final reason = fields['reason'];
      preparation = label != null && reason is String
          ? '$label · $reason'
          : label;
    } else {
      final group = CodexHookGroup.values.byName(fields['group']! as String);
      final runs = (fields['runs']! as List<Object?>).cast<Json>();
      final omitted = fields['omitted'];
      final text = runs.isEmpty && omitted == 0
          ? null
          : [
              for (final raw in runs) _hook(CodexHookLine.fromJson(raw)),
              if (omitted != 0) '$omitted more omitted',
            ].join('   |   ');
      switch (group) {
        case CodexHookGroup.session:
          sessionHooks = text;
        case CodexHookGroup.turn:
          turnHooks = text;
      }
    }
  }

  static String _hook(CodexHookLine line) => [
    '${line.event}: ${line.status.name}',
    if (line.durationMs case final ms?) _duration(ms),
    if (line.message case final message? when message.isNotEmpty) message,
  ].join(' · ');

  static String _duration(int ms) {
    if (ms < 1000) return '$ms ms';
    final remainder = ms % 1000;
    if (remainder == 0) return '${ms ~/ 1000} s';
    final decimals = remainder % 100 == 0
        ? '${remainder ~/ 100}'
        : remainder % 10 == 0
        ? (remainder ~/ 10).toString().padLeft(2, '0')
        : remainder.toString().padLeft(3, '0');
    return '${ms ~/ 1000}.$decimals s';
  }
}
