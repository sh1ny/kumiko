export 'agent_session_header.dart' show AgentDetailItem, AgentRuntimeMark;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:host_protocol/host_protocol.dart';

import '../layout_geometry.dart';
import '../terminal/profiles_dialog.dart';
import '../theme/interaction_card.dart';
import '../theme/kumiko_theme.dart';
import 'agent_controller.dart';
import 'agent_session_header.dart';
import 'native_question_form.dart';
import 'agent_transcript_blocks.dart';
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
      return AgentFoldShortcut(
        onToggleAll: () =>
            link.folds.toggleAll(link.transcript.entries.where(_shownInRoot)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DecoratedBox(
              key: Key('agent-header-$id'),
              decoration: BoxDecoration(
                color: theme.surfaces.sunken,
                border: Border(
                  bottom: BorderSide(
                    color: theme.edges.subtle,
                    width: space.hairline,
                  ),
                ),
              ),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: space.indent,
                  vertical: space.rowInset,
                ),
                child: AgentSessionHeader(
                  link: link,
                  title:
                      '${agentRuntimeName(link.runtimeKind)} · '
                      '${widget.controller.folderOf(id)}',
                  state: AgentStatusChip(
                    link.statusLabel,
                    key: Key('agent-status-$id'),
                  ),
                ),
              ),
            ),
            if (link.codexStatus case final status? when status.visible)
              Padding(
                padding: EdgeInsets.symmetric(horizontal: space.indent),
                child: CodexSessionLines(
                  preparation: status.preparation,
                  sessionHooks: status.sessionHooks,
                  turnHooks: status.turnHooks,
                  style: muted,
                ),
              ),
            if (link.canStartAnyway || link.canChangeFailedProfile)
              Padding(
                padding: EdgeInsets.all(space.sm),
                child: Wrap(
                  spacing: space.sm,
                  children: [
                    if (link.canStartAnyway)
                      FilledButton(
                        key: Key('agent-start-anyway-$id'),
                        onPressed: launchBlocked
                            ? null
                            : () => widget.controller.startAnyway(id),
                        child: const Text('Start anyway'),
                      ),
                    if (link.canChangeFailedProfile)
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
                    if (link.canChangeFailedProfile &&
                        widget.editFailedProfile != null)
                      OutlinedButton(
                        key: Key('agent-edit-profile-$id'),
                        onPressed: widget.editFailedProfile,
                        child: const Text('Edit profile'),
                      ),
                  ],
                ),
              ),
            // Kumiko tools unavailable needs action: its full status and
            // reason show under the header (design D14).
            if (link.tools?.status == AgentToolsStatus.unavailable &&
                link.toolsLabel != null)
              Padding(
                padding: EdgeInsets.only(
                  left: space.indent,
                  top: space.inline,
                  right: space.indent,
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: theme.surfaces.attention,
                    border: Border.all(
                      color: theme.status.warning.foreground,
                      width: space.hairline,
                    ),
                    borderRadius: BorderRadius.circular(theme.radius.medium),
                  ),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: space.md,
                      vertical: space.sm,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.warning_amber_outlined,
                          size: space.lg,
                          color: theme.status.warning.foreground,
                        ),
                        SizedBox(width: space.sm),
                        Expanded(
                          child: Text(
                            link.toolsLabel!,
                            key: Key('agent-tools-notice-$id'),
                            style: theme.typography.agent.notice.copyWith(
                              color: theme.text.secondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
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
                              ? () =>
                                    widget.controller.openOmpChild(link, child)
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
                folds: link.folds,
                logicalLines: link.transcript.logicalLines,
                visible: _visible,
                rows: [
                  ..._withNames(link),
                  for (final approval in link.hiddenPendingPermissions)
                    Column(
                      key: ValueKey((
                        'agent-pending-approval',
                        approval.request.requestId,
                      )),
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
                  padding: EdgeInsets.symmetric(horizontal: space.xl),
                  child: Text(
                    link.applyingSettings && link.state == AgentState.starting
                        ? 'Applying settings'
                        : 'Waiting for the session’s settings',
                    style: muted,
                  ),
                ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  space.xl,
                  space.md,
                  space.xl,
                  space.md,
                ),
                // The composer shares the transcript's column (design D12).
                child: Center(
                  child: ConstrainedBox(
                    key: Key('agent-composer-$id'),
                    constraints: const BoxConstraints(
                      maxWidth: LayoutGeometry.agentColumn,
                    ),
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
                            enabled:
                                !link.waitingForSettings && !link.streamFailed,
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
                        return constraints.maxWidth <
                                LayoutGeometry.composerWide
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
                ),
              ),
            ],
          ],
        ),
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

  /// Whether the root chat shows [entry]: a delegated child's own items stay
  /// out of it, all but its lifecycle line. Ctrl+O uses the same rule, so a
  /// hidden child item never decides whether the root chat opens or folds.
  static bool _shownInRoot(AgentTranscriptEntry entry) =>
      entry.fields['parentThreadId'] == null ||
      entry.kind == AgentEventKind.child;

  /// The root chat's rows: its shown entries, with the agent's name above
  /// the first agent block after each user message (design D12). A left-out
  /// entry keeps its place as an empty row.
  static List<Object> _withNames(AgentLink link) {
    final rows = <Object>[];
    var named = false;
    for (final entry in link.transcript.entries) {
      if (!_shownInRoot(entry)) {
        rows.add(const SizedBox.shrink());
        continue;
      }
      if (entry.kind == AgentEventKind.user) {
        named = false;
      } else if (!named &&
          entry.permission == null &&
          const {
            AgentEventKind.agentText,
            AgentEventKind.thought,
            AgentEventKind.notice,
            AgentEventKind.tool,
            AgentEventKind.toolUpdate,
            AgentEventKind.plan,
          }.contains(entry.kind)) {
        named = true;
        rows.add(
          AgentNameRow(link.runtimeKind, key: ValueKey(('agent-name', entry))),
        );
      }
      rows.add(entry);
    }
    return rows;
  }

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
    return _readOnlyEntry(theme, entry, link.folds);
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
          if (view.status.isNotEmpty)
            Text(
              _ompChildStatus(view.status),
              key: const Key('agent-child-status'),
            ),
          if (view.availability case final label?)
            Text(label, key: const Key('agent-child-availability')),
          if (hidden != 0)
            Text(
              'Earlier messages hidden ($hidden entries)',
              key: const Key('agent-child-hidden'),
            ),
          const Text('Earlier history', key: Key('agent-child-history')),
          if (view.historyStatus case final label?)
            Text(label, key: const Key('agent-child-history-status')),
        ];
        return AgentFoldShortcut(
          onToggleAll: () => view.folds.toggleAll(view.entries),
          child: AgentTranscriptList(
            key: ObjectKey(view),
            folds: view.folds,
            logicalLines: view.live.logicalLines,
            visible: TickerMode.valuesOf(context).enabled,
            rows: [
              ...headings,
              ...?view.history?.entries,
              const Text('Live activity', key: Key('agent-child-live-heading')),
              ...view.live.entries,
            ],
            literal: (entry) =>
                _readOnlyEntry(theme, entry, view.folds, userLabel: 'Input'),
          ),
        );
      },
    );
  }
}

