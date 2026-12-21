/// Shared note limits and writing helpers for the journal and quick editor.
/// Historical imports may be longer than the normal editing limit: never
/// truncate them on opening an editor or force the user to shorten them.
const journalDefaultNoteLimit = 10000;

int journalNoteLimit(String original, {int minimum = journalDefaultNoteLimit}) =>
    original.length > minimum ? original.length : minimum;

int journalWordCount(String text) =>
    text.split(RegExp(r'\s+')).where((part) => part.isNotEmpty).length;

/// Prompts are opt-in plain text, not stored metadata. Keep an existing draft
/// intact, avoid duplicating an inserted prompt, and refuse to cut text.
String? appendJournalPrompt(String current, String prompt, int limit) {
  if (current.split('\n').any((line) => line.trim() == prompt)) return current;
  final separator = current.isEmpty || current.endsWith('\n\n') ? ''
      : current.endsWith('\n') ? '\n' : '\n\n';
  final next = '$current$separator$prompt\n';
  return next.length <= limit ? next : null;
}
