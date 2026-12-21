import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../l10n/strings.dart';
import '../../theme/ember_design.dart';
import '../common/ember_motion.dart';
import '../common/ember_surface.dart';
import 'progress_card_data.dart';

enum ProgressCardFormat {
  square(360), story(640);

  const ProgressCardFormat(this.height);
  final double height;
}

enum ProgressCardStyle {
  ember(Color(0xFF201A18), Color(0xFF48271E), Color(0xFFFFF3E9), Color(0xFFFFA369)),
  cream(Color(0xFFFFF6E8), Color(0xFFFFE0C0), Color(0xFF321E13), Color(0xFFAE431D)),
  ocean(Color(0xFF102332), Color(0xFF1B4656), Color(0xFFF1FBFF), Color(0xFF8CE0E1));

  const ProgressCardStyle(this.background, this.gradientEnd, this.foreground, this.accent);
  final Color background;
  final Color gradientEnd;
  final Color foreground;
  final Color accent;
}

const _logo = AssetImage('assets/branding/ember_arc_basic_dark.png');

/// Captures only the fixed-size card (never the composer, widgets behind the
/// route or a system screenshot). 3x produces 1080×1080 / 1080×1920 PNGs.
Future<Uint8List> captureProgressCard(RenderRepaintBoundary boundary) async {
  final image = await boundary.toImage(pixelRatio: 3);
  try {
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    if (bytes == null) throw StateError('PNG encoding failed');
    return bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes);
  } finally {
    image.dispose();
  }
}

typedef ProgressCardSharer = Future<void> Function(Uint8List png);
typedef ProgressCardCapture = Future<Uint8List> Function(RenderRepaintBoundary boundary);

final progressCardCaptureProvider = Provider<ProgressCardCapture>((_) => captureProgressCard);

final progressCardSharerProvider = Provider<ProgressCardSharer>((_) => (png) async {
  // share_plus writes a temporary file for the Android chooser; no gallery
  // access or network permission is needed. Do not include names in filenames.
  await SharePlus.instance.share(ShareParams(
    files: [XFile.fromData(png, mimeType: 'image/png')],
    fileNameOverrides: ['ember-arc-progress.png'],
  ));
});

Future<void> openProgressCard(BuildContext context, ProgressCardData data) async {
  await Navigator.of(context).push(MaterialPageRoute<void>(
    builder: (_) => ProgressCardScreen(data: data),
  ));
}

class ProgressCardScreen extends ConsumerStatefulWidget {
  const ProgressCardScreen({super.key, required this.data});
  final ProgressCardData data;

  @override
  ConsumerState<ProgressCardScreen> createState() => _ProgressCardScreenState();
}

class _ProgressCardScreenState extends ConsumerState<ProgressCardScreen> {
  final _boundary = GlobalKey();
  ProgressCardFormat _format = ProgressCardFormat.square;
  ProgressCardStyle _style = ProgressCardStyle.ember;
  bool _includeName = false;
  bool _includeDate = true;
  bool _sharing = false;

