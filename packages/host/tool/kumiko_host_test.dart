import 'dart:io';

import 'package:host/host.dart';
import 'package:host/src/test_hooks/omp_agent_fixture.dart';
import 'package:host/src/test_hooks/test_hooks.dart';

/// Test entry point of the Kumiko execution host (design D10): the same host
/// as `bin/kumiko_host.dart`, plus the test capabilities, the `test/*`
/// methods and the `--test-fixture` modes. Built with
/// `dart build cli -t tool/kumiko_host_test.dart -o build/host-test`; never
/// shipped.
Future<void> main(List<String> args) async {
  // The fixture can exercise the release argument checks with a real
  // --mode rpc profile, instead of giving Continue a test-only argv exception.
  var base = 0;
  while (base < args.length &&
      (args[base].startsWith('--approval-mode=') ||
          args[base].startsWith('--model=') ||
          args[base].startsWith('--thinking='))) {
    base++;
  }
  final ompScript = Platform.environment['KUMIKO_TEST_OMP_ROOT_SCRIPT'];
  if (base < args.length && args[base] == '--mode' && ompScript != null) {
    exit(await runOmpFixture([...args, '--script', ompScript]));
  }
  if (base > 0 &&
      base + 1 < args.length &&
      args[base] == '--test-fixture' &&
      args[base + 1] == 'omp-agent') {
    exit(await runOmpFixture(args));
  }
  final extension = TestHostExtension.fromEnvironment(Platform.environment);
  // A detected Codex built-in leaves the `app-server` prefix read-only.
  final fixtureArgs =
      args.length >= 3 &&
          args[0] == 'app-server' &&
          args[1] == '--test-fixture' &&
          args[2] == 'codex-agent'
      ? args.sublist(1)
      : args;
  exit(
    await extension.runWithStartupHold(
      () => hostMain(fixtureArgs, extension: extension),
    ),
  );
}
