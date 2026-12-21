import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

import '../../theme/ember_design.dart';
import '../../theme/ember_theme.dart';
import '../common/ember_motion.dart';

/// Animated chart geometry, with exact values kept in the selection panel and
/// accessibility labels. A selection never changes any of the recorded data.
class EmberBarChart extends StatefulWidget {
  const EmberBarChart({
    super.key,
    required this.values,
    required this.labels,
    required this.maxValue,
    required this.color,
    this.labelEvery = 1,
    this.height = 190,
    this.axisTop,
    this.axisMid,
    this.valueTexts,
    this.tooltips,
    this.highlightLast = true,
    this.seriesId,
    this.emptyLabel,
    this.available,
  });

  final List<double> values;
  final List<String> labels;
  final double maxValue;
  final Color color;
  final int labelEvery;
  final double height;
  final String? axisTop;
  final String? axisMid;
  final List<String>? valueTexts;
  final List<String>? tooltips;
  final bool highlightLast;

  /// Change when a filter or date window changes, even if labels are identical.
  final Object? seriesId;

  /// The localized prompt shown before any selection.
  final String? emptyLabel;

  /// Optional eligibility mask: no scored period is not the same as 0%.
  final List<bool>? available;

  @override
  State<EmberBarChart> createState() => _EmberBarChartState();
}