  Future<void> _share() async {
    if (_sharing) return;
    final sharer = ref.read(progressCardSharerProvider);
    final capture = ref.read(progressCardCaptureProvider);
    setState(() => _sharing = true);
    try {
      await precacheImage(_logo, context);
      if (!mounted) return;
      final cardContext = _boundary.currentContext;
      if (cardContext == null || !cardContext.mounted) return;
      // The preview can be above the viewport when the user scrolls through
      // controls. Bring it on screen, then wait for the updated layer to paint.
      await Scrollable.ensureVisible(cardContext, alignment: 0);
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      final boundary = _boundary.currentContext?.findRenderObject();
      if (boundary is! RenderRepaintBoundary || !boundary.hasSize) {
        throw StateError('Card not laid out');
      }
      final png = await capture(boundary);
      if (!mounted) return;
      await sharer(png);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(strings.shareCardFailed)));
      }
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  String _styleName(ProgressCardStyle style) => switch (style) {
    ProgressCardStyle.ember => strings.shareStyleEmber,
    ProgressCardStyle.cream => strings.shareStyleCream,
    ProgressCardStyle.ocean => strings.shareStyleOcean,
  };

  Widget _choice(String label, String key, bool selected, VoidCallback onTap) => ChoiceChip(
    key: Key(key), label: Text(label), selected: selected,
    onSelected: _sharing ? null : (_) {
      EmberHaptics.selection(context);
      onTap();
    },
  );

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    return Scaffold(
      appBar: AppBar(title: Text(strings.shareCardTitle)),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: SingleChildScrollView(
              padding: EmberSpace.pagePadding,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: _format == ProgressCardFormat.story ? 252 : 360),
                    child: AspectRatio(
                      aspectRatio: 360 / _format.height,
                      child: FittedBox(
                        fit: BoxFit.contain,
                        child: RepaintBoundary(
                          key: _boundary,
                          child: ProgressCardArtwork(
                            data: data, format: _format, style: _style,
                            includeName: _includeName, includeDate: _includeDate,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: EmberSpace.lg),
                Text(strings.shareCardFormat, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: EmberSpace.xs),
                Wrap(spacing: 8, runSpacing: 6, children: [
                  _choice(strings.shareSquare, 'share-card-square', _format == ProgressCardFormat.square,
                      () => setState(() => _format = ProgressCardFormat.square)),
                  _choice(strings.shareStory, 'share-card-story', _format == ProgressCardFormat.story,
                      () => setState(() => _format = ProgressCardFormat.story)),
                ]),
                const SizedBox(height: EmberSpace.md),
                Text(strings.shareCardStyle, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: EmberSpace.xs),
                Wrap(spacing: 8, runSpacing: 6, children: [
                  for (final style in ProgressCardStyle.values)
                    ChoiceChip(
                      key: Key('share-card-style-${style.name}'),
                      avatar: CircleAvatar(backgroundColor: style.accent),
                      label: Text(_styleName(style)), selected: _style == style,
                      onSelected: _sharing ? null : (_) {
                        EmberHaptics.selection(context);
                        setState(() => _style = style);
                      },
                    ),
                ]),
                const SizedBox(height: EmberSpace.md),
                EmberSurface(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(strings.shareCardPrivacy, style: Theme.of(context).textTheme.titleMedium),
                  if (data.habitName != null)
                    SwitchListTile(
                      key: const Key('share-card-name'),
                      contentPadding: EdgeInsets.zero, title: Text(strings.shareIncludeName),
                      value: _includeName, onChanged: _sharing ? null : (v) => setState(() => _includeName = v),
                    ),
                  if (data.start != null)
                    SwitchListTile(
                      key: const Key('share-card-date'),
                      contentPadding: EdgeInsets.zero, title: Text(strings.shareIncludeDate),
                      value: _includeDate, onChanged: _sharing ? null : (v) => setState(() => _includeDate = v),
                    ),
                  Text(strings.shareCardPrivacyHint, style: Theme.of(context).textTheme.bodySmall),
                ])),
              ]),
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            key: const Key('share-card-export'),
            onPressed: _sharing ? null : _share,
            icon: _sharing
                ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.share_outlined),
            label: Text(_sharing ? strings.sharePreparingImage : strings.sharePng),
          ),
        ),
      ),
    );
  }
}

/// A deliberately fixed composition, so changing device width, theme, or
/// accessibility text scale never changes the exported image. The surrounding
/// composer still follows the user's text size, theme and reduced motion.
class ProgressCardArtwork extends StatelessWidget {
  const ProgressCardArtwork({
    super.key, required this.data, required this.format, required this.style,
    required this.includeName, required this.includeDate,
  });
  final ProgressCardData data;
  final ProgressCardFormat format;
  final ProgressCardStyle style;
  final bool includeName;
  final bool includeDate;

  IconData get _glyph => switch (data.kind) {
    ProgressCardKind.daily => Icons.today_rounded,
    ProgressCardKind.weekly => Icons.bar_chart_rounded,
    ProgressCardKind.streak => Icons.local_fire_department_rounded,
    ProgressCardKind.badge => Icons.workspace_premium_rounded,
    ProgressCardKind.challenge => Icons.emoji_events_rounded,
  };

