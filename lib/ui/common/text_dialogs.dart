import '../../l10n/strings.dart';
import '../../core/journal.dart';
import 'package:material_ui/material_ui.dart';

// Both dialogs own their TextEditingController in their State.
//
// A controller must not be disposed right after `showDialog` returns: the
// future completes when the dialog starts closing, but its TextField stays on
// screen for the closing animation and still uses the controller. Disposing it
// early makes Flutter throw "TextEditingController was used after being
// disposed", which then breaks the widget tree and shows the red error screen.
// A State disposes its controller only once the dialog is really gone.

/// Saves a short note before closing. Returns the saved text, or null if cancelled.
/// A stale or failed write leaves the draft available in the dialog.
Future<String?> showNoteDialog(
  BuildContext context, {
  required String title,
  required Future<bool> Function(String) onSave,
  String initialText = '',
  String hintText = '',
  int maxLength = journalDefaultNoteLimit,
}) {
  return showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _NoteDialog(
      onSave: onSave,
      title: title,
      initialText: initialText,
      hintText: hintText,
      maxLength: journalNoteLimit(initialText, minimum: maxLength),
    ),
  );
}

class _NoteDialog extends StatefulWidget {
  const _NoteDialog({
    required this.title,
    required this.onSave,
    required this.initialText,
    required this.hintText,
    required this.maxLength,
  });

  final String title;
  final Future<bool> Function(String) onSave;
  final String initialText;
  final String hintText;
  final int maxLength;

  @override
  State<_NoteDialog> createState() => _NoteDialogState();
}

class _NoteDialogState extends State<_NoteDialog> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initialText);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool _saving = false;
  String? _error;

  Future<void> _save() async {
    if (_saving) return;
    final draft = _controller.text;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final saved = await widget.onSave(draft);
      if (!mounted) return;
      if (saved) {
        Navigator.of(context).pop(draft);
        return;
      }
      setState(() => _error = strings.quickNoteConflict);
    } catch (_) {
      if (mounted) setState(() => _error = strings.saveFailed);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        scrollable: true,
        title: Text(widget.title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _controller,
              autofocus: true,
              readOnly: _saving,
              minLines: 3,
              maxLines: 6,
              maxLength: widget.maxLength,
              decoration: InputDecoration(hintText: widget.hintText),
            ),
            if (_error != null)
              Semantics(
                liveRegion: true,
                child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.of(context).pop(),
            child: Text(strings.cancel),
          ),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(strings.save),
          ),
        ],
      ),
    );
  }
}

/// What [showLogTimeDialog] returns when the person clears the logged time.
const clearLoggedTime = -1;

/// Asks how many minutes to add to a timed habit.
///
/// Returns the minutes (always more than zero), [clearLoggedTime] if the
/// person chose to clear what was logged, or null if cancelled.
Future<int?> showLogTimeDialog(
  BuildContext context, {
  required String habitName,
  required bool canClear,
}) {
  return showDialog<int>(
    context: context,
    builder: (_) => _LogTimeDialog(habitName: habitName, canClear: canClear),
  );
}

class _LogTimeDialog extends StatefulWidget {
  const _LogTimeDialog({required this.habitName, required this.canClear});

  final String habitName;
  final bool canClear;

  @override
  State<_LogTimeDialog> createState() => _LogTimeDialogState();
}

class _LogTimeDialogState extends State<_LogTimeDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(strings.logTimeFor(widget.habitName)),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(
          labelText: strings.minutesCompleted,
          suffixText: strings.min,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(strings.cancel),
        ),
        if (widget.canClear)
          TextButton(
            onPressed: () => Navigator.of(context).pop(clearLoggedTime),
            child: Text(strings.clearLoggedTime),
          ),
        FilledButton(
          onPressed: () {
            // Only positive input is accepted, so typing a negative number
            // can never be mistaken for the clear value.
            final typed = int.tryParse(_controller.text);
            Navigator.of(context).pop(typed != null && typed > 0 ? typed : null);
          },
          child: Text(strings.save),
        ),
      ],
    );
  }
}


/// Asks for a whole number to add to a counted habit (for example ml of
/// water). Returns it, or null if cancelled or not a positive number.
Future<int?> showAmountDialog(
  BuildContext context, {
  required String habitName,
  required String unit,
}) {
  return showDialog<int>(
    context: context,
    builder: (_) => _AmountDialog(habitName: habitName, unit: unit),
  );
}

class _AmountDialog extends StatefulWidget {
  const _AmountDialog({required this.habitName, required this.unit});
  final String habitName;
  final String unit;

  @override
  State<_AmountDialog> createState() => _AmountDialogState();
}

class _AmountDialogState extends State<_AmountDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.habitName),
      content: TextField(
        key: const Key('amount-field'),
        controller: _controller,
        autofocus: true,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(
          labelText: strings.amountToAdd,
          suffixText: widget.unit.isEmpty ? null : widget.unit,
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(strings.cancel)),
        FilledButton(
          onPressed: () {
            final typed = int.tryParse(_controller.text.trim());
            Navigator.of(context).pop(typed != null && typed > 0 ? typed : null);
          },
          child: Text(strings.add),
        ),
      ],
    );
  }
}
