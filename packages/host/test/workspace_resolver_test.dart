import 'dart:async';
import 'dart:io';

import 'package:host/src/host_faults.dart';
import 'package:host/src/workspace_resolver.dart';
import 'package:test/test.dart';

import 'it/support/harness.dart';

void main() {
  test(
    'a queued Scratch request whose deadline passed while it waited '
    'times out without starting a worker, even before its timer runs',
    () async {
      final dir = tempDir('resolver_');
      addTearDown(() => deleteTree(dir));
      final scratch = joinPath(dir.path, 'scratch');
      var now = DateTime.utc(2026, 12, 18);
      final resolver = WorkspaceResolver(
        faults: HostFaults(),
        slots: 1,
        // The real deadline timer never runs during the test: only the
        // injected clock moves past the deadline.
        timeout: const Duration(hours: 1),
        now: () => now,
      );

      // Hold the only slot until the test releases it.
      final hold = Completer<String>();
      final held = resolver.inspect(
        () => hold.future,
        busy: 'busy',
        timedOut: 'timed out',
      );
      final queued = resolver.ensureDirectory(scratch);
      expect(resolver.queued, 1);

      now = now.add(const Duration(hours: 1));
      hold.complete('released');

      expect(await held, 'released');
      expect(await queued, isA<ResolveTimedOut>());
      expect(resolver.queued, 0);
      expect(resolver.started, 0);
      expect(resolver.hung, 0);
      expect(Directory(scratch).existsSync(), isFalse);
    },
  );

  test(
    'a queued Scratch request with time left runs when a slot frees',
    () async {
      final dir = tempDir('resolver_');
      addTearDown(() => deleteTree(dir));
      final scratch = joinPath(dir.path, 'scratch');
      var now = DateTime.utc(2026, 12, 18);
      final resolver = WorkspaceResolver(
        faults: HostFaults(),
        slots: 1,
        timeout: const Duration(hours: 1),
        now: () => now,
      );

      final hold = Completer<String>();
      final held = resolver.inspect(
        () => hold.future,
        busy: 'busy',
        timedOut: 'timed out',
      );
      final queued = resolver.ensureDirectory(scratch);

      now = now.add(const Duration(minutes: 30));
      hold.complete('released');

      expect(await held, 'released');
      expect(await queued, isA<ResolveFound>());
      expect(resolver.started, 1);
      expect(Directory(scratch).existsSync(), isTrue);
    },
  );
}
