import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';
import 'package:path_provider/path_provider.dart';

import '../data/database.dart';
import '../l10n/strings.dart';
import '../data/providers.dart';
import 'card_data.dart';
import 'card_painter.dart';

/// Keeps the images behind Ember's card widgets up to date.
///
/// The home screen can only show a picture, so every habit's streak, ring,
/// week, trend and month cards are drawn here as PNGs (one set in the habit's
/// colour for the dark and light styles, one in white for colour and glass).
/// The Android widgets pick the one they were set up with.
class WidgetCards {
  WidgetCards._();
  static final instance = WidgetCards._();

  static const _qualifiedPrefix = 'com.nextlyr.ember.';

  /// Android widget classes, one per card kind.
  static const providers = {
    CardKind.streak: 'EmberStreakWidget',
    CardKind.ring: 'EmberRingWidget',
    CardKind.week: 'EmberWeekWidget',
    CardKind.trend: 'EmberTrendWidget',
    CardKind.month: 'EmberMonthWidget',
    CardKind.grid: 'EmberGridWidget',
  };

  String? _last;
  final _rendered = <String, String>{};
  bool _running = false;
  Future<void> Function()? _pending;

  /// Redraws the cards for [day] if anything changed since the last time.
  /// Overlapping calls are folded into one more pass.
  Future<void> sync(
    AppDatabase db,
    DateTime day, {
    List<HabitView>? views,
    Directory? folder,
    bool notifyWidgets = true,
  }) async {
    _pending = () async => _pass(views ?? await loadViewsOn(db, day), day, folder, notifyWidgets);
    if (_running) return;
    _running = true;
    try {
      while (_pending != null) {
        final pass = _pending!;
        _pending = null;
        try {
          await pass();
        } catch (error) {
          debugPrint('Ember widget cards: $error');
        }
      }
    } finally {
      _running = false;
    }
  }

  Future<void> _pass(List<HabitView> views, DateTime day, Directory? folder, bool notifyWidgets) async {
    final cards = [for (final view in views) buildCardHabit(view, view.history, day)];
    final fingerprint = [strings.name, folder?.path ?? '', notifyWidgets, ...cards.map((c) => c.fingerprint)].join('\n');
    if (fingerprint == _last && _rendered.keys.every((path) => File(path).existsSync())) return;

    final dir = folder ?? await getApplicationSupportDirectory();
    if (!dir.existsSync()) dir.createSync(recursive: true);
    final wanted = <String>{};
    final wantedPaths = <String>{};
    Future<void> write(String name, CardKind kind, List<CardHabit> habits, String ink) async {
      final path = '${dir.path}${Platform.pathSeparator}$name';
      final file = File(path);
      final key = [strings.name, ...habits.map((c) => c.fingerprint)].join('\n');
      wanted.add(name);
      wantedPaths.add(path);
      if (_rendered[path] == key && file.existsSync()) return;
      // The launcher can read while Flutter is refreshing. Replace the file
      // atomically instead of exposing a half-written PNG.
      final temporary = File('$path.${DateTime.now().microsecondsSinceEpoch}.${identityHashCode(file)}.tmp');
      try {
        await temporary.writeAsBytes(await renderCardPng(
          kind, habits, whiteInk: ink == 'w', lightBackground: ink == 'l',
        ), flush: true);
        await temporary.rename(path);
        _rendered[path] = key;
      } finally {
        if (temporary.existsSync()) temporary.deleteSync();
      }
    }

    final grid = [...cards.where((c) => !c.done), ...cards.where((c) => c.done)];
    for (final ink in ['c', 'w', 'l']) {
      for (final card in cards) {
        for (final kind in [CardKind.streak, CardKind.ring, CardKind.week, CardKind.trend, CardKind.month]) {
          await write('ember_${kind.name}_${card.id}_$ink.png', kind, [card], ink);
        }
      }
      if (grid.isNotEmpty) await write('ember_grid_$ink.png', CardKind.grid, grid, ink);
    }
    // Drop pictures of habits that no longer exist.
    final generated = RegExp(r'^ember_(?:(?:streak|ring|week|trend|month)_\d+|grid)_[cwl]\.png$');
    for (final entity in dir.listSync()) {
      final name = entity.uri.pathSegments.last;
      if (entity is File && generated.hasMatch(name) && !wanted.contains(name)) {
        entity.deleteSync();
      }
    }
    _rendered.removeWhere((path, _) => !wantedPaths.contains(path));
    if (!notifyWidgets) {
      _last = fingerprint;
      return;
    }

    try {
      await HomeWidget.saveWidgetData<String>('ember_img_dir', dir.path);
      await HomeWidget.saveWidgetData<String>('ember_language', strings.name);
      // Keep the first five columns unchanged for existing installed widgets.
      String field(String value) => value.replaceAll(RegExp(r'[\t\r\n]'), ' ');
      await HomeWidget.saveWidgetData<String>(
        'ember_habits',
        [for (final c in cards)
          [c.id, field(c.name), c.colorValue, c.tappable ? 1 : 0, c.done ? 1 : 0,
            for (final kind in CardKind.values.where((k) => k != CardKind.grid)) field(c.description(kind)),
          ].join('\t'),
        ].join('\n'),
      );
      await HomeWidget.saveWidgetData<String>(
        'ember_grid_desc',
        [strings.widgetSummary(grid.where((c) => c.done).length, grid.length),
          for (final card in grid.take(6)) '${field(card.name)}: ${field(card.everydaySummary)}',
          if (grid.length > 6) strings.moreHabits(grid.length - 6),
        ].join(' · '),
      );
      for (final name in providers.values) {
        await HomeWidget.updateWidget(androidName: name, qualifiedAndroidName: '$_qualifiedPrefix$name');
      }
      _last = fingerprint;
    } catch (error) {
      // No widget plugin (tests) or no widget placed: never a reason to fail.
      debugPrint('Ember widget cards: $error');
    }
  }
}
