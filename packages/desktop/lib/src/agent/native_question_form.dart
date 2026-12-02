import 'package:material_ui/material_ui.dart';
import 'package:host_protocol/host_protocol.dart';

import '../theme/focus_outline.dart';
import '../theme/interaction_card.dart';
import '../theme/kumiko_theme.dart';
import 'agent_controller.dart';

class NativeQuestionForm extends StatefulWidget {
  const NativeQuestionForm({
    super.key,
    required this.question,
    required this.submit,
  });
  final NativeQuestion question;
  final void Function(List<AgentQuestionAnswer>) submit;
  @override
  State<NativeQuestionForm> createState() => _NativeQuestionFormState();
}

class _NativeQuestionFormState extends State<NativeQuestionForm> {
  final _selected = <String, String>{};
  final _text = <String, TextEditingController>{};
  @override
  void initState() {
    super.initState();
    for (final q in widget.question.request.questions) {
      if (q.allowOther) _text[q.id] = TextEditingController();
    }
  }

  @override
  void dispose() {
    for (final field in _text.values) {
      field.clear();
      field.dispose();
    }
    _text.clear();
    _selected.clear();
    super.dispose();
  }

  bool get _complete => widget.question.request.questions.every(
    (q) =>
        _selected.containsKey(q.id) || (_text[q.id]?.text.isNotEmpty ?? false),
  );
  @override
  Widget build(BuildContext context) {
    final request = widget.question.request;
    final theme = KumikoTheme.of(context);
    final enabled =
        !widget.question.replying && widget.question.unavailable == null;
    return InteractionCard(
      attention: widget.question.unavailable == null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (request.parentThreadId != null) Text('Child ${request.threadId}'),
          for (final q in request.questions) ...[
            Text(q.header, style: theme.typography.strong),
            Text(q.text),
            for (final option in q.options)
              FocusOutline(
                key: ValueKey((q.id, option.id)),
                builder: (node) => ListTile(
                  focusNode: node,
                  key: Key(
                    'question-choice-${request.requestId}-${q.id}-${option.id}',
                  ),
                  title: Text(option.label),
                  subtitle: option.description == null
                      ? null
                      : Text(option.description!),
                  selected: _selected[q.id] == option.id,
                  onTap: enabled
                      ? () => setState(() {
                          _selected[q.id] = option.id;
                          _text[q.id]?.clear();
                        })
                      : null,
                ),
              ),
            if (q.allowOther)
              TextField(
                key: Key('question-text-${request.requestId}-${q.id}'),
                controller: _text[q.id],
                obscureText: q.secret,
                enableSuggestions: !q.secret,
                autocorrect: !q.secret,
                enabled: enabled,
                decoration: InputDecoration(
                  labelText: q.options.isEmpty ? 'Answer' : 'Other answer',
                ),
                onChanged: (_) => setState(() => _selected.remove(q.id)),
              ),
          ],
          if (widget.question.unavailable != null)
            Text(
              widget.question.unavailable!,
              style: TextStyle(color: theme.status.error.foreground),
            ),
          FilledButton(
            key: Key('question-submit-${request.requestId}'),
            onPressed: enabled && _complete
                ? () => widget.submit([
                    for (final q in request.questions)
                      if (_selected[q.id] case final String option)
                        AgentQuestionAnswer(questionId: q.id, values: [option])
                      else
                        AgentQuestionAnswer(
                          questionId: q.id,
                          other: _text[q.id]!.text,
                        ),
                  ])
                : null,
            child: Text(
              widget.question.unavailable != null
                  ? 'Answer unavailable'
                  : widget.question.replying
                  ? 'Waiting for answer outcome'
                  : 'Submit answer',
            ),
          ),
        ],
      ),
    );
  }
}
