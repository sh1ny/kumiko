import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_protocol/host_protocol.dart';
import 'package:material_ui/material_ui.dart';

import 'package:desktop/main.dart' show KumikoApp;

import 'support/fake_host.dart';
import 'support/workbench_support.dart';
import 'terminal_test.dart' show sendShortcut;

const _claude = RuntimeProfile(
  id: 'claude-opus-long',
  name: 'Claude long',
  runtimeKind: 'claude-code',
  executable: '/adapter',
);
const _omp = RuntimeProfile(
  id: 'omp-fast',
  name: 'OMP fast',
  runtimeKind: 'omp',
  executable: '/omp',
  args: ['--mode', 'rpc'],
);
const _codex = RuntimeProfile(
  id: 'codex-work',
  name: 'Codex work',
  runtimeKind: 'codex',
  executable: '/codex',
  args: ['app-server'],
);

FakeHostLink _host({
  bool scratch = false,
  bool codexSettings = false,
  List<RuntimeProfile> profiles = const [_claude, _omp, _codex],
  PermissionLevel level = PermissionLevel.fullAccess,
  Map<String, List<String>> models = const {},
  List<RuntimeRetainedEdit> retainedEdits = const [],
}) =>
    linkWith(
        docOf([], selected: scratch ? null : 'A'),
        records: [workspaceRecord('A')],
        hello: helloResult(
          capabilities: {
            ...terminalCapabilities,
            Capability.agent,
            Capability.agentExtensionsV1,
            Capability.codex,
            if (codexSettings) Capability.codexSessionSettings,
            Capability.omp,
          },
        ),
      )
      ..runtimes = RuntimeListResult(
        profiles: profiles,
        defaults: const [
          RuntimeDefault(
            runtimeKind: 'codex',
            available: false,
            profileId: 'codex-nightly',
          ),
        ],
        level: level,
        models: models,
        retainedEdits: retainedEdits,
      );

