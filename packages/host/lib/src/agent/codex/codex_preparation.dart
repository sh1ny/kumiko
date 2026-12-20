import 'dart:async';
import 'dart:io';

import 'package:host_protocol/host_protocol.dart';

import 'codex_client.dart';

Future<String?> _findTrue() async {
  for (final path in const ['/usr/bin/true', '/bin/true']) {
    final stat = await FileStat.stat(path);
    if (stat.type == FileSystemEntityType.file && stat.mode & 0x49 != 0) {
      return path;
    }
  }
  return null;
}

/// One best-effort attempt, under the same native admission as turns.
Future<void> prepareCodexSandbox(
  CodexClient client, {
  required String cwd,
  required Json sandbox,
  required void Function(CodexPreparationState, String?) report,
  Future<String?> Function() resolveExecutable = _findTrue,
}) async {
  final executable = await resolveExecutable();
  if (client.isClosed) return;
  if (executable == null) {
    report(
      CodexPreparationState.skipped,
      'Verified system executable not found.',
    );
    return;
  }
  if (client.pendingRequests > 8) {
    report(CodexPreparationState.busy, 'Native request admission is busy.');
    return;
  }
  try {
    final answer = client.request(
      'command/exec',
      {
        'command': [executable],
        'cwd': cwd,
        'processId': 'kumiko-prepare',
        'sandboxPolicy': sandbox,
        'timeoutMs': 120000,
        'outputBytesCap': 4096,
      },
      timeout: const Duration(seconds: 150),
      pauseForOutput: false,
      requireAdmission: true,
      decodeResult: (result) {
        if (result is! Json || result['exitCode'] is! int) {
          throw CodexProtocolException('Malformed Codex preparation result.');
        }
        final code = result['exitCode']! as int;
        if (code == 0) return null;
        final stderr = result['stderr'];
        return stderr is String && stderr.isNotEmpty
            ? clampUtf8(stderr, 512)
            : 'Prep command exited with status $code.';
      },
    );
    report(CodexPreparationState.running, null);
    final reason = await answer;
    if (client.isClosed) return;
    report(
      reason == null
          ? CodexPreparationState.done
          : CodexPreparationState.failed,
      reason,
    );
  } on TimeoutException {
    if (!client.isClosed) {
      report(
        CodexPreparationState.notAnswered,
        'Codex did not answer the preparation request.',
      );
    }
  } on RpcException catch (error) {
    if (!client.isClosed) {
      report(
        error.reason == ErrorCode.busy
            ? CodexPreparationState.busy
            : CodexPreparationState.failed,
        error.message,
      );
    }
  } on CodexRemoteException catch (error) {
    if (!client.isClosed) {
      report(
        error.code == -32601
            ? CodexPreparationState.unsupported
            : CodexPreparationState.failed,
        error.message,
      );
    }
  } on CodexProtocolException catch (error) {
    if (!client.isClosed) report(CodexPreparationState.failed, error.message);
  } on Object {
    if (!client.isClosed) rethrow;
  }
}
