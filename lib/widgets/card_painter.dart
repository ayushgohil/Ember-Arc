/// Renders the card-style launcher widgets. Keep the 400px logical canvas
/// and stable PNG file names so existing widget installations still work.
library;

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show Icons;

import '../core/habit_icons.dart';
import '../l10n/strings.dart';
import '../theme/ember_design.dart';
import 'card_data.dart';

const cardSize = 400.0;
const widgetDarkSurface = Color(0xFF201A18);
const widgetLightSurface = Color(0xFFFFF7F0);

/// These accents are adapted for the actual widget surface, not the currently
/// selected in-app palette. The saved habit colour never changes.
Color widgetAccent(int colorValue, {required bool lightBackground}) =>
    emberReadableForeground(
      Color(colorValue),
      [lightBackground ? widgetLightSurface : widgetDarkSurface],
    );

Future<Uint8List> renderCardPng(CardKind kind, List<CardHabit> habits,
    {required bool whiteInk, bool lightBackground = false}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder, const Rect.fromLTWH(0, 0, cardSize, cardSize));
  paintCard(canvas, kind, habits, whiteInk: whiteInk, lightBackground: lightBackground);
  final picture = recorder.endRecording();
  try {
    final image = await picture.toImage(cardSize.toInt(), cardSize.toInt());
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  } finally {
    picture.dispose();
  }
}

class _Ink {
  _Ink(CardHabit habit, bool white, bool light)
      : accent = white ? const Color(0xFFFFFFFF) : widgetAccent(habit.colorValue, lightBackground: light),
        text = white ? const Color(0xFFFFFFFF) : light ? const Color(0xFF30231E) : const Color(0xFFFFF2E8),
        muted = white ? const Color(0xFFF4EEE9) : light ? const Color(0xFF67544B) : const Color(0xFFCCBDB3);

  final Color accent;
  final Color text;
  final Color muted;
  Color get track => accent.withValues(alpha: .22);
  Color get onAccent => emberReadableForeground(const Color(0xFF201A18), [accent]);
}

void paintCard(Canvas canvas, CardKind kind, List<CardHabit> habits,
    {required bool whiteInk, bool lightBackground = false}) {
  if (habits.isEmpty) return;
  _Ink inkOf(CardHabit h) => _Ink(h, whiteInk, lightBackground);
  final habit = habits.first;
  final ink = inkOf(habit);
  if (kind == CardKind.grid) {
    _grid(canvas, habits, inkOf);
    return;
  }
  _header(canvas, habit, ink);
  switch (kind) {
    case CardKind.streak:
      _streak(canvas, habit, ink);
    case CardKind.ring:
      _ring(canvas, habit, ink);
    case CardKind.week:
      _week(canvas, habit, ink);
    case CardKind.trend:
      _trend(canvas, habit, ink);
    case CardKind.month:
      _month(canvas, habit, ink);
    case CardKind.grid:
      break;
  }
}

void _text(Canvas canvas, String text, Offset anchor, double size, Color color,
    {FontWeight weight = FontWeight.w600, double maxWidth = cardSize - 48,
    TextAlign align = TextAlign.center}) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: TextStyle(fontSize: size, color: color, fontWeight: weight, height: 1.0)),
    textDirection: TextDirection.ltr,
    maxLines: 1,
    ellipsis: '…',
  )..layout(maxWidth: maxWidth);
  final x = switch (align) {
    TextAlign.left => 0.0,
    TextAlign.right => painter.width,
    _ => painter.width / 2,
  };
  painter.paint(canvas, anchor - Offset(x, painter.height / 2));
  painter.dispose();
}

void _icon(Canvas canvas, IconData icon, Offset center, double size, Color color) {
  final painter = TextPainter(
    text: TextSpan(text: String.fromCharCode(icon.codePoint), style: TextStyle(
      fontSize: size, color: color, fontFamily: icon.fontFamily, package: icon.fontPackage, height: 1.0,
    )),
    textDirection: TextDirection.ltr,
  )..layout();
  painter.paint(canvas, center - Offset(painter.width / 2, painter.height / 2));
  painter.dispose();
}

void _header(Canvas canvas, CardHabit h, _Ink ink) {
  canvas.drawRRect(
    RRect.fromRectAndRadius(const Rect.fromLTWH(24, 20, 42, 42), const Radius.circular(13)),
    Paint()..color = ink.track,
  );
  _icon(canvas, habitIconFor(h.iconKey), const Offset(45, 41), 27, ink.accent);
  _text(canvas, h.name, const Offset(77, 41), 30, ink.text,
      maxWidth: 299, align: TextAlign.left, weight: FontWeight.w700);
}

