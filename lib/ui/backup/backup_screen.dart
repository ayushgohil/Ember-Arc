import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../l10n/strings.dart';
import '../home/dashboard_preferences.dart';
import '../../data/backup.dart';
import '../../data/csv_import.dart';
import '../../data/providers.dart';
import '../../data/reminder_data.dart';
import '../../notifications/habit_notification_service.dart';
import '../../theme/ember_theme.dart';
import '../common/ember_surface.dart';
import '../../theme/ember_design.dart';
import '../privacy/privacy_screen.dart';

enum BackupFocus { all, exportBackup, restore, exportCsv, importCsv }

class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key, this.focus = BackupFocus.all});
  final BackupFocus focus;

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  bool _busy = false;

  void _say(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _run(Future<void> Function() task) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await task();
    } on BackupException catch (error) {
      _say(error.message);
    } on CsvImportException catch (error) {
      _say(error.message);
    } catch (error) {
      _say(strings.errorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _share(String fileName, String content, String mime) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$fileName');
    await file.writeAsString(content);
    await SharePlus.instance.share(
      ShareParams(files: [XFile(file.path, mimeType: mime)], subject: fileName),
    );
  }

  String get _stamp => DateFormat('yyyy-MM-dd', 'en').format(DateTime.now());

  Future<void> _exportBackup() => _run(() async {
        final json = await exportBackupJson(ref.read(databaseProvider));
        await _share('ember-arc-backup-$_stamp.json', json, 'application/json');
      });

  Future<void> _exportCsv() => _run(() async {
        final csv = await exportHistoryCsv(ref.read(databaseProvider));
        await _share('ember-arc-history-$_stamp.csv', csv, 'text/csv');
      });

  Future<void> _restore() => _run(() async {
        final picked = await FilePicker.pickFiles();
        if (picked.isEmpty) return;
        final bytes = await picked.first.readAsBytes();
        final BackupPreview preview;
        try {
          preview = previewBackupJson(utf8.decode(bytes));
        } on FormatException {
          throw BackupException(strings.invalidBackup);
        }
        if (!mounted) return;
        final ok = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(strings.replaceEverything),
            scrollable: true,
            content: Text(
              strings.restoreWarning(preview.habits, preview.days, preview.notes, preview.challenges, preview.protections),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: Text(strings.cancel)),
              FilledButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: Text(strings.replace)),
            ],
          ),
        );
        if (ok != true || !mounted) return;

        final db = ref.read(databaseProvider);
        final service = HabitNotificationService.instance;
        final refresh = ref.read(reminderRefreshProvider);
        final before = await db.select(db.habits).get();
        final display = ref.read(dashboardPreferencesProvider.notifier);
        final summary = await preview.restore(db);
        await display.clearPins();
        // Reminders and timer notifications belong to the old data.
        for (final habit in before) {
          await service.cancelHabit(habit.id);
          await service.cancelTimer(habit.id);
        }
        await refresh.syncAll(
          await db.select(db.habits).get(), protections: await db.protectionsNow(),
          progress: await ReminderData.load(db, DateTime.now()),
        );
        _say(strings.restored(summary.habits, summary.days));
      });

  Future<void> _importCsv() => _run(() async {
        final picked = await FilePicker.pickFiles();
        if (picked.isEmpty) return;
        final text = utf8.decode(await picked.first.readAsBytes(), allowMalformed: true);
        final result = await importHistoryCsv(ref.read(databaseProvider), text);
        final unknown = result.unknownHabits.isEmpty ? '' : strings.missingHabits(result.unknownHabits.take(3).join(', '));
        _say(strings.imported(result.imported, result.habits, result.skipped, unknown));
      });

  bool _show(BackupFocus focus) => widget.focus == BackupFocus.all || widget.focus == focus;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(strings.backUpRestore)),
      body: ListView(
        padding: EmberSpace.pagePadding,
        children: [
          Text(
            strings.backupInfo,
            style: text.bodyMedium?.copyWith(color: EmberColors.textMuted),
          ),
          const SizedBox(height: 20),
          if (_show(BackupFocus.exportBackup))
            _ActionCard(
              key: const Key('backup-export'),
              icon: Icons.save_alt_rounded,
              title: strings.backUpNow,
              subtitle: strings.backupContents,
              onTap: _busy ? null : _exportBackup,
            ),
          if (_show(BackupFocus.restore))
            _ActionCard(
              key: const Key('backup-restore'),
              icon: Icons.restore_rounded,
              title: strings.restoreFromABackup,
              subtitle: strings.restoreHint,
              onTap: _busy ? null : _restore,
            ),
          if (_show(BackupFocus.exportCsv))
            _ActionCard(
              key: const Key('backup-csv'),
              icon: Icons.table_chart_outlined,
              title: strings.exportHistoryAsCsv,
              subtitle: strings.exportCsvHint,
              onTap: _busy ? null : _exportCsv,
            ),
          if (_show(BackupFocus.importCsv))
            _ActionCard(
              key: const Key('backup-import-csv'),
              icon: Icons.upload_file_outlined,
              title: strings.importHistoryFromCsv,
              subtitle: strings.importCsvHint,
              onTap: _busy ? null : _importCsv,
            ),
          if (_show(BackupFocus.all))
            _ActionCard(
              key: const Key('privacy-open'),
              icon: Icons.lock_outline_rounded,
              title: strings.privacyAutomation,
              subtitle: strings.privacyHint,
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const PrivacyScreen())),
            ),
          const SizedBox(height: 12),
          if (_busy) const LinearProgressIndicator(),
        ],
      ),
    );
  }
}

class _ActionCard extends StatelessWidget {
  const _ActionCard({super.key, required this.icon, required this.title, required this.subtitle, required this.onTap});
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: EmberSpace.md),
      child: EmberSurface(
        padding: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          leading: Icon(icon, color: EmberColors.accentText),
          title: Text(title),
          subtitle: Text(subtitle),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: onTap,
        ),
      ),
    );
  }
}