  String? get _date {
    final start = data.start;
    if (!includeDate || start == null) return null;
    final end = data.end ?? start;
    final format = DateFormat.yMMMd();
    return start == end ? format.format(start) : '${format.format(start)} – ${format.format(end)}';
  }

  TextStyle _text(double size, {FontWeight weight = FontWeight.w500, Color? color}) => TextStyle(
    color: color ?? style.foreground, fontSize: size, fontWeight: weight, height: 1.18,
    decoration: TextDecoration.none,
  );

  @override
  Widget build(BuildContext context) {
    final story = format == ProgressCardFormat.story;
    final muted = style.foreground.withValues(alpha: .82);
    final date = _date;
    final name = includeName ? data.habitName : null;
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
      child: SizedBox(
        key: const Key('share-card-artwork'),
        width: 360, height: format.height,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft, end: Alignment.bottomRight,
              colors: [style.background, style.gradientEnd],
            ),
          ),
          child: Padding(
            padding: EdgeInsets.all(story ? 26 : 22),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                ClipRRect(borderRadius: BorderRadius.circular(9),
                    child: const Image(image: _logo, width: 32, height: 32)),
                const SizedBox(width: 10),
                Expanded(child: Text('Ember Arc', style: _text(18, weight: FontWeight.w700))),
              ]),
              SizedBox(height: story ? 26 : 12),
              Text(data.title, maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: _text(story ? 24 : 18, weight: FontWeight.w600)),
              if (date != null) Text(date, maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: _text(11, color: muted)),
              if (data.status != null) Text(data.status!, maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: _text(11, color: muted)),
              Expanded(
                // Long translated labels and optional dates/names can reduce
                // the available height. Scale the hero as a unit, rather than
                // clipping the metric or distorting its progress ring.
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: SizedBox(
                    width: story ? 308 : 316,
                    child: story
                        ? Column(mainAxisSize: MainAxisSize.min, children: [
                            _art(130),
                            const SizedBox(height: 16),
                            _metric(40),
                          ])
                        : Row(children: [
                            Expanded(child: _metric(37)),
                            const SizedBox(width: 12),
                            _art(84),
                          ]),
                  ),
                ),
              ),
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(story ? 18 : 13),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  color: style.foreground.withValues(alpha: .07),
                  border: Border.all(color: style.foreground.withValues(alpha: .12)),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(data.detail, maxLines: 3, overflow: TextOverflow.ellipsis,
                      style: _text(story ? 17 : 14, weight: FontWeight.w600)),
                  if (name != null) ...[
                    const SizedBox(height: 6),
                    Text(name, maxLines: 2, overflow: TextOverflow.ellipsis,
                        key: const Key('share-card-exported-name'), style: _text(13, color: muted)),
                  ],
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _metric(double size) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(
        width: double.infinity,
        child: FittedBox(
          fit: BoxFit.scaleDown, alignment: Alignment.centerLeft,
          child: Text(data.value, key: const Key('share-card-value'),
              maxLines: 1, style: _text(size, weight: FontWeight.w800, color: style.accent)),
        ),
      ),
      const SizedBox(height: 5),
      Text(data.label, maxLines: 2, overflow: TextOverflow.ellipsis,
          style: _text(13, weight: FontWeight.w600)),
    ],
  );

  Widget _art(double size) => SizedBox.square(
    dimension: size,
    child: Stack(fit: StackFit.expand, children: [
      if (data.rate != null)
        CircularProgressIndicator(
          value: data.rate, strokeWidth: size * .085, strokeCap: StrokeCap.round,
          backgroundColor: style.foreground.withValues(alpha: .13), color: style.accent,
        )
      else
        DecoratedBox(decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: style.accent.withValues(alpha: .12),
          border: Border.all(color: style.accent.withValues(alpha: .35), width: 2),
        )),
      Icon(_glyph, size: size * .44, color: style.accent),
    ]),
  );
}
