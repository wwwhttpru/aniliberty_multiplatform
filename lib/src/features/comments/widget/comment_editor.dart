import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// The draft stays mounted on failed writes, including server throttling.
class CommentEditor extends StatefulWidget {
  final String title;
  final String initialText;
  final bool spoiler;
  final bool editing;
  final bool sending;
  final int cooldown;
  final String? error;
  final VoidCallback onCancel;
  final Future<void> Function(String text, {required bool spoiler}) onSubmit;

  const CommentEditor({
    required this.title,
    required this.initialText,
    required this.spoiler,
    required this.editing,
    required this.sending,
    required this.cooldown,
    required this.error,
    required this.onCancel,
    required this.onSubmit,
    super.key,
  });

  @override
  State<CommentEditor> createState() => _CommentEditorState();
}

class _CommentEditorState extends State<CommentEditor> {
  late final TextEditingController _message;
  late bool _spoiler;

  @override
  void initState() {
    super.initState();
    _spoiler = widget.spoiler;
    _message = TextEditingController(text: widget.initialText)
      ..selection = TextSelection.collapsed(offset: widget.initialText.length);
  }

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  bool _canSubmit(String text) {
    if (widget.sending || widget.cooldown > 0 || text.trim().isEmpty) {
      return false;
    }
    if (widget.editing) {
      return text.trim() != widget.initialText.trim() ||
          _spoiler != widget.spoiler;
    }
    return widget.initialText.isEmpty ||
        text.trim() != widget.initialText.trim();
  }

  void _send() {
    if (!_canSubmit(_message.text)) return;
    unawaited(widget.onSubmit(_message.text.trim(), spoiler: _spoiler));
  }

  void _toggleSpoiler(bool value) => setState(() => _spoiler = value);

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                widget.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            IconButton(
              tooltip: 'Отменить',
              onPressed: widget.sending ? null : widget.onCancel,
              icon: const Icon(Icons.close),
            ),
          ],
        ),
        TextField(
          controller: _message,
          autofocus: true,
          readOnly: widget.sending,
          minLines: 1,
          maxLines: 4,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            hintText: 'Текст комментария',
            border: OutlineInputBorder(),
          ),
        ),
        if (widget.error case final error?)
          Text(
            error,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [
            FilterChip(
              label: const Text('Спойлер'),
              selected: _spoiler,
              onSelected: widget.sending ? null : _toggleSpoiler,
            ),
            ValueListenableBuilder(
              valueListenable: _message,
              builder: (context, value, _) => FilledButton(
                onPressed: _canSubmit(value.text) ? _send : null,
                child: widget.sending
                    ? const SizedBox.square(
                        dimension: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(
                        widget.cooldown > 0
                            ? 'Через ${widget.cooldown} с'
                            : widget.editing
                            ? 'Сохранить'
                            : 'Отправить',
                      ),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}