Future<void> _tap(WidgetTester tester, Finder finder) async {
  expect(finder, findsOneWidget);
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _settings(WidgetTester tester) =>
    _tap(tester, key('open-settings'));

Future<void> _shortcut(WidgetTester tester) async {
  final modifier = defaultTargetPlatform == TargetPlatform.macOS
      ? LogicalKeyboardKey.metaLeft
      : LogicalKeyboardKey.controlLeft;
  await tester.sendKeyDownEvent(modifier);
  await tester.sendKeyEvent(LogicalKeyboardKey.comma);
  await tester.sendKeyUpEvent(modifier);
  await tester.pump();
}

Future<void> _edit(WidgetTester tester, [String id = 'claude-opus-long']) =>
    _tap(tester, key('runtime-edit-$id'));

Finder get _page => key('settings-page');
Finder get _model => key('runtime-profile-model');
Finder get _save => key('runtime-profile-save');
Finder get _discard => find.text('Discard');
String _field(WidgetTester tester, Finder finder) =>
    tester.widget<TextField>(finder).controller!.text;

void main() {
  Finder textWithin(Finder parent, String value) => find.descendant(
    of: parent,
    matching: find.textContaining(value, findRichText: true),
  );

  uiTest('card separates the stored level from overrides', (tester) async {
    const override = RuntimeProfile(
      id: 'full-omp',
      name: 'Unchecked fixture',
      runtimeKind: 'omp',
      executable: '/opt/fixture/omp',
      permissions: PermissionLevel.fullAccess,
    );
    await pumpRig(
      tester,
      _host(
        codexSettings: true,
        level: PermissionLevel.acceptEdits,
        profiles: [_claude, _codex, override],
      ),
    );
    await _settings(tester);
    final card = key('settings-permissions-card');
    expect(
      textWithin(
        card,
        'What an agent may do without asking. A profile can set its own level instead.',
      ),
      findsOneWidget,
    );
    for (final agent in ['Claude Code', 'OMP', 'Codex']) {
      expect(textWithin(card, '$agent: Accept edits'), findsOneWidget);
    }
    expect(textWithin(card, 'Full access'), findsNothing);
    expect(
      textWithin(key('runtime-row-full-omp'), 'Full access'),
      findsOneWidget,
    );
  });

  uiTest('card reports substitution and own config', (tester) async {
    final host = _host(level: PermissionLevel.approveForMe);
    await pumpRig(tester, host);
    await _settings(tester);
    final card = key('settings-permissions-card');
    expect(textWithin(card, 'Claude Code: Approve for me'), findsOneWidget);
    expect(textWithin(card, 'OMP uses Accept edits instead'), findsOneWidget);
    expect(textWithin(card, 'Codex: from your Codex config'), findsOneWidget);
    await _tap(tester, key('agents-permissions'));
    for (final level in PermissionLevel.values) {
      expect(key('agents-permission-${level.name}'), findsOneWidget);
    }
  });

  uiTest('four reference rows show short programs and effective settings', (
    tester,
  ) async {
    const builtin = RuntimeProfile(
      id: 'builtin:claude',
      name: 'Claude Code',
      runtimeKind: 'claude-code',
      executable: '/wrappers/node',
      program: '/fixture/claude',
    );
    const copy = RuntimeProfile(
      id: 'claude-opus-long',
      name: 'claude-opus-long',
      runtimeKind: 'claude-code',
      executable: '/wrappers/node',
      env: {claudeProgramEnvKey: '/fixture/claude'},
      model: 'opus',
      reasoningEffort: ReasoningEffort.high,
      permissions: PermissionLevel.ask,
    );
    await pumpRig(
      tester,
      _host(
        codexSettings: true,
        profiles: [builtin, copy, _codex, _omp],
        level: PermissionLevel.acceptEdits,
      ),
    );
    await _settings(tester);
    final copied = key('runtime-row-${copy.id}');
    expect(textWithin(copied, 'Model opus'), findsOneWidget);
    expect(textWithin(copied, 'high'), findsOneWidget);
    expect(textWithin(copied, 'Ask'), findsOneWidget);
    expect(find.text('claude'), findsNWidgets(2));
    expect(find.text('/wrappers/node'), findsNothing);
    expect(
      textWithin(key('runtime-row-${_codex.id}'), 'agent default'),
      findsOneWidget,
    );
    expect(
      textWithin(key('runtime-row-${_omp.id}'), 'all agents (Accept edits)'),
      findsOneWidget,
    );
    await _edit(tester, copy.id);
    expect(_field(tester, key('runtime-profile-executable')), '/wrappers/node');
  });

  uiTest('only empty groups offer Add and retained edits only Reset', (
    tester,
  ) async {
    await pumpRig(
      tester,
      _host(
        profiles: [_claude],
        retainedEdits: const [
          RuntimeRetainedEdit(
            id: 'builtin:codex',
            name: 'Old detection',
            runtimeKind: 'codex',
            reason: RuntimeRetainedEditReason.notDetected,
          ),
        ],
      ),
    );
    await _settings(tester);
    expect(key('add-runtime-claude-code'), findsNothing);
    expect(key('add-runtime-omp'), findsOneWidget);
    expect(key('runtime-reset-builtin:codex'), findsOneWidget);
    expect(key('runtime-start-builtin:codex'), findsNothing);
  });

  uiTest('long names and managed flags keep actions reachable and safe', (
    tester,
  ) async {
    final profile = RuntimeProfile(
      id: 'omp-blocked',
      name: 'long profile ' * 14,
      runtimeKind: 'omp',
      executable: '/opt/fixture/omp',
      model: 'long model ' * 14,
      args: const ['--thinking', 'low'],
    );
    await pumpRig(tester, _host(profiles: [profile]));
    await _settings(tester);
    final row = key('runtime-row-omp-blocked');
    expect(textWithin(row, profile.name), findsOneWidget);
    expect(textWithin(row, profile.model!), findsOneWidget);
    expect(
      tester.widget<OutlinedButton>(key('runtime-start-omp-blocked')).onPressed,
      isNull,
    );
    expect(key('runtime-edit-omp-blocked'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  void resize(WidgetTester tester, Size size) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
  }

  uiTest('overview has one heading row and a left host footer', (tester) async {
    await pumpRig(tester, _host());
    resize(tester, const Size(1100, 660));
    await tester.pump();
    await _settings(tester);
    final sidebar = key('settings-section-list');
    final heading = key('settings-content-heading');
    final close = key('close-settings');
    final footer = key('settings-host-footer');
    expect(tester.getSize(sidebar).width, 210);
    final card = tester.getRect(key('settings-permissions-card'));
    final row = tester.getRect(key('runtime-row-claude-opus-long'));
    expect(card.left - tester.getRect(sidebar).right, closeTo(26, 1));
    expect(1100 - card.right, 26);
    expect(row.left, card.left);
    expect(row.right, card.right);
    expect(
      tester.getRect(key('runtime-remove-claude-opus-long')).right,
      lessThan(row.right),
    );
    expect(tester.getCenter(heading).dy, tester.getCenter(close).dy);
    expect(tester.getSize(footer).height, 24);
    expect(tester.getBottomLeft(footer).dy, 660);
    expect(
      tester.getTopLeft(find.text('Protocol version 5')).dx,
      lessThan(260),
    );
  });

  uiTest('six aligned Codex fields fit before scrolling', (tester) async {
    await pumpRig(
      tester,
      _host(
        codexSettings: true,
        profiles: [_codex],
        level: PermissionLevel.acceptEdits,
      ),
    );
    await _settings(tester);
    await _edit(tester, _codex.id);
    resize(tester, const Size(820, 430));
    await tester.pumpAndSettle();
    final grid = key('settings-profile-grid');
    final bounds = tester.getRect(key('settings-content'));
    final commandWidth = tester
        .getSize(key('runtime-profile-executable'))
        .width;
    for (final id in ['model', 'effort-agent', 'permissions-follow']) {
      expect(
        tester.getSize(key('runtime-profile-$id')).width,
        lessThan(commandWidth),
      );
    }
    double? labelLeft;
    double? fieldLeft;
    double? previousTop;
    for (final (label, id) in [
      ('Name', 'runtime-profile-name'),
      ('Command', 'runtime-profile-executable'),
      ('Model', 'runtime-profile-model'),
      ('Reasoning effort', 'runtime-profile-effort-agent'),
      ('Permissions', 'runtime-profile-permissions-follow'),
      ('Arguments', 'runtime-profile-args'),
    ]) {
      final labelBounds = tester.getRect(
        find.descendant(of: grid, matching: find.text(label)),
      );
      final field = tester.getRect(key(id));
      expect(labelBounds.left, labelLeft ??= labelBounds.left);
      expect(field.left, fieldLeft ??= field.left);
      expect(labelBounds.right, lessThan(field.left));
      if (previousTop != null) expect(field.top, greaterThan(previousTop));
      expect(field.bottom, lessThanOrEqualTo(bounds.bottom));
      previousTop = field.top;
    }
    expect(key('runtime-kind'), findsNothing);
  });

  uiTest('inactive Codex selectors explain who decides', (tester) async {
    await pumpRig(tester, _host(profiles: [_codex]));
    await _settings(tester);
    await _edit(tester, _codex.id);
    final grid = key('settings-profile-grid');
    expect(textWithin(grid, 'Codex uses its own config'), findsOneWidget);
    expect(tester.widget<TextField>(_model).enabled, isFalse);
    for (final id in ['effort-agent', 'permissions-follow']) {
      expect(
        tester
            .widget<DropdownButtonFormField<String>>(key('runtime-profile-$id'))
            .onChanged,
        isNull,
      );
    }
  });

  uiTest('Other survives an environment refusal in the grid', (tester) async {
    final host = _host(
      profiles: [_codex],
      codexSettings: true,
      models: const {
        'codex': ['reported-model'],
      },
    );
    await pumpRig(tester, host);
    await _settings(tester);
    await _edit(tester, _codex.id);
    resize(tester, const Size(820, 430));
    await tester.pumpAndSettle();
    await _tap(tester, key('runtime-model-choice'));
    await _tap(tester, find.text('Other...').hitTestable());
    await tester.enterText(_model, 'custom-model');
    await tester.pumpAndSettle();
    host.runtimeSaveError = RpcException(
      ErrorCode.invalidProfile,
      'Environment value is not accepted.',
      {'field': 'env'},
    );
    await _tap(tester, _save);
    final error = find.text('Environment value is not accepted.');
    expect(error, findsOneWidget);
    final viewport = tester.getRect(key('settings-content'));
    expect(viewport.contains(tester.getCenter(error)), isTrue);
    expect(_field(tester, _model), 'custom-model');
    expect(host.runtimes.profiles.single, _codex);
  });

  uiTest('compact editor keeps its breadcrumb and menu', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await pumpRig(tester, _host(codexSettings: true));
    resize(tester, const Size(820, 430));
    await tester.pump();
    await _settings(tester);
    await tester.scrollUntilVisible(
      key('runtime-edit-codex-work'),
      80,
      scrollable: find.descendant(
        of: key('settings-runtime-list'),
        matching: find.byType(Scrollable),
      ),
    );
    await _edit(tester, 'codex-work');
    expect(tester.getSize(key('settings-section-list')).width, 150);
    expect(find.text('Back to workbench'), findsNothing);
    expect(key('settings-host-footer'), findsNothing);
    expect(
      find.descendant(
        of: key('settings-content-heading'),
        matching: find.text('Codex work'),
      ),
      findsOneWidget,
    );
    await _tap(tester, find.byTooltip('Settings menu'));
    expect(find.text('Back to workbench'), findsOneWidget);
  });

  uiTest('short editor keeps restart and cleanup reachable', (tester) async {
    resize(tester, const Size(820, 430));
    final host = _host();
    final restarted = _host()..workspaces.add(workspace(2));
    var connections = 0;
    await tester.pumpWidget(
      KumikoApp(
        connector: () async => connections++ == 0 ? host : restarted,
        hostPath: '/scratch/host',
        onExit: () {},
        folderPicker: NoPicker(),
      ),
    );
    await tester.pumpAndSettle();
    await _settings(tester);
    await _edit(tester);
    await tester.enterText(_model, 'kept on restart');
    expect(key('settings-host-footer'), findsNothing);
    host.lose();
    await tester.pumpAndSettle();
    expect(key('settings-recovery'), findsOneWidget);
    await _tap(tester, find.widgetWithText(TextButton, 'Restart host'));
    expect(connections, 2);
    expect(_field(tester, _model), 'kept on restart');
    await _tap(tester, key('cleanup-all'));
    expect(find.text('/work/project-2'), findsWidgets);
    expect(_field(tester, _model), 'kept on restart');
  });

  uiTest('every Settings exit respects Keep editing', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await pumpRig(tester, _host());
    resize(tester, const Size(1100, 660));
    await tester.pump();
    await _settings(tester);
    await _edit(tester);
    await tester.enterText(_model, 'keep this');
    final back = key('settings-back');
    for (final finder in [
      key('settings-caption-gear'),
      key('close-settings'),
      back,
      key('settings-section-agents'),
    ]) {
      await _tap(tester, finder);
      await _tap(tester, find.text('Keep editing'));
      expect(_field(tester, _model), 'keep this');
    }
  });

  uiTest('dirty editor survives narrowing and text scaling', (tester) async {
    resize(tester, const Size(820, 430));
    await pumpRig(tester, _host());
    await _settings(tester);
    await _edit(tester);
    await tester.enterText(_model, 'persistent draft');
    final textController = tester.widget<TextField>(_model).controller;
    for (final width in [720.0, 719.0, 640.0, 820.0]) {
      tester.view.physicalSize = Size(width, 430);
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(_model).controller, same(textController));
      expect(_field(tester, _model), 'persistent draft');
      expect(key('close-settings'), findsOneWidget);
      expect(
        key('settings-section-list'),
        width < 720 ? findsNothing : findsOneWidget,
      );
    }
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    expect(_field(tester, _model), 'persistent draft');
    expect(tester.takeException(), isNull);
  });

  uiTest('window actions accept keyboard input above a Settings dialog', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    const channel = MethodChannel('kumiko/windows_appearance');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final commands = <Object?>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      final args = call.arguments as Map<Object?, Object?>;
      if (call.method == 'settingsWindowCommand') {
        commands.add(args['command']);
      } else if (args['active'] == true) {
        return {
          'active': true,
          'revision': args['revision'],
          'serial': 1,
          'height': 32.0,
          'maximized': false,
          'minimized': false,
        };
      }
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final host = _host();
    await tester.pumpWidget(
      KumikoApp(
        connector: () async => host,
        hostPath: '/scratch/host',
        onExit: () {},
        folderPicker: NoPicker(),
      ),
    );
    await tester.pumpAndSettle();
    await _settings(tester);
    await _edit(tester);
    await tester.enterText(_model, 'dirty');
    await _shortcut(tester);
    expect(find.text('Discard changes?'), findsOneWidget);
    final maximize = key('settings-window-maximize');
    final semantics = tester.ensureSemantics();
    try {
      expect(find.bySemanticsLabel('Maximize'), findsOneWidget);
    } finally {
      semantics.dispose();
    }
    final icon = find.descendant(
      of: maximize,
      matching: find.byIcon(Icons.crop_square),
    );
    final focus = Focus.of(tester.element(icon));
    focus.requestFocus();
    await tester.pump();
    expect(focus.hasPrimaryFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(commands, ['toggleMaximize']);
    await _tap(tester, maximize);
    expect(commands, ['toggleMaximize', 'toggleMaximize']);
    expect(find.text('Discard changes?'), findsOneWidget);
    await _tap(tester, find.text('Keep editing'));
    expect(_field(tester, _model), 'dirty');
  });

  uiTest(
    'caption projects system colors during contrast mode and restores Lattice',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      const channel = MethodChannel('kumiko/windows_appearance');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      var activeRevision = 0;
      Map<String, Object?> metrics(int serial, {Map<String, int>? colors}) => {
        'active': true,
        'revision': activeRevision,
        'serial': serial,
        'height': 32.0,
        'maximized': false,
        'minimized': false,
        'systemColors': ?colors,
      };
      messenger.setMockMethodCallHandler(channel, (call) async {
        final args = call.arguments as Map<Object?, Object?>;
        if (args['active'] != true) return null;
        activeRevision = args['revision'] as int;
        return metrics(1);
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      await pumpRig(tester, _host());
      await _settings(tester);
      final gear = key('settings-caption-gear');
      final caption = find
          .ancestor(of: gear, matching: find.byType(Material))
          .first;
      final original = tester.widget<Material>(caption).color;
      Future<void> update(Map<String, Object?> value) async {
        await messenger.handlePlatformMessage(
          channel.name,
          channel.codec.encodeMethodCall(
            MethodCall('settingsFrameMetrics', value),
          ),
          (_) {},
        );
        await tester.pump();
      }

      const systemBackground = Color(0xff0000ff);
      await update(
        metrics(2, colors: {'background': systemBackground.toARGB32()}),
      );
      expect(tester.widget<Material>(caption).color, systemBackground);
      await update(metrics(3));
      expect(tester.widget<Material>(caption).color, original);
    },
  );

  for (final platform in [TargetPlatform.linux, TargetPlatform.macOS]) {
    uiTest('Linux and macOS keep Settings tools in the client ($platform)', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = platform;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      await pumpRig(tester, _host());
      await _settings(tester);
      expect(find.text('Kumiko — Settings'), findsOneWidget);
      expect(key('settings-window-close'), findsNothing);
      await _tap(tester, key('settings-caption-gear'));
      expect(_page, findsNothing);
    });
  }

  uiTest('late mode and metrics replies cannot revive the old band', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    const channel = MethodChannel('kumiko/windows_appearance');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final entry = Completer<Map<String, Object?>>();
    final transitions = <Map<Object?, Object?>>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method != 'setSettingsFrame') return null;
      final arguments = call.arguments as Map<Object?, Object?>;
      transitions.add(arguments);
      if (arguments['active'] == true) return entry.future;
      return {'active': false, 'revision': arguments['revision'], 'serial': 0};
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await pumpRig(tester, _host());
    await _shortcut(tester);
    final first = transitions.where((call) => call['active'] == true);
    expect(first, hasLength(1), reason: 'Opening Settings requests a caption');
    final revision = first.single['revision'] as int;
    await _shortcut(tester);
    expect(_page, findsNothing);
    entry.complete({
      'active': true,
      'revision': revision,
      'serial': 1,
      'height': 32.0,
      'maximized': false,
      'minimized': false,
    });
    await tester.pumpAndSettle();
    expect(key('settings-window-close'), findsNothing);
    expect(transitions.last['active'], false);
    expect(transitions.last['revision'] as int, greaterThan(revision));
  });

  uiTest(
    'failed entry restores native controls and usable in-page navigation',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      const channel = MethodChannel('kumiko/windows_appearance');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      var refused = false;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method != 'setSettingsFrame') return null;
        final arguments = call.arguments as Map<Object?, Object?>;
        if (arguments['active'] == true) {
          refused = true;
          throw PlatformException(
            code: 'settings-frame',
            message: 'Fixture fault',
          );
        }
        return {
          'active': false,
          'revision': arguments['revision'],
          'serial': 0,
        };
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      await pumpRig(tester, _host());
      await _settings(tester);
      expect(
        refused,
        isTrue,
        reason: 'The runner must receive the entry request',
      );
      expect(_page, findsOneWidget);
      expect(key('settings-window-close'), findsNothing);
      await _shortcut(tester);
      expect(_page, findsNothing);
    },
  );
  uiTest(
    'shortcut opens above a terminal, never types into it, and restores focus',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final host = _host();
      final rig = await pumpRig(tester, host);
      await launch(tester);
      final surface = rig.surfaces.last;
      surface.requestFocus();
      await tester.pump();
      final focus = FocusManager.instance.primaryFocus;
      final terminal = host.terminals.values.single;
      await _shortcut(tester);
      expect(_page, findsOneWidget);
      expect(find.text('Agents'), findsWidgets);
      expect(terminal.written, isEmpty);
      expect(FocusManager.instance.primaryFocus, isNot(same(focus)));
      await _shortcut(tester);
      await tester.pumpAndSettle();
      expect(_page, findsNothing);
      expect(FocusManager.instance.primaryFocus, same(focus));
      expect(terminal.written, isEmpty);
    },
  );

  uiTest(
    'Settings toggles back to the chat composer and leaves keys with an upper dialog',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final rig = await pumpRig(tester, _host());
      await rig.controller.launchAgent(profileId: _claude.id);
      await flush(tester);
      final pane = rig.layout.panes.single;
      final composer = rig.controller.agents.linkOf(pane.id)!.promptFocus;
      composer.requestFocus();
      await tester.pump();
      expect(FocusManager.instance.primaryFocus, same(composer));
      await _shortcut(tester);
      expect(_page, findsOneWidget);
      await _shortcut(tester);
      await tester.pumpAndSettle();
      expect(_page, findsNothing);
      expect(FocusManager.instance.primaryFocus, same(composer));

      await _settings(tester);
      await _edit(tester);
      await tester.enterText(_model, 'opus');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Discard changes?'), findsOneWidget);
      await _shortcut(tester);
      expect(find.text('Discard changes?'), findsOneWidget);
      await _tap(tester, find.text('Keep editing'));
      expect(_field(tester, _model), 'opus');
    },
  );

  uiTest(
    'real app root keeps the Settings form and permits host restart while it is open',
    (tester) async {
      final first = _host();
      final second = _host();
      var launches = 0;
      await tester.pumpWidget(
        KumikoApp(
          connector: () async => launches++ == 0 ? first : second,
          hostPath: '/scratch/host',
          onExit: () {},
          folderPicker: NoPicker(),
        ),
      );
      await tester.pumpAndSettle();
      await _settings(tester);
      await _edit(tester);
      await tester.enterText(_model, 'opus');
      first.lose();
      await tester.pumpAndSettle();
      expect(_page, findsOneWidget);
      expect(_field(tester, _model), 'opus');
      expect(tester.widget<FilledButton>(_save).onPressed, isNull);
      await _tap(tester, find.widgetWithText(TextButton, 'Restart host'));
      expect(launches, 2);
      expect(_field(tester, _model), 'opus');
      expect(tester.widget<FilledButton>(_save).onPressed, isNotNull);
    },
  );

  uiTest('launcher offers Agent settings rather than Runtime profiles', (
    tester,
  ) async {
    await pumpRig(tester, _host());
    await _tap(tester, key('add-tab'));
    expect(find.text('Runtime profiles...'), findsNothing);
    await _tap(tester, find.text('Agent settings...'));
    expect(_page, findsOneWidget);
    expect(key('settings-section-agents'), findsOneWidget);
  });

  uiTest('settings shortcut is inert until the workbench loads', (
    tester,
  ) async {
    final gate = Completer<void>();
    final host = _host()..loadGate = gate;
    await pumpRig(tester, host);
    await _shortcut(tester);
    expect(find.text('Loading the workbench...'), findsOneWidget);
    expect(_page, findsNothing);
    gate.complete();
    await tester.pumpAndSettle();
    await _shortcut(tester);
    expect(_page, findsOneWidget);
  });

  uiTest(
    'a terminal keeps receiving output under Settings without changing its layout',
    (tester) async {
      final host = _host();
      final rig = await pumpRig(tester, host);
      await launch(tester);
      final terminal = host.terminals.values.single;
      final surface = rig.surfaces.last;
      terminal.send(Uint8List.fromList(utf8.encode('first;')));
      await _settings(tester);
      terminal.send(Uint8List.fromList(utf8.encode('second;')));
      await tester.pump();
      await _tap(tester, find.text('Back to workbench'));
      expect(utf8.decode(surface.fedAll), 'first;second;');
      expect(rig.surfaces.last, same(surface));
      expect(rig.layout.activeTab, rig.layout.tabs.single.id);
      expect(rig.layout.focusedPane, rig.terminalPanes.single.id);
    },
  );

  uiTest('settings opened after host loss show no stale rows or level', (
    tester,
  ) async {
    final host = _host();
    final rig = await pumpRig(tester, host);
    host.lose();
    rig.controller.detach();
    await tester.pumpAndSettle();
    await _settings(tester);
    expect(_page, findsOneWidget);
    expect(
      find.textContaining('host is needed', findRichText: true),
      findsOneWidget,
    );
    expect(find.text('Claude long'), findsNothing);
    expect(find.text('Permissions for all agents'), findsNothing);
  });

  uiTest(
    'settings suppress New terminal and preserve an edited form through host loss',
    (tester) async {
      final host = _host();
      final rig = await pumpRig(tester, host);
      await launch(tester);
      await _settings(tester);
      await _edit(tester);
      await tester.enterText(_model, 'opus');
      final openBefore = host.opened.length;
      await sendShortcut(tester);
      expect(host.opened, hasLength(openBefore));
      expect(rig.layout.activeTab, rig.layout.tabs.single.id);
      expect(_field(tester, _model), 'opus');
      host.lose();
      rig.controller.detach();
      await tester.pumpAndSettle();
      expect(_page, findsOneWidget);
      expect(_field(tester, _model), 'opus');
      expect(find.textContaining('host is not connected'), findsWidgets);
      expect(tester.widget<FilledButton>(_save).onPressed, isNull);
    },
  );

  uiTest(
    'wide Settings shows Agents alone and narrow Settings folds row actions',
    (tester) async {
      await pumpRig(tester, _host(), size: const Size(1280, 900));
      await _settings(tester);
      expect(key('settings-section-list'), findsOneWidget);
      expect(
        inside('settings-section-list', find.text('Agents')),
        findsOneWidget,
      );
      expect(key('settings-section-menu'), findsNothing);
      expect(key('runtime-edit-claude-opus-long'), findsOneWidget);
      tester.view.physicalSize = const Size(640, 900);
      await tester.pumpAndSettle();
      expect(key('settings-section-list'), findsNothing);
      expect(key('settings-section-menu'), findsOneWidget);
      expect(key('runtime-start-claude-opus-long'), findsOneWidget);
      expect(key('runtime-edit-claude-opus-long'), findsNothing);
      await _tap(tester, key('runtime-more-claude-opus-long'));
      for (final action in [
        'Set default',
        'Edit',
        'Copy as new profile',
        'Remove',
      ]) {
        expect(find.text(action), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    },
  );

  uiTest(
    'Esc closes a clean form but prompts before discarding an edited model',
    (tester) async {
      final host = _host();
      await pumpRig(tester, host);
      await _settings(tester);
      await _edit(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(_page, findsNothing);
      expect(find.text('Discard changes?'), findsNothing);
      await _settings(tester);
      await _edit(tester);
      await tester.enterText(_model, 'opus');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Discard changes?'), findsOneWidget);
      await _tap(tester, find.text('Keep editing'));
      expect(_field(tester, _model), 'opus');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await _tap(tester, _discard);
      expect(_page, findsNothing);
      expect(
        host.runtimes.profiles.singleWhere((p) => p.id == _claude.id).model,
        isNull,
      );
    },
  );

  uiTest(
    'profile Start uses the current project and does not change its default',
    (tester) async {
      final host = _host();
      await pumpRig(tester, host);
      await _settings(tester);
      await _tap(tester, key('runtime-start-claude-opus-long'));
      expect(_page, findsNothing);
      expect(host.agentStarts.single.workspaceId, 'A');
      expect(host.agentStarts.single.runtimeProfileId, _claude.id);
      expect(
        host.calls.where((c) => c.startsWith('runtime/setDefault')),
        isEmpty,
      );
    },
  );

  uiTest('Scratch disables Start; missing default stays visible in its group', (
    tester,
  ) async {
    await pumpRig(tester, _host(scratch: true));
    await _settings(tester);
    final start = key('runtime-start-claude-opus-long');
    expect(tester.widget<OutlinedButton>(start).onPressed, isNull);
    expect(
      find.ancestor(
        of: start,
        matching: find.byTooltip('Select a project folder to start a chat.'),
      ),
      findsOneWidget,
    );
    expect(
      inside('runtime-group-codex', find.textContaining('codex-nightly')),
      findsOneWidget,
    );
  });

  uiTest('permissions rows and picker name each agent’s effective level', (
    tester,
  ) async {
    await pumpRig(tester, _host(level: PermissionLevel.approveForMe));
    await _settings(tester);
    expect(
      inside(
        'runtime-group-claude-code',
        find.textContaining('Approve for me'),
      ),
      findsOneWidget,
    );
    expect(
      inside(
        'runtime-group-omp',
        find.textContaining('Accept edits) instead of Approve for me'),
      ),
      findsOneWidget,
    );
    expect(
      inside(
        'runtime-group-codex',
        find.textContaining(
          'Model, Effort, Permissions from your Codex config',
        ),
      ),
      findsOneWidget,
    );
    await _tap(tester, key('agents-permissions'));
    expect(find.textContaining('OMP uses Accept edits instead'), findsWidgets);
    expect(find.textContaining('from your Codex config'), findsWidgets);
  });

  uiTest(
    'negotiated Codex Settings shows effective level and permits profile fields',
    (tester) async {
      await pumpRig(
        tester,
        _host(codexSettings: true, level: PermissionLevel.ask),
      );
      await _settings(tester);
      expect(
        inside('runtime-group-codex', find.textContaining('Ask')),
        findsOneWidget,
      );
      await _tap(tester, key('agents-permissions'));
      expect(find.text('Codex: Accept edits'), findsOneWidget);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      await _edit(tester, _codex.id);
      expect(tester.widget<TextField>(_model).enabled, isTrue);
      expect(find.textContaining('Codex uses its own config'), findsNothing);
      final args = key('runtime-profile-args');
      await tester.enterText(
        args,
        'app-server\n--model=managed\n-c\nfeatures.hooks=false',
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('--model=managed sets Model'), findsOneWidget);
      expect(find.textContaining('Use managed for this profile'), findsNothing);
      await _tap(tester, find.text('Remove the argument'));
      expect(_field(tester, args), 'app-server\n-c\nfeatures.hooks=false');
    },
  );

  uiTest('Claude models are offered with Other; Codex settings are disabled', (
    tester,
  ) async {
    await pumpRig(
      tester,
      _host(
        models: const {
          'claude-code': ['default', 'opus', 'sonnet'],
        },
      ),
    );
    await _settings(tester);
    await _edit(tester);
    await _tap(tester, key('runtime-model-choice'));
    for (final label in ['default', 'opus', 'sonnet', 'Other...']) {
      expect(find.text(label), findsWidgets);
    }
    await _tap(tester, find.text('Other...').last);
    await tester.enterText(_model, 'custom-model');
    expect(_field(tester, _model), 'custom-model');
    await _tap(tester, key('runtime-profile-cancel'));
    await _tap(tester, _discard);
    await _edit(tester, _codex.id);
    expect(tester.widget<TextField>(_model).enabled, isFalse);
    expect(find.textContaining('Codex uses its own config'), findsWidgets);
    expect(
      tester.widget<TextField>(key('runtime-profile-executable')).enabled,
      isTrue,
    );
  });

  for (final (args, conversion, remaining)
      in <(List<String>, String?, List<String>)>[
        (
          ['--mode', 'rpc', '--approval-mode', 'yolo'],
          'Use Full access for this profile',
          ['--mode', 'rpc'],
        ),
        (
          ['--mode', 'rpc', '--approval-mode', 'always-ask-cached'],
          null,
          ['--mode', 'rpc'],
        ),
        (
          ['--approval-mode=write', '--config', 'agent.json', '--auto-approve'],
          null,
          ['--config', 'agent.json'],
        ),
        (['--mode', 'rpc', '--thinking'], null, ['--mode', 'rpc']),
        (
          ['--auto-approve', '--mode', 'rpc', '--auto-approve'],
          'Use Full access for this profile',
          ['--mode', 'rpc'],
        ),
      ]) {
    uiTest('managed arguments ${args.join(' ')} require explicit fix', (
      tester,
    ) async {
      final host = _host(
        profiles: [
          RuntimeProfile(
            id: _omp.id,
            name: _omp.name,
            runtimeKind: 'omp',
            executable: '/omp',
            args: args,
          ),
        ],
      );
      await pumpRig(tester, host);
      await _settings(tester);
      await _edit(tester, _omp.id);
      expect(tester.widget<FilledButton>(_save).onPressed, isNull);
      expect(host.runtimes.profiles.single.args, args);
      final remove = find.text('Remove the argument');
      expect(remove, findsOneWidget);
      if (conversion != null) {
        await _tap(tester, find.text(conversion));
      } else {
        expect(find.textContaining(' for this profile'), findsNothing);
        await _tap(tester, remove);
      }
      expect(_field(tester, key('runtime-profile-args')), remaining.join('\n'));
      expect(host.runtimes.profiles.single.args, args);
      await _tap(tester, _save);
      expect(host.runtimes.profiles.single.args, remaining);
      if (conversion != null) {
        expect(
          host.runtimes.profiles.single.permissions,
          PermissionLevel.fullAccess,
        );
      }
    });
  }

  for (final edited in [false, true]) {
    uiTest(
      'leaving a managed argument keeps it and its row mark (edited: $edited)',
      (tester) async {
        const legacy = RuntimeProfile(
          id: 'omp-fast',
          name: 'OMP fast',
          runtimeKind: 'omp',
          executable: '/omp',
          args: ['--mode', 'rpc', '--approval-mode', 'yolo'],
        );
        final host = _host(profiles: [legacy]);
        await pumpRig(tester, host);
        await _settings(tester);
        await _edit(tester, legacy.id);
        expect(
          find.text('--approval-mode yolo sets Permissions.'),
          findsOneWidget,
        );
        expect(tester.widget<FilledButton>(_save).onPressed, isNull);
        if (edited) {
          final name = key('runtime-profile-name');
          await tester.ensureVisible(name);
          await tester.enterText(name, 'Unsaved name');
        }

        await _tap(tester, key('runtime-profile-cancel'));
        if (edited) {
          await _tap(tester, _discard);
        } else {
          expect(find.text('Discard changes?'), findsNothing);
        }

        expect(key('runtime-profile-args'), findsNothing);
        expect(host.runtimes.profiles.single.args, legacy.args);
        expect(host.runtimes.profiles.single.name, legacy.name);
        expect(
          inside(
            'runtime-group-omp',
            find.text('Managed arguments: --approval-mode'),
          ),
          findsOneWidget,
        );
      },
    );
  }

  uiTest(
    'model byte limit and environment errors are shown without losing edits',
    (tester) async {
      final host = _host();
      await pumpRig(tester, host);
      await _settings(tester);
      await _edit(tester);
      final invalid = '😀' * 65;
      await tester.enterText(_model, invalid);
      await _tap(tester, _save);
      expect(find.textContaining('256 bytes'), findsOneWidget);
      expect(_field(tester, _model), invalid);
      expect(
        host.runtimes.profiles.singleWhere((p) => p.id == _claude.id).model,
        isNull,
      );
    },
  );

  uiTest(
    'copy uses composed built-in launch and truncates its name before copy',
    (tester) async {
      final builtin = RuntimeProfile(
        id: 'builtin:claude-code',
        name: '界' * 85,
        runtimeKind: 'claude-code',
        executable: '/node',
        baseArgs: const ['/acp.js'],
        program: '/claude',
        args: const ['--extra'],
        env: const {'FOO': 'bar'},
        model: 'opus',
        reasoningEffort: ReasoningEffort.high,
        permissions: PermissionLevel.ask,
      );
      final host = _host(profiles: [builtin]);
      await pumpRig(tester, host);
      await _settings(tester);
      await _tap(tester, key('runtime-copy-builtin:claude-code'));
      final name = _field(tester, key('runtime-profile-name'));
      expect(name, '${'界' * 83} copy');
      expect(utf8.encode(name).length, lessThanOrEqualTo(256));
      await _tap(tester, _save);
      final copy = host.runtimes.profiles.singleWhere((p) => !p.isBuiltin);
      expect(copy.executable, '/node');
      expect(copy.args, ['/acp.js', '--extra']);
      expect(copy.env, {'FOO': 'bar', 'CLAUDE_CODE_EXECUTABLE': '/claude'});
      expect(
        (copy.model, copy.reasoningEffort, copy.permissions),
        ('opus', ReasoningEffort.high, PermissionLevel.ask),
      );
    },
  );

  for (final edited in [false, true]) {
    uiTest(
      edited
          ? 'runtimes: Copy keeps an edited Command'
          : 'runtimes: Copy of an unedited built-in',
      (tester) async {
        const builtin = RuntimeProfile(
          id: 'builtin:omp',
          name: 'OMP (built-in)',
          runtimeKind: 'omp',
          executable: '/omp',
          baseArgs: ['--mode', 'rpc'],
        );
        final host = _host(profiles: [builtin]);
        await pumpRig(tester, host);
        await _settings(tester);
        if (edited) {
          await _edit(tester, builtin.id);
          final command = key('runtime-profile-executable');
          await tester.ensureVisible(command);
          await tester.enterText(command, '/omp-override');
          await _tap(tester, _save);
        }

        await _tap(tester, key('runtime-copy-${builtin.id}'));
        await _tap(tester, _save);
        if (edited) {
          await _tap(tester, key('runtime-reset-${builtin.id}'));
          expect(
            host.runtimes.profiles.singleWhere((p) => p.isBuiltin).executable,
            '/omp',
          );
        }
        final copy = host.runtimes.profiles.singleWhere((p) => !p.isBuiltin);
        expect(copy.runtimeKind, 'omp');
        expect(copy.executable, edited ? '/omp-override' : '/omp');
        expect(copy.args, ['--mode', 'rpc']);
      },
    );
  }

  uiTest(
    'choosing a level uses the mutation snapshot and a refused level is not shown',
    (tester) async {
      final host = _host();
      final rig = await pumpRig(tester, host);
      await _settings(tester);
      final listRequests = host.calls
          .where((call) => call == 'runtime/list')
          .length;
      await _tap(tester, key('agents-permissions'));
      await _tap(tester, key('agents-permission-acceptEdits'));
      expect(rig.controller.runtimes?.level, PermissionLevel.acceptEdits);
      expect(
        host.calls.where((call) => call == 'runtime/list'),
        hasLength(listRequests),
      );
      expect(
        inside(
          'runtime-group-claude-code',
          find.textContaining('all agents (Accept edits)'),
        ),
        findsOneWidget,
      );
      expect(
        inside(
          'runtime-group-omp',
          find.textContaining('all agents (Accept edits)'),
        ),
        findsOneWidget,
      );
      expect(
        inside(
          'runtime-group-codex',
          find.textContaining(
            'Model, Effort, Permissions from your Codex config',
          ),
        ),
        findsOneWidget,
      );
      host.runtimeLevelError = RpcException(
        ErrorCode.storeError,
        'level write refused',
      );
      await _tap(tester, key('agents-permissions'));
      await _tap(tester, key('agents-permission-ask'));
      expect(rig.controller.runtimes?.level, PermissionLevel.acceptEdits);
      expect(find.text('level write refused'), findsOneWidget);
    },
  );

  uiTest(
    'Save and make default is one mutation and a refused save stays in the form',
    (tester) async {
      final host = _host();
      await pumpRig(tester, host);
      await _settings(tester);
      await _tap(tester, key('add-runtime-profile'));
      await tester.enterText(key('runtime-profile-name'), 'Claude long run');
      await tester.enterText(key('runtime-profile-executable'), '/adapter');
      await _tap(tester, key('make-runtime-default'));
      host.runtimeSaveError = RpcException(
        ErrorCode.invalidProfile,
        'Environment name cannot contain =.',
        {'field': 'env'},
      );
      await _tap(tester, _save);
      expect(find.text('Environment name cannot contain =.'), findsOneWidget);
      expect(_field(tester, key('runtime-profile-name')), 'Claude long run');
      expect(host.runtimes.profiles, hasLength(3));
      host.runtimeSaveError = null;
      await _tap(tester, _save);
      final added = host.runtimes.profiles.singleWhere(
        (p) => p.name == 'Claude long run',
      );
      expect(host.runtimes.defaultFor('claude-code')?.profileId, added.id);
      expect(
        host.calls.where((c) => c.startsWith('runtime/setDefault')),
        isEmpty,
      );
      expect(
        inside('runtime-row-${added.id}', find.text('default')),
        findsOneWidget,
      );
    },
  );

  uiTest(
    'unknown Save outcome preserves the form and Save after reconnect uses its original id',
    (tester) async {
      final first = _host();
      final rig = await pumpRig(tester, first);
      await _settings(tester);
      await _tap(tester, key('add-runtime-profile'));
      await tester.enterText(key('runtime-profile-name'), 'Lost answer');
      await tester.enterText(key('runtime-profile-executable'), '/adapter');
      final reply = Completer<void>();
      first.runtimeSaveReply = reply;
      await _tap(tester, _save);
      final committed = first.runtimes.profiles.singleWhere(
        (p) => p.name == 'Lost answer',
      );
      first.lose();
      rig.controller.detach();
      await tester.pumpAndSettle();
      expect(
        find.textContaining('save may or may not have happened'),
        findsOneWidget,
      );
      expect(_field(tester, key('runtime-profile-name')), 'Lost answer');
      expect(tester.widget<FilledButton>(_save).onPressed, isNull);
      final replacement = _host()..runtimes = first.runtimes;
      await rig.controller.attach(replacement);
      await tester.pumpAndSettle();
      await _tap(tester, _save);
      reply.complete();
      await tester.pumpAndSettle();
      expect(
        replacement.runtimes.profiles
            .where((p) => p.name == 'Lost answer')
            .map((p) => p.id),
        [committed.id],
      );
    },
  );

  uiTest(
    'built-in Edit and Reset keep the detected adapter and discard the edited model',
    (tester) async {
      const builtin = RuntimeProfile(
        id: 'builtin:claude-code',
        name: 'Claude (built-in)',
        runtimeKind: 'claude-code',
        executable: '/node',
        baseArgs: ['/acp.js'],
      );
      final host = _host(profiles: [builtin]);
      await pumpRig(tester, host);
      await _settings(tester);
      await _edit(tester, builtin.id);
      expect(_field(tester, key('runtime-profile-executable')), isEmpty);
      await tester.enterText(_model, 'opus');
      await _tap(tester, _save);
      expect(host.runtimes.profiles.single.model, 'opus');
      expect(host.runtimes.profiles.single.executable, '/node');
      await _tap(tester, key('runtime-reset-${builtin.id}'));
      expect(host.runtimes.profiles.single.model, isNull);
      expect(key('runtime-reset-${builtin.id}'), findsNothing);
      expect(key('runtime-edit-${builtin.id}'), findsOneWidget);
    },
  );

  uiTest('retained built-in edits offer only Reset', (tester) async {
    await pumpRig(
      tester,
      _host(
        profiles: [_claude],
        retainedEdits: const [
          RuntimeRetainedEdit(
            id: 'builtin:codex',
            name: 'Codex (built-in)',
            runtimeKind: 'codex',
            reason: RuntimeRetainedEditReason.notDetected,
          ),
        ],
      ),
    );
    await _settings(tester);
    expect(
      inside('runtime-group-codex', find.textContaining('Not detected')),
      findsOneWidget,
    );
    expect(key('runtime-reset-builtin:codex'), findsOneWidget);
    expect(key('runtime-start-builtin:codex'), findsNothing);
    expect(key('runtime-edit-builtin:codex'), findsNothing);
    expect(key('runtime-copy-builtin:codex'), findsNothing);
  });
}
