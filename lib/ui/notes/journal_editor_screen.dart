import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/day.dart';
import '../../core/journal.dart';
import '../../data/providers.dart';
import '../../l10n/strings.dart';
import '../../theme/ember_design.dart';
import '../common/ember_empty_state.dart';
import '../common/ember_motion.dart';
import '../common/ember_surface.dart';

/// One distraction-free editor for one existing calendar-date note. Writing
/// prompts are plain text; the only persisted value is the user's note.
class JournalEditorScreen extends ConsumerStatefulWidget {
  const JournalEditorScreen({super.key, required this.day});
  final DateTime day;

  @override
  ConsumerState<JournalEditorScreen> createState() => _JournalEditorScreenState();
}

class _JournalEditorScreenState extends ConsumerState<JournalEditorScreen> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  String _original = '';
  bool _loading = true;
  bool _loadFailed = false;
  bool _saving = false;
  bool _confirming = false;

  bool get _dirty => _controller.text.trim() != _original.trim();
  bool get _hasEntry => _original.isNotEmpty;
  int get _limit => journalNoteLimit(_original);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadFailed = false;
    });
    try {
      final text = await ref.read(habitActionsProvider).loadNote(widget.day) ?? '';
      if (!mounted) return;
      _controller.text = text;
      setState(() {
        _original = text;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadFailed = true;
      });
    }
  }

  Future<bool> _confirm(String title, String message, String positive, String negative) async {
    if (_confirming || !mounted) return false;
    _confirming = true;
    FocusScope.of(context).unfocus();
    try {
      return await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          scrollable: true,
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialog, false), child: Text(negative)),
            FilledButton(onPressed: () => Navigator.pop(dialog, true), child: Text(positive)),
          ],
        ),
      ) == true;
    } finally {
      _confirming = false;
    }
  }

  Future<void> _leave() async {
    if (_saving || _confirming || !_dirty) return;
    final discard = await _confirm(strings.journalUnsaved, strings.journalUnsavedHint,
        strings.discard, strings.journalKeepWriting);
    if (discard && mounted) Navigator.of(context).pop();
  }

  void _message(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _save({bool remove = false}) async {
    if (_saving || _confirming || _loading || _loadFailed) return;
    final value = remove ? '' : _controller.text.trim();
    if (value.isEmpty && _hasEntry) {
      final confirmed = await _confirm(strings.journalDelete, strings.journalDeleteHint,
          strings.delete, strings.cancel);
      if (!confirmed || !mounted) return;
    } else if (!_dirty) {
      return;
    }
    setState(() => _saving = true);
    try {
      final actions = ref.read(habitActionsProvider);
      // A previously saved future-dated note can still be edited, but a
      // clock/day-start change must not create a brand-new future entry.
      if (!_hasEntry && startOfDay(widget.day).isAfter(currentDay())) {
        _message(strings.calendarFuture);
        return;
      }
      // An atomic compare-and-write prevents a quick note or restored backup
      // from being overwritten after the writer opened the editor.
      final saved = await actions.saveNoteIfUnchanged(widget.day, _original, value);
      if (!mounted) return;
      if (!saved) {
        final reload = await _confirm(strings.journalChanged, strings.journalChangedHint,
            strings.journalReload, strings.journalKeepWriting);
        if (reload && mounted) {
          final fresh = await actions.loadNote(widget.day) ?? '';
          if (!mounted) return;
          _controller.text = fresh;
          setState(() => _original = fresh);
        }
        return;
      }
      EmberHaptics.selection(context);
      Navigator.of(context).pop();
    } catch (_) {
      if (mounted) _message(strings.saveFailed);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _prompt(String prompt) {
    final next = appendJournalPrompt(_controller.text, prompt, _limit);
    if (next == null) {
      _message(strings.journalLimitReached);
      return;
    }
    _controller.value = TextEditingValue(text: next, selection: TextSelection.collapsed(offset: next.length));
    setState(() {});
    _focus.requestFocus();
    EmberHaptics.selection(context);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return PopScope(
      canPop: !_dirty && !_saving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(strings.journalEntryTitle),
          actions: [
            TextButton(
              key: const Key('journal-save'),
              onPressed: !_loading && !_loadFailed && !_saving && _dirty ? () => _save() : null,
              child: Text(strings.save),
            ),
          ],
        ),
        body: SafeArea(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _loadFailed
                  ? Center(child: Padding(
                      padding: EmberSpace.pagePadding,
                      child: EmberEmptyState(
                        icon: Icons.error_outline_rounded,
                        title: strings.journalLoadFailed,
                        error: true,
                        action: FilledButton(onPressed: _load, child: Text(strings.tryAgain)),
                      ),
                    ))
                  : Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 620),
                        child: ListView(
                          key: const Key('journal-editor-scroll'),
                          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                          padding: EmberSpace.pagePadding,
                          children: [
                            Text(MaterialLocalizations.of(context).formatFullDate(widget.day),
                                style: theme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
                            const SizedBox(height: EmberSpace.sm),
                            Text(strings.journalWords(journalWordCount(_controller.text)),
                                key: const Key('journal-word-count'), style: theme.labelMedium),
                            const SizedBox(height: EmberSpace.md),
                            EmberSurface(
                              padding: const EdgeInsets.all(EmberSpace.sm),
                              child: TextField(
                                key: const Key('journal-writing'),
                                controller: _controller,
                                focusNode: _focus,
                                readOnly: _saving,
                                onChanged: (_) => setState(() {}),
                                keyboardType: TextInputType.multiline,
                                textCapitalization: TextCapitalization.sentences,
                                minLines: 10,
                                maxLines: null,
                                maxLength: _limit,
                                style: theme.bodyLarge?.copyWith(height: 1.55),
                                decoration: InputDecoration(
                                  hintText: strings.journalWriteHint,
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  contentPadding: const EdgeInsets.all(EmberSpace.md),
                                ),
                              ),
                            ),
                            const SizedBox(height: EmberSpace.md),
                            EmberSurface(
                              padding: EdgeInsets.zero,
                              child: ExpansionTile(
                                key: const Key('journal-prompts'),
                                initiallyExpanded: !_hasEntry,
                                title: Text(strings.journalPrompts),
                                childrenPadding: const EdgeInsets.fromLTRB(EmberSpace.md, 0, EmberSpace.md, EmberSpace.md),
                                children: [
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: Wrap(
                                      spacing: EmberSpace.sm,
                                      runSpacing: EmberSpace.xs,
                                      children: [
                                        for (final (id, label) in [
                                          ('win', strings.journalPromptWin),
                                          ('gratitude', strings.journalPromptGratitude),
                                          ('learn', strings.journalPromptLearn),
                                          ('tomorrow', strings.journalPromptTomorrow),
                                        ])
                                          ActionChip(
                                            key: Key('journal-prompt-$id'),
                                            label: Text(label),
                                            onPressed: _saving ? null : () => _prompt(label),
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (_hasEntry) ...[
                              const SizedBox(height: EmberSpace.md),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: TextButton.icon(
                                  key: const Key('journal-delete'),
                                  onPressed: _saving ? null : () => _save(remove: true),
                                  icon: const Icon(Icons.delete_outline_rounded),
                                  label: Text(strings.delete),
                                  style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
        ),
      ),
    );
  }
}