class _EmberBarChartState extends State<EmberBarChart>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: EmberMotion.progress,
  );
  late List<double> _from = List.filled(widget.values.length, 0);
  late List<double> _to = _shares(widget);
  int? _selected;
  bool _initialized = false;
  bool _reduced = false;

  static List<double> _shares(EmberBarChart chart) => [
    for (final value in chart.values)
      (value / (chart.maxValue > 0 ? chart.maxValue : 1)).clamp(0.0, 1.0).toDouble(),
  ];

  double _shareAt(int i) =>
      _from[i] + (_to[i] - _from[i]) * EmberMotion.curve.transform(_controller.value);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = EmberMotion.reduced(context);
    if (_reduced) {
      _controller.value = 1;
    } else if (!_initialized) {
      _controller.forward(from: 0);
    }
    _initialized = true;
  }

  @override
  void didUpdateWidget(EmberBarChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    final sameWindow = oldWidget.seriesId == widget.seriesId &&
        listEquals(oldWidget.labels, widget.labels) &&
        oldWidget.values.length == widget.values.length;
    final dataChanged = !listEquals(oldWidget.values, widget.values) ||
        oldWidget.maxValue != widget.maxValue ||
        !listEquals(oldWidget.available, widget.available);
    if (!sameWindow) _selected = null;
    if (!sameWindow || dataChanged) {
      _from = sameWindow
          ? [for (var i = 0; i < _to.length; i++) _shareAt(i)]
          : List.filled(widget.values.length, 0);
      _to = _shares(widget);
      if (_reduced) {
        _controller.value = 1;
      } else {
        _controller.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _detail(int index) {
    final tips = widget.tooltips;
    if (tips != null && index < tips.length) return tips[index];
    final label = index < widget.labels.length ? widget.labels[index] : '${index + 1}';
    final value = widget.valueTexts != null && index < widget.valueTexts!.length
        ? widget.valueTexts![index]
        : widget.values[index].toString();
    return '$label · $value';
  }

  void _select(int index, {bool toggle = false}) {
    final next = toggle && _selected == index ? null : index;
    if (next == _selected) return;
    setState(() => _selected = next);
    if (next != null) EmberHaptics.selection(context);
  }

  void _pick(double dx, double width, {bool toggle = false}) {
    final n = widget.values.length;
    if (n == 0 || width <= _BarPainter.gutter || dx < _BarPainter.gutter) return;
    final slot = (width - _BarPainter.gutter) / n;
    _select(((dx - _BarPainter.gutter) / slot).floor().clamp(0, n - 1), toggle: toggle);
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selected;
    final text = Theme.of(context).textTheme;
    final accent = emberReadableForeground(widget.color, [EmberColors.surface], minimum: 3);
    final detail = selected == null ? widget.emptyLabel : _detail(selected);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (detail != null)
          Container(
            key: const Key('chart-detail'),
            padding: const EdgeInsets.symmetric(horizontal: EmberSpace.md, vertical: EmberSpace.sm),
            decoration: BoxDecoration(
              color: selected == null
                  ? EmberColors.surfaceHigh
                  : Color.alphaBlend(accent.withValues(alpha: .12), EmberColors.surface),
              borderRadius: EmberRadius.controlBorder,
            ),
            child: Semantics(
              liveRegion: selected != null,
              child: Text(
                detail,
                style: text.bodySmall?.copyWith(
                  color: selected == null ? EmberColors.textMuted : EmberColors.text,
                  fontWeight: selected == null ? null : FontWeight.w600,
                ),
              ),
            ),
          ),
        const SizedBox(height: EmberSpace.sm),
        SizedBox(
          height: widget.height,
          child: LayoutBuilder(
            builder: (context, box) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTapUp: (d) => _pick(d.localPosition.dx, box.maxWidth, toggle: true),
              onHorizontalDragStart: (d) => _pick(d.localPosition.dx, box.maxWidth),
              onHorizontalDragUpdate: (d) => _pick(d.localPosition.dx, box.maxWidth),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  RepaintBoundary(
                    child: CustomPaint(
                      painter: _BarPainter(
                        animation: _controller,
                        from: _from,
                        to: _to,
                        labels: widget.labels,
                        color: accent,
                        muted: EmberColors.textMuted,
                        foreground: EmberColors.text,
                        track: EmberColors.track,
                        labelEvery: math.max(1, widget.labelEvery),
                        axisTop: widget.axisTop,
                        axisMid: widget.axisMid,
                        valueTexts: widget.valueTexts,
                        available: widget.available,
                        highlightLast: widget.highlightLast,
                        selected: selected,
                        textScaler: MediaQuery.textScalerOf(context),
                      ),
                    ),
                  ),
                  if (widget.values.isNotEmpty && box.maxWidth > _BarPainter.gutter)
                    Positioned.fill(
                      left: _BarPainter.gutter,
                      child: Row(
                        children: [
                          for (var i = 0; i < widget.values.length; i++)
                            Expanded(
                              child: Semantics(
                                key: ValueKey('chart-bar-$i'),
                                label: _detail(i),
                                button: true,
                                selected: selected == i,
                                onTap: () => _select(i, toggle: true),
                                child: const SizedBox.expand(),
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _BarPainter extends CustomPainter {
  _BarPainter({
    required this.animation,
    required this.from,
    required this.to,
    required this.labels,
    required this.color,
    required this.muted,
    required this.foreground,
    required this.track,
    required this.labelEvery,
    required this.axisTop,
    required this.axisMid,
    required this.valueTexts,
    required this.available,
    required this.highlightLast,
    required this.selected,
    required this.textScaler,
  }) : super(repaint: animation);

  static const gutter = 38.0;
  final Animation<double> animation;
  final List<double> from;
  final List<double> to;
  final List<String> labels;
  final Color color;
  final Color muted;
  final Color foreground;
  final Color track;
  final int labelEvery;
  final String? axisTop;
  final String? axisMid;
  final List<String>? valueTexts;
  final List<bool>? available;
  final bool highlightLast;
  final int? selected;
  final TextScaler textScaler;

  void _text(Canvas canvas, String text, Offset anchor, {
    Color? colour,
    FontWeight? weight,
    required double maxWidth,
    bool right = false,
    bool center = false,
    bool above = false,
  }) {
    if (maxWidth <= 0) return;
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(color: colour ?? muted, fontSize: 10, fontWeight: weight),
      ),
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: maxWidth);
    tp.paint(canvas, Offset(
      anchor.dx - (right ? tp.width : center ? tp.width / 2 : 0),
      anchor.dy - (above ? tp.height : 0),
    ));
    tp.dispose();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (to.isEmpty || size.width <= gutter) return;
    final labelHeight = math.max(20.0, textScaler.scale(12) + 8);
    final chartTop = math.max(22.0, textScaler.scale(12) + 8);
    final chartHeight = size.height - labelHeight - chartTop;
    if (chartHeight <= 4) return;
    final slot = (size.width - gutter) / to.length;
    final barWidth = math.min(slot * .68, 28.0);
    final baseline = chartTop + chartHeight;
    final progress = EmberMotion.curve.transform(animation.value);

    final guide = Paint()..color = track;
    void line(double y, String? label, {bool dashed = true}) {
      if (dashed) {
        for (var x = gutter; x < size.width; x += 8) {
          canvas.drawLine(Offset(x, y), Offset(math.min(x + 4, size.width), y), guide);
        }
      } else {
        canvas.drawLine(Offset(gutter, y), Offset(size.width, y), guide);
      }
      if (label != null) {
        _text(canvas, label, Offset(gutter - 6, y - textScaler.scale(6)),
            maxWidth: gutter - 6, right: true);
      }
    }

    line(chartTop, axisTop);
    if (axisMid != null) line(chartTop + chartHeight / 2, axisMid);
    line(baseline, '0', dashed: false);

    for (var i = 0; i < to.length; i++) {
      final center = gutter + slot * (i + .5);
      final x = center - barWidth / 2;
      final radius = Radius.circular(barWidth / 3);
      final share = from[i] + (to[i] - from[i]) * progress;
      final isSelected = selected == i;
      final hasData = available == null || i >= available!.length || available![i];
      final h = math.max(chartHeight * share, 3.0);

      if (isSelected) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(center - slot / 2, chartTop - 4, slot, chartHeight + 8),
            Radius.circular(math.min(8, slot / 2)),
          ),
          Paint()..color = color.withValues(alpha: .10),
        );
      }
      final rect = RRect.fromRectAndRadius(Rect.fromLTWH(x, baseline - h, barWidth, h), radius);
      if (hasData) {
        final base = to[i] <= 0
            ? muted.withValues(alpha: .55)
            : (to[i] >= .999 || isSelected ? color : Color.lerp(track, color, .72)!);
        canvas.drawRRect(rect, Paint()..color = base);
      } else {
        canvas.drawRRect(rect, Paint()
            ..color = muted
            ..style = PaintingStyle.stroke);
      }
      if (isSelected) {
        canvas.drawRRect(
          rect.inflate(1),
          Paint()
            ..color = foreground
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.3,
        );
      }

      final figure = valueTexts != null && i < valueTexts!.length ? valueTexts![i] : '';
      if (figure.isNotEmpty && !isSelected && hasData && animation.isCompleted) {
        _text(canvas, figure, Offset(center, baseline - h - 3),
            colour: foreground, weight: FontWeight.w600, maxWidth: slot, center: true, above: true);
      }

      if ((i % labelEvery == 0 || (highlightLast && i == to.length - 1)) && i < labels.length) {
        final today = highlightLast && i == to.length - 1;
        _text(canvas, labels[i], Offset(center, baseline + 5),
            colour: today || isSelected ? foreground : muted,
            weight: today || isSelected ? FontWeight.w700 : null,
            maxWidth: (i == 0 || i == to.length - 1) ? slot : slot * labelEvery, center: true);
      }
    }
  }

  @override
  bool shouldRepaint(_BarPainter old) =>
      old.animation != animation ||
      old.from != from ||
      old.to != to ||
      !listEquals(old.labels, labels) ||
      old.color != color ||
      old.muted != muted ||
      old.foreground != foreground ||
      old.track != track ||
      old.labelEvery != labelEvery ||
      old.axisTop != axisTop ||
      old.axisMid != axisMid ||
      !listEquals(old.valueTexts, valueTexts) ||
      !listEquals(old.available, available) ||
      old.highlightLast != highlightLast ||
      old.selected != selected ||
      old.textScaler != textScaler;
}
