import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:host_protocol/host_protocol.dart';

import '../layout_geometry.dart';
import '../terminal/profiles_dialog.dart';
import '../theme/interaction_card.dart';
import '../theme/kumiko_theme.dart';
import 'agent_controller.dart';
import 'native_question_form.dart';
import 'agent_transcript_list.dart';
import 'codex_session_lines.dart';

class AgentStatusChip extends StatelessWidget {
  const AgentStatusChip(this.label, {super.key, this.compact = false});
  final String label;
  final bool compact;
  @override
  Widget build(BuildContext context) {
    final theme = KumikoTheme.of(context);
    final space = theme.spacing;
    final color = switch (label) {
      'Waiting for approval' => theme.status.warning.foreground,
      'Running' => theme.accent,
      'Idle' => theme.status.ok.foreground,
      'Failed' => theme.status.error.foreground,
      _ => theme.text.secondary,
    };
    final icon = switch (label) {
      'Waiting for approval' => Icons.front_hand_outlined,
      'Running' => Icons.play_arrow,
      'Idle' => Icons.check_circle_outline,
      'Starting' || 'Stopping' || 'Closing' => Icons.hourglass_top,
      'Failed' => Icons.error_outline,
      'Saved, not running' => Icons.history,
      _ => Icons.stop_circle_outlined,
    };
    return Tooltip(
      message: label,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: compact ? space.md : space.lg, color: color),
          SizedBox(width: space.xs),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: theme.typography.material.labelSmall?.copyWith(
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class AgentPaneView extends StatefulWidget {
  const AgentPaneView({
    super.key,
    required this.controller,
    required this.paneId,
    required this.focused,
    this.chooseRuntimeProfile,
    this.editFailedProfile,
    this.closeFailedStream,
  });
  final AgentController controller;
  final String paneId;
  final bool focused;
  final Future<RuntimeSelection?> Function(RuntimeListResult profiles)?
  chooseRuntimeProfile;
  final VoidCallback? editFailedProfile;
  final VoidCallback? closeFailedStream;
  @override
  State<AgentPaneView> createState() => _AgentPaneViewState();
}

class _AgentPaneViewState extends State<AgentPaneView> {
  AgentLink? _link;
  bool _visible = false;

  void _relink() {
    final link = widget.controller.linkOf(widget.paneId);
    if (!identical(_link, link)) setState(() => _link = link);
  }

  @override
  void initState() {
    super.initState();
    _link = widget.controller.linkOf(widget.paneId);
    widget.controller.addListener(_relink);
  }

  @override
  void didUpdateWidget(AgentPaneView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_relink);
      widget.controller.addListener(_relink);
    }
    _link = widget.controller.linkOf(widget.paneId);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visible = TickerMode.valuesOf(context).enabled;
  }

  @override
  void dispose() {
    widget.controller.removeListener(_relink);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: (_visible ? _link : null) ?? const AlwaysStoppedAnimation(0),
    builder: (context, _) {
      final link = _link;
      if (link == null) return const SizedBox();
      final theme = KumikoTheme.of(context);
      final space = theme.spacing;
      final muted = theme.typography.material.bodySmall?.copyWith(
        color: theme.text.muted,
      );
      final id = widget.paneId;
      final children = link.ompChildren;
      final launchBlocked =
          link.phase == AgentLinkPhase.ended &&
          widget.controller.launchBlocked(link.workspaceId);
      final error = [
        if (link.requiresAuthentication) link.authGuidance,
        ?link.error,
        ?link.transcriptOrderError,
      ].join('\n');
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.all(space.sm),
            child: Row(
              children: [
                Expanded(
                  child: AgentStatusChip(
                    link.statusLabel,
                    key: Key('agent-status-$id'),
                  ),
                ),
                if (link.adapter != null)
                  Flexible(
                    child: Text(
                      '${link.adapter!.name} ${link.adapter!.version}',
                      overflow: TextOverflow.ellipsis,
                      style: muted,
                    ),
                  ),
              ],
            ),
          ),
          if (link.delegatedLabel case final label?)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: space.sm),
              child: Text(label, key: Key('agent-delegated-$id')),
            ),
          if (link.toolsLabel case final label?)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: space.sm),
              child: Text(label, key: Key('agent-tools-$id')),
            ),
          if (link.codexStatus case final status? when status.visible)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: space.sm),
              child: CodexSessionLines(
                preparation: status.preparation,
                sessionHooks: status.sessionHooks,
                turnHooks: status.turnHooks,
                style: muted,
              ),
            ),
          if (link.runtimeKind == 'omp')
            Padding(
              padding: EdgeInsets.symmetric(horizontal: space.sm),
              child: const Text(
                'The approval mode Kumiko chose for this session decides when OMP asks. '
                'Kumiko only answers supported one-shot approvals and does not sandbox OMP.',
              ),
            ),
          if (link.transcript.hiddenEntries > 0)
            Text(
              'Earlier messages hidden (${link.transcript.hiddenEntries} entries)',
              key: Key('agent-hidden-$id'),
            ),
          if (children.isNotEmpty)
            ConstrainedBox(
              constraints: const BoxConstraints(
                maxHeight: LayoutGeometry.agentChildrenHeight,
              ),
              child: SingleChildScrollView(
                padding: EdgeInsets.symmetric(horizontal: space.sm),
                child: Wrap(
                  children: [
                    for (final child in children)
                      TextButton(
                        key: Key('omp-open-child-${child.threadId}'),
                        onPressed:
                            link.live &&
                                !link.closeRequested &&
                                link.runId == child.rootThreadId
                            ? () => widget.controller.openOmpChild(link, child)
                            : null,
                        child: Text(
                          'Subagent ${child.childOrdinal} · ${_ompChildStatus(child.status)}',
                        ),
                      ),
                  ],
                ),
              ),
            ),
          Expanded(
            child: AgentTranscriptList(
              listKey: Key('agent-transcript-$id'),
              key: ObjectKey(link),
              logicalLines: link.transcript.logicalLines,
              visible: _visible,
              rows: [
                for (final entry in link.transcript.entries)
                  if (entry.fields['parentThreadId'] == null ||
                      entry.kind == AgentEventKind.child)
                    entry
                  else
                    const SizedBox.shrink(),
                for (final approval in link.hiddenPendingPermissions)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        approval.awaitingPosition
                            ? 'Pending approval'
                            : 'Pending approval (earlier entry hidden)',
                      ),
                      _permission(link, approval, theme),
                    ],
                  ),
              ],
              literal: (entry) => _entry(link, entry, theme),
            ),
          ),
          if (link.questions.isNotEmpty)
            ConstrainedBox(
              constraints: const BoxConstraints(
                maxHeight: LayoutGeometry.agentQuestionHeight,
              ),
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    for (final question in link.questions.values)
                      NativeQuestionForm(
                        key: ObjectKey(question),
                        question: question,
                        submit: (answers) => widget.controller.answerQuestion(
                          id,
                          question,
                          answers,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          if (error.isNotEmpty)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: space.md),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxHeight: LayoutGeometry.agentErrorHeight,
                ),
                child: SingleChildScrollView(
                  child: SelectableText(
                    error,
                    style: TextStyle(color: theme.status.error.foreground),
                  ),
                ),
              ),
            ),
          if (link.known &&
              link.phase == AgentLinkPhase.ended &&
              link.continueUnavailable != null)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: space.md),
              child: Text(link.continueUnavailable!),
            ),
          if (link.historyWarning case final warning?)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: space.md),
              child: Text(warning),
            ),
          if (link.stopLabel != null)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: space.md),
              child: SelectableText(
                '${link.stopLabel}${link.stopResult?.message == null ? '' : ': ${link.stopResult!.message}'}',
                key: Key('agent-stop-result-$id'),
              ),
            ),
          if (link.phase == AgentLinkPhase.ended)
            Padding(
              padding: EdgeInsets.all(space.sm),
              child: Wrap(
                spacing: space.sm,
                children: [
                  if (link.canContinue)
                    FilledButton(
                      key: Key('agent-continue-$id'),
                      onPressed: launchBlocked
                          ? null
                          : () => widget.controller.continueSession(
                              id,
                              chooseProfile: widget.chooseRuntimeProfile,
                            ),
                      child: const Text('Continue'),
                    ),
                  if (link.canNewSession)
                    OutlinedButton(
                      key: Key('agent-new-$id'),
                      onPressed: launchBlocked
                          ? null
                          : () => widget.controller.newSession(
                              id,
                              chooseProfile: widget.chooseRuntimeProfile,
                              confirmDraftLoss: (paneId, reason) =>
                                  showCloseWarning(context, [
                                    (
                                      paneId: paneId,
                                      title: 'Agent chat',
                                      folder: widget.controller.folderOf(
                                        paneId,
                                      ),
                                      reason: reason,
                                    ),
                                  ]),
                            ),
                      child: const Text('New session'),
                    ),
                  if (link.canStartAnyway)
                    FilledButton(
                      key: Key('agent-start-anyway-$id'),
                      onPressed: launchBlocked
                          ? null
                          : () => widget.controller.startAnyway(id),
                      child: const Text('Start anyway'),
                    ),
                  if (link.canChangeFailedProfile) ...[
                    OutlinedButton(
                      key: Key('agent-another-profile-$id'),
                      onPressed: launchBlocked
                          ? null
                          : () => widget.controller.newSession(
                              id,
                              chooseProfile: widget.chooseRuntimeProfile,
                              forcePicker: true,
                              confirmDraftLoss: (paneId, reason) =>
                                  showCloseWarning(context, [
                                    (
                                      paneId: paneId,
                                      title: 'Agent chat',
                                      folder: widget.controller.folderOf(
                                        paneId,
                                      ),
                                      reason: reason,
                                    ),
                                  ]),
                            ),
                      child: const Text('Start with another profile...'),
                    ),
                    if (widget.editFailedProfile != null)
                      OutlinedButton(
                        key: Key('agent-edit-profile-$id'),
                        onPressed: widget.editFailedProfile,
                        child: const Text('Edit profile'),
                      ),
                  ],
                ],
              ),
            ),
          if (link.streamFailed && widget.closeFailedStream != null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: OutlinedButton(
                key: Key('agent-close-stream-$id'),
                onPressed: widget.closeFailedStream,
                child: const Text('Close'),
              ),
            ),
          if (link.canRetry)
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: space.sm),
                child: FilledButton(
                  key: Key('agent-retry-$id'),
                  onPressed: launchBlocked
                      ? null
                      : () => widget.controller.retry(
                          id,
                          chooseProfile: widget.chooseRuntimeProfile,
                        ),
                  child: const Text('Retry'),
                ),
              ),
            ),
          if (link.adapter != null)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: space.md),
              child: Text(
                'Load: ${link.capabilities.contains('load') ? 'available' : 'unavailable for ${link.adapter!.version}'}'
                ' · Resume: ${link.capabilities.contains('resume') ? 'available' : 'unavailable for ${link.adapter!.version}'}'
                '${link.runtimeKind != 'claude-code' ? '' : ' · Settings: ${link.capabilities.contains('settings')
                          ? 'available'
                          : link.waitingForSettings
                          ? 'checking'
                          : 'unavailable for ${link.adapter!.version}'}'}',
                style: muted,
              ),
            ),
          if (link.draftNotice case final notice?)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: space.md),
              child: Text(
                notice,
                key: Key('agent-draft-notice-$id'),
                style: muted,
              ),
            ),
          if (widget.controller.draftsDisabled && !link.composerHidden)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: space.sm),
              child: Wrap(
                spacing: space.sm,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  OutlinedButton(
                    key: Key('agent-draft-reset-$id'),
                    onPressed: () => widget.controller.resetDraftStorage(
                      id,
                      () => _confirmReset(context),
                    ),
                    child: const Text('Reset draft storage'),
                  ),
                  if (widget.controller.draftResetError case final error?)
                    Text(
                      'Reset failed: $error',
                      key: Key('agent-draft-reset-error-$id'),
                      style: TextStyle(color: theme.status.error.foreground),
                    ),
                ],
              ),
            ),
          if (link.mismatch case final mismatch?)
            Padding(
              padding: EdgeInsets.all(space.sm),
              // A saved path can be long: the notice scrolls within the
              // same bound as the error display.
              child: ConstrainedBox(
                key: Key('agent-mismatch-$id'),
                constraints: const BoxConstraints(
                  maxHeight: LayoutGeometry.agentErrorHeight,
                ),
                child: SingleChildScrollView(
                  child: SelectableText(
                    link.savedPath == null
                        ? mismatch
                        : '$mismatch Saved in ${link.savedPath}.',
                  ),
                ),
              ),
            )
          else if (link.awaitingRecord)
            Padding(
              padding: EdgeInsets.all(space.sm),
              child: Text(
                link.error == null
                    ? "Checking this chat's folder..."
                    : "This chat's folder could not be checked, so it takes "
                          'no text here.',
                key: Key('agent-awaiting-record-$id'),
              ),
            )
          else if (link.composerHidden)
            Padding(
              padding: EdgeInsets.all(space.sm),
              child: Text(
                'This session is open in another pane.',
                key: Key('agent-composer-elsewhere-$id'),
              ),
            )
          else ...[
            if (link.waitingForSettings)
              Padding(
                padding: EdgeInsets.symmetric(horizontal: space.sm),
                child: Text(
                  link.applyingSettings && link.state == AgentState.starting
                      ? 'Applying settings'
                      : 'Waiting for the session’s settings',
                  style: muted,
                ),
              ),
            Padding(
              padding: EdgeInsets.all(space.sm),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  Future<void> send() =>
                      widget.controller.send(id, link.prompt.text);
                  final prompt = Focus(
                    canRequestFocus: false,
                    onKeyEvent: (_, event) =>
                        _handleComposerKey(link, event, send),
                    child: TextField(
                      key: Key('agent-prompt-$id'),
                      controller: link.prompt,
                      focusNode: link.promptFocus,
                      autofocus: widget.focused,
                      enabled: !link.waitingForSettings && !link.streamFailed,
                      minLines: 1,
                      maxLines: 5,
                      decoration: InputDecoration(
                        hintText: switch (link.runtimeKind) {
                          'codex' => 'Message Codex',
                          'omp' => 'Message OMP',
                          _ => 'Message Claude Code',
                        },
                      ),
                    ),
                  );
                  final actions = Wrap(
                    spacing: space.xs,
                    children: [
                      FilledButton(
                        key: Key('agent-send-$id'),
                        onPressed: link.canSend ? send : null,
                        child: const Text('Send'),
                      ),
                      if (link.runtimeKind == 'codex')
                        OutlinedButton(
                          key: Key('agent-steer-$id'),
                          onPressed: link.canSteer
                              ? () => widget.controller.steer(
                                  id,
                                  link.prompt.text,
                                )
                              : null,
                          child: const Text('Steer'),
                        ),
                      OutlinedButton(
                        key: Key('agent-stop-$id'),
                        onPressed: link.canStop
                            ? () => widget.controller.stop(id)
                            : null,
                        child: const Text('Stop'),
                      ),
                    ],
                  );
                  return constraints.maxWidth < LayoutGeometry.composerWide
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [prompt, actions],
                        )
                      : Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(child: prompt),
                            SizedBox(width: space.sm),
                            actions,
                          ],
                        );
                },
              ),
            ),
          ],
        ],
      );
    },
  );

  KeyEventResult _handleComposerKey(
    AgentLink link,
    KeyEvent event,
    VoidCallback send,
  ) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    final enter =
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter;
    if (!enter && key != LogicalKeyboardKey.arrowUp) {
      return KeyEventResult.ignored;
    }

    final prompt = link.prompt;
    final value = prompt.value;
    if (value.composing.isValid) {
      // The Windows engine already consumes IME-processed keys. A raw Enter
      // left unhandled here would reach its multiline newline fallback.
      return enter && defaultTargetPlatform == TargetPlatform.windows
          ? KeyEventResult.handled
          : KeyEventResult.skipRemainingHandlers;
    }
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isControlPressed ||
        keyboard.isAltPressed ||
        keyboard.isMetaPressed) {
      return KeyEventResult.ignored;
    }

    if (enter) {
      if (event is KeyDownEvent) {
        if (keyboard.isShiftPressed) {
          final text = value.text;
          final selection = value.selection;
          final start = selection.isValid ? selection.start : text.length;
          final end = selection.isValid ? selection.end : start;
          prompt.value = TextEditingValue(
            text: text.replaceRange(start, end, '\n'),
            selection: TextSelection.collapsed(offset: start + 1),
          );
        } else {
          send();
        }
      }
      return KeyEventResult.handled;
    }
    final previous = link.lastAcceptedPrompt;
    if (event is KeyDownEvent &&
        !keyboard.isShiftPressed &&
        value.text.isEmpty &&
        previous != null) {
      prompt.value = TextEditingValue(
        text: previous,
        selection: TextSelection.collapsed(offset: previous.length),
      );
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Future<bool> _confirmReset(BuildContext context) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          key: const Key('draft-reset-confirm'),
          title: const Text('Reset draft storage?'),
          content: const Text(
            'Every stored draft will be lost. Text in open composers is '
            'stored again.',
          ),
          actions: [
            TextButton(
              key: const Key('draft-reset-cancel'),
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              key: const Key('draft-reset-ok'),
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Reset draft storage'),
            ),
          ],
        ),
      ) ??
      false;

  Widget _entry(AgentLink link, AgentTranscriptEntry entry, KumikoTheme theme) {
    final permission = entry.permission;
    if (permission != null) return _permission(link, permission, theme);
    final fields = entry.fields;
    if (fields['parentThreadId'] != null) {
      if (entry.kind != AgentEventKind.child) return const SizedBox.shrink();
      return Text(
        'Child ${fields['threadId']}: ${fields['status']}${entry.text.isEmpty ? '' : ': ${entry.text}'}',
      );
    }
    if (entry.kind == AgentEventKind.settings) {
      return SelectableText(entry.text);
    }
    return _readOnlyEntry(theme, entry);
  }

  Widget _permission(
    AgentLink link,
    AgentPermission permission,
    KumikoTheme theme,
  ) {
    final request = permission.request;
    return InteractionCard(
      attention: permission.pending,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SelectableText(request.title),
          // Literal text: the transcript fence renderer would drop and
          // restyle parts of a command or native decision preview.
          if (request.preview != null)
            SelectableText(request.preview!, style: theme.typography.mono),
          Text(permission.label),
          if (request.truncated) const Text('truncated'),
          Wrap(
            spacing: theme.spacing.sm,
            children: [
              for (final option in request.options)
                OutlinedButton(
                  key: Key(
                    'agent-option-${link.paneId}-${request.requestId}-${option.optionId}',
                  ),
                  onPressed:
                      link.connected &&
                          link.live &&
                          !link.closeRequested &&
                          permission.pending &&
                          !permission.replying
                      ? () => widget.controller.replyPermission(
                          link.paneId,
                          request.requestId,
                          option.optionId,
                        )
                      : null,
                  child: Text(option.name),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

String _ompChildStatus(String? status) => switch (status) {
  'running' => 'Running',
  'completed' => 'Completed',
  'failed' => 'Failed',
  'cancelled' || 'aborted' => 'Interrupted',
  _ => 'Activity unconfirmed',
};

class OmpChildPaneView extends StatelessWidget {
  const OmpChildPaneView({
    super.key,
    required this.controller,
    required this.paneId,
  });

  final AgentController controller;
  final String paneId;

  @override
  Widget build(BuildContext context) {
    final view = controller.childViewOf(paneId);
    if (view == null) return const SizedBox();
    return ListenableBuilder(
      listenable: TickerMode.valuesOf(context).enabled
          ? view
          : const AlwaysStoppedAnimation(0),
      builder: (context, _) {
        final theme = KumikoTheme.of(context);
        final hidden =
            (view.history?.hiddenEntries ?? 0) + view.live.hiddenEntries;
        final headings = <Widget>[
          if (view.status.isNotEmpty) Text(_ompChildStatus(view.status)),
          if (view.availability case final label?) Text(label),
          if (hidden != 0) Text('Earlier messages hidden ($hidden entries)'),
          const Text('Earlier history'),
          if (view.historyStatus case final label?) Text(label),
        ];
        return AgentTranscriptList(
          key: ObjectKey(view),
          logicalLines: view.live.logicalLines,
          visible: TickerMode.valuesOf(context).enabled,
          rows: [
            ...headings,
            ...?view.history?.entries,
            const Text('Live activity'),
            ...view.live.entries,
          ],
          literal: (entry) => _readOnlyEntry(theme, entry, userLabel: 'Input'),
        );
      },
    );
  }
}

Widget _readOnlyEntry(
  KumikoTheme theme,
  AgentTranscriptEntry entry, {
  String userLabel = 'You',
}) {
  final fields = entry.fields;
  if (entry.kind == AgentEventKind.tool ||
      entry.kind == AgentEventKind.toolUpdate) {
    final title = fields['title'] ?? 'Tool';
    final kind = fields['toolKind'];
    return Card(
      key: ValueKey(entry),
      child: Padding(
        padding: EdgeInsets.all(theme.spacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SelectableText(kind == null ? '$title' : '$title · $kind'),
            Text(entry.statuses.join(' → ')),
            for (final location in (fields['locations'] as List? ?? const []))
              SelectableText(
                '${(location as Map)['path']}${location['line'] == null ? '' : ':${location['line']}'}',
              ),
            for (final content in (fields['content'] as List? ?? const []))
              _toolContent(theme, (content as Map).cast<String, Object?>()),
            if (fields['truncated'] == true)
              Text(
                'truncated${fields['omittedItems'] == null ? '' : ' · ${fields['omittedItems']} items omitted'}',
              ),
          ],
        ),
      ),
    );
  }
  if (entry.kind == AgentEventKind.plan) {
    return Card(
      child: Padding(
        padding: EdgeInsets.all(theme.spacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Plan'),
            for (final value in (fields['entries'] as List? ?? const []))
              SelectableText(
                '${(value as Map)['status'] ?? ''} · ${value['priority'] ?? ''} · ${value['content'] ?? ''}',
              ),
            if (fields['truncated'] == true) const Text('truncated'),
          ],
        ),
      ),
    );
  }
  if (entry.kind == AgentEventKind.turn && fields['stopReason'] == 'end_turn') {
    return const SizedBox();
  }
  return Padding(
    padding: EdgeInsets.only(bottom: theme.spacing.sm),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (entry.kind == AgentEventKind.user) Text(userLabel),
        if (entry.kind == AgentEventKind.thought)
          Text(
            'Thinking',
            style: theme.typography.emphasis.copyWith(color: theme.text.muted),
          ),
        AgentPlainText(entry.plainText),
        if (fields['truncated'] == true) const Text('truncated'),
      ],
    ),
  );
}

Widget _toolContent(KumikoTheme theme, Json content) =>
    switch (content['type']) {
      'diff' => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SelectableText(
            'Diff · ${content['path'] ?? ''}',
            style: theme.typography.strong,
          ),
          SelectableText.rich(
            TextSpan(
              children: [
                _diffSpan(theme.diff.removal, '- ${content['oldText'] ?? ''}'),
                const TextSpan(text: '\n'),
                _diffSpan(theme.diff.addition, '+ ${content['newText'] ?? ''}'),
              ],
            ),
            style: theme.typography.mono,
          ),
        ],
      ),
      'terminal' => SelectableText('Terminal · ${content['terminalId'] ?? ''}'),
      'content' => AgentPlainText(
        ((content['content'] as Map?)?['text'] ?? '').toString(),
      ),
      _ => AgentPlainText((content['text'] ?? '').toString()),
    };

TextSpan _diffSpan(ColorPair pair, String text) => TextSpan(
  text: text,
  style: TextStyle(color: pair.foreground, backgroundColor: pair.background),
);

/// Plain text only; fenced regions use monospace without a Markdown engine.
class AgentPlainText extends StatelessWidget {
  const AgentPlainText(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) {
    final parts = text.split('```');
    if (parts.length == 1) return SelectableText(text);
    final mono = KumikoTheme.of(context).typography.mono;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < parts.length; i++)
          if (parts[i].isNotEmpty)
            SelectableText(
              i.isOdd && parts[i].contains('\n')
                  ? parts[i].substring(parts[i].indexOf('\n') + 1)
                  : parts[i],
              style: i.isOdd ? mono : null,
            ),
      ],
    );
  }
}