Widget _readOnlyEntry(
  KumikoTheme theme,
  AgentTranscriptEntry entry,
  AgentFoldState folds, {
  String userLabel = 'You',
}) {
  final fields = entry.fields;
  switch (entry.kind) {
    case AgentEventKind.tool || AgentEventKind.toolUpdate:
      return AgentToolBlock(key: ValueKey(entry), entry: entry, folds: folds);
    case AgentEventKind.thought:
      return AgentThinkingBlock(entry: entry, folds: folds);
    case AgentEventKind.notice when entry.permission == null:
      return AgentNoticeBlock(entry: entry, folds: folds);
    case AgentEventKind.turn:
      return AgentTurnEndLine(stopReason: fields['stopReason'] as String?);
    case AgentEventKind.plan:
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
    default:
  }
  if (entry.kind == AgentEventKind.user) {
    // Right-aligned, at most [LayoutGeometry.agentUserShare] of the column
    // (design D12).
    return LayoutBuilder(
      builder: (context, box) => Align(
        alignment: AlignmentDirectional.centerEnd,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: box.maxWidth * LayoutGeometry.agentUserShare,
          ),
          child: AgentUserMessage(
            entry.plainText,
            label: userLabel,
            truncated: fields['truncated'] == true,
          ),
        ),
      ),
    );
  }
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      AgentPlainText(entry.plainText),
      if (fields['truncated'] == true) const Text('truncated'),
    ],
  );
}