void _subtitle(Canvas canvas, String title, _Ink ink) =>
    _text(canvas, title, const Offset(24, 80), 25, ink.muted, align: TextAlign.left);

void _progressRing(Canvas canvas, Offset center, double radius, double width,
    double fraction, _Ink ink) {
  canvas.drawCircle(center, radius, Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..color = ink.track);
  final progress = fraction.clamp(0.0, 1.0);
  final paint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..color = ink.accent;
  if (progress >= 1) {
    canvas.drawCircle(center, radius, paint);
  } else if (progress > 0) {
    canvas.drawArc(Rect.fromCircle(center: center, radius: radius), -math.pi / 2,
        2 * math.pi * progress, false, paint);
  }
}

void _streak(Canvas canvas, CardHabit h, _Ink ink) {
  _subtitle(canvas, strings.currentStreak, ink);
  _icon(canvas, Icons.local_fire_department_rounded, const Offset(200, 132), 41, ink.accent);
  final digits = '${h.streakLength}';
  final size = math.max(65.0, 132.0 - (digits.length - 2).clamp(0, 10) * 17);
  _text(canvas, digits, const Offset(200, 214), size, ink.accent, weight: FontWeight.w800);
  _text(canvas, h.streakLabel, const Offset(200, 297), 29, ink.text, weight: FontWeight.w700);
  _text(canvas, h.status, const Offset(200, 349), 25, ink.muted);
}

void _ring(Canvas canvas, CardHabit h, _Ink ink) {
  _subtitle(canvas, strings.today, ink);
  const center = Offset(200, 205);
  _progressRing(canvas, center, 88, 21, h.progress, ink);
  if (h.done || h.limit) {
    _icon(canvas, h.done ? Icons.check_rounded : Icons.close_rounded, center, 87, ink.accent);
  } else {
    _text(canvas, '${(h.progress * 100).round()}%', center, 51, ink.text, weight: FontWeight.w800, maxWidth: 142);
  }
  _text(canvas, h.countText.isEmpty ? h.status : h.countText,
      const Offset(200, 324), 29, ink.text, weight: FontWeight.w700);
  _text(canvas, h.countText.isEmpty
      ? h.tappable ? strings.widgetTapToLog : strings.widgetOpenHabit
      : h.status, const Offset(200, 361), 23, ink.muted);
}

void _week(Canvas canvas, CardHabit h, _Ink ink) {
  _subtitle(canvas, '${strings.weekLabel} · ${strings.doneCount(h.weekDone)}', ink);
  const left = 24.0;
  const pitch = 352 / 7;
  const base = 310.0;
  const height = 192.0;
  final letters = strings.dayInitials;
  for (var i = 0; i < 7; i++) {
    final share = h.week[i];
    final x = left + pitch * (i + .5);
    if (share != null) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x - 13, base - height, 26, height), const Radius.circular(13)),
        Paint()..color = ink.track,
      );
      if (share > 0) {
        final filled = math.max(12.0, height * share);
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(x - 13, base - filled, 26, filled), const Radius.circular(13)),
          Paint()..color = ink.accent,
        );
      } else {
        canvas.drawCircle(Offset(x, base - 8), 5, Paint()..color = ink.muted);
      }
    } else {
      canvas.drawLine(Offset(x - 7, base - 5), Offset(x + 7, base - 5),
          Paint()..color = ink.muted.withValues(alpha: .45)..strokeWidth = 3..strokeCap = StrokeCap.round);
    }
    _text(canvas, letters[i], Offset(x, 340), 25, i == h.weekdayIndex ? ink.accent : ink.muted,
        weight: i == h.weekdayIndex ? FontWeight.w800 : FontWeight.w600, maxWidth: pitch - 3);
    if (i == h.weekdayIndex) canvas.drawCircle(Offset(x, 365), 4, Paint()..color = ink.accent);
  }
}

