import 'dart:async';

import 'package:desktop/main.dart';
import 'package:desktop/src/host_link.dart';
import 'package:desktop/src/host_status_page.dart';
import 'package:desktop/src/spike/terminal_spike.dart';
import 'package:desktop/src/theme/kumiko_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_protocol/host_protocol.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_host.dart';
import 'support/fake_terminal_surface.dart';

void main() {
  testWidgets('app starts and connects to the scripted host', (tester) async {
    await tester.pumpWidget(
      KumikoApp(
        connector: () async => FakeHostLink(),
        hostPath: '/app/host/bin/kumiko_host',
        onExit: () {},
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('scratch')), findsOneWidget);
    expect(find.text('Host connected'), findsOneWidget);
  });

  testWidgets(
    'A light OS preference does not restyle Kumiko startup or recovery',
    (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final startup = Completer<HostLink>();
      await tester.pumpWidget(
        KumikoApp(
          connector: () => startup.future,
          hostPath: '/app/host/bin/kumiko_host',
          onExit: () {},
        ),
      );
      final status = find.byType(HostStatusPage);
      ThemeData visibleTheme() => Theme.of(tester.element(status));
      expect(find.text('Starting the host...'), findsOneWidget);
      expect(
        visibleTheme().scaffoldBackgroundColor,
        latticeTheme.surfaces.base,
      );
      expect(visibleTheme().brightness, Brightness.dark);
      startup.completeError(
        HostStartException(HostStartFailure.spawnFailed, 'host unavailable'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Host start error'), findsOneWidget);
      expect(find.text('Restart host'), findsOneWidget);
      expect(
        visibleTheme().scaffoldBackgroundColor,
        latticeTheme.surfaces.base,
      );
    },
  );

  testWidgets('The debug terminal launcher opens in Lattice', (tester) async {
    await tester.pumpWidget(
      TerminalSpikeApp(
        connector: () async => FakeHostLink(),
        surfaceFactory: FakeSurfaces().call,
      ),
    );
    final status = tester.element(find.byKey(const Key('spike-status')));
    final theme = Theme.of(status);
    expect(theme.scaffoldBackgroundColor, latticeTheme.surfaces.base);
    expect(
      theme.textTheme.bodyMedium?.fontFamily,
      latticeTheme.typography.bodyFamily,
    );
  });
}