/// The user's message: right-aligned on the selected surface, at most
/// [LayoutGeometry.agentUserShare] of the column (design D12). A [label]
/// names it where it is not the user's own, such as a subagent's input.
class AgentUserMessage extends StatelessWidget {
  const AgentUserMessage(
    this.text, {
    super.key,
    this.label,
    this.truncated = false,
  });

  final String text;
  final String? label;
  final bool truncated;

  @override
  Widget build(BuildContext context) {
    final theme = KumikoTheme.of(context);
    final space = theme.spacing;
    final radius = Radius.circular(theme.radius.large);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.surfaces.selected,
        borderRadius: BorderRadius.only(
          topLeft: radius,
          topRight: radius,
          bottomLeft: radius,
          bottomRight: Radius.circular(theme.radius.small),
        ),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: space.indent,
          vertical: space.sm,
        ),
        child: DefaultTextStyle.merge(
          style: theme.typography.agent.user.copyWith(
            color: theme.text.primary,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (label case final label?)
                Text(
                  label,
                  style: theme.typography.agent.name.copyWith(
                    color: theme.text.secondary,
                  ),
                ),
              AgentPlainText(text),
              if (truncated) const Text('truncated'),
            ],
          ),
        ),
      ),
    );
  }
}

/// The agent's name and mark above its blocks.
class AgentNameRow extends StatelessWidget {
  const AgentNameRow(this.runtimeKind, {super.key});

  final String runtimeKind;

  @override
  Widget build(BuildContext context) {
    final theme = KumikoTheme.of(context);
    return Row(
      children: [
        AgentRuntimeMark(runtimeKind),
        SizedBox(width: theme.spacing.sm),
        Text(
          agentRuntimeName(runtimeKind),
          style: theme.typography.agent.name.copyWith(
            color: theme.text.secondary,
          ),
        ),
      ],
    );
  }
}

/// Ctrl+O (Cmd+O on macOS) anywhere in a chat, its composer included, opens
/// every item of that chat when any is folded and folds every one otherwise.
/// The key is handled here, so the composer gets no text.
class AgentFoldShortcut extends StatelessWidget {
  const AgentFoldShortcut({
    super.key,
    required this.onToggleAll,
    required this.child,
  });

  final VoidCallback onToggleAll;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mac = defaultTargetPlatform == TargetPlatform.macOS;
    return Shortcuts(
      shortcuts: {
        SingleActivator(LogicalKeyboardKey.keyO, control: !mac, meta: mac):
            const _ToggleAllIntent(),
      },
      child: Actions(
        actions: {
          _ToggleAllIntent: CallbackAction<_ToggleAllIntent>(
            onInvoke: (_) {
              onToggleAll();
              return null;
            },
          ),
        },
        child: child,
      ),
    );
  }
}

final class _ToggleAllIntent extends Intent {
  const _ToggleAllIntent();
}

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