void _trend(Canvas canvas, CardHabit h, _Ink ink) {
  _subtitle(canvas, '${strings.widgetLast30Days} · ${strings.doneCount(h.trendDone)}', ink);
  const left = 28.0;
  const right = 372.0;
  const top = 125.0;
  const bottom = 305.0;
  for (final y in [top, (top + bottom) / 2, bottom]) {
    canvas.drawLine(Offset(left, y), Offset(right, y), Paint()..color = ink.track..strokeWidth = 2);
  }
  // Don't invent a connecting line through days before the habit or off days.
  Offset? last;
  final line = Paint()
    ..strokeWidth = 7
    ..strokeCap = StrokeCap.round
    ..color = ink.accent;
  for (var i = 0; i < h.trend.length; i++) {
    final share = h.trend[i];
    if (share == null) {
      last = null;
      continue;
    }
    final p = Offset(left + (right - left) * i / math.max(1, h.trend.length - 1),
        bottom - (bottom - top) * share);
    if (last != null) canvas.drawLine(last, p, line);
    canvas.drawCircle(p, i == h.trend.length - 1 ? 9 : 3.5, Paint()..color = ink.accent);
    last = p;
  }
  _text(canvas, h.trendFrom, const Offset(left, 347), 23, ink.muted,
      maxWidth: 185, align: TextAlign.left);
  _text(canvas, strings.today, const Offset(right, 347), 23, ink.text,
      maxWidth: 145, align: TextAlign.right);
}

void _month(Canvas canvas, CardHabit h, _Ink ink) {
  _subtitle(canvas, '${h.monthLabel} · ${strings.doneCount(h.monthDone)}', ink);
  const left = 24.0;
  const pitch = 352 / 7;
  const rowPitch = 42.0;
  final first = h.month.indexWhere((state) => state != null);
  for (var i = 0; i < 7; i++) {
    _text(canvas, strings.dayInitials[i], Offset(left + pitch * (i + .5), 113), 22, ink.muted, maxWidth: pitch - 4);
  }
  for (var i = 0; i < h.month.length; i++) {
    final state = h.month[i];
    if (state == null) continue;
    final center = Offset(left + pitch * ((i % 7) + .5), 148 + rowPitch * (i ~/ 7));
    final box = RRect.fromRectAndRadius(Rect.fromCenter(center: center, width: 42, height: 37), const Radius.circular(11));
    final fill = switch (state) {
      DotState.done => ink.accent,
      DotState.partial => ink.track,
      DotState.missed => ink.muted.withValues(alpha: .13),
      _ => const Color(0x00000000),
    };
    canvas.drawRRect(box, Paint()..color = fill);
    if (state == DotState.partial || i == h.monthTodayIndex) {
      canvas.drawRRect(box, Paint()..style = PaintingStyle.stroke..strokeWidth = 2.5..color = ink.accent);
    }
    final foreground = state == DotState.done ? ink.onAccent
        : state == DotState.upcoming || state == DotState.unavailable ? ink.muted.withValues(alpha: .45)
        : ink.text;
    _text(canvas, '${i - first + 1}', center - const Offset(0, 3), 22, foreground, maxWidth: 38);
    final marker = switch (state) {
      DotState.protected => Icons.ac_unit_rounded,
      DotState.missed => Icons.close_rounded,
      DotState.off => Icons.remove_rounded,
      DotState.partial => Icons.timelapse_rounded,
      _ => null,
    };
    if (marker != null) _icon(canvas, marker, center + const Offset(0, 12), 11, ink.muted);
  }
}

void _grid(Canvas canvas, List<CardHabit> habits, _Ink Function(CardHabit) inkOf) {
  final ink = inkOf(habits.first);
  final done = habits.where((h) => h.done).length;
  _text(canvas, strings.widgetHabitGrid, const Offset(24, 33), 29, ink.text,
      align: TextAlign.left, maxWidth: 180, weight: FontWeight.w700);
  _text(canvas, strings.widgetSummary(done, habits.length), const Offset(376, 33),
      23, ink.muted, align: TextAlign.right, maxWidth: 172);
  for (var i = 0; i < math.min(habits.length, 6); i++) {
    final h = habits[i];
    final itemInk = inkOf(h);
    final center = Offset(i.isEven ? 110.0 : 290.0, 96.0 + (i ~/ 2) * 106.0);
    _progressRing(canvas, center, 29, 8, h.progress, itemInk);
    _icon(canvas, h.done ? Icons.check_rounded : habitIconFor(h.iconKey), center, 33, itemInk.accent);
    _text(canvas, h.name, center + const Offset(0, 48), 24, itemInk.text, maxWidth: 166);
  }
  if (habits.length > 6) {
    _text(canvas, strings.moreHabits(habits.length - 6), const Offset(200, 380), 20, ink.muted);
  }
}
