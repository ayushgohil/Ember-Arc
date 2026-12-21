import 'package:flutter/gestures.dart' show kPrimaryButton, kTouchSlop;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../theme/ember_design.dart';

import 'ember_motion.dart';

/// A light, interruptible press response for custom touch surfaces. The fixed
/// outer gesture target stays in place while only its contents scale.
class EmberPressable extends StatefulWidget {
  const EmberPressable({
    super.key,
    required this.onTap,
    this.onLongPress,
    this.excludeFromSemantics = false,
    required this.child,
  });

  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool excludeFromSemantics;
  final Widget child;

  @override
  State<EmberPressable> createState() => _EmberPressableState();
}

class _ShowDetailsIntent extends Intent {
  const _ShowDetailsIntent();
}

class _EmberPressableState extends State<EmberPressable> {
  bool _pressed = false;
  bool _showFocus = false;
  int? _pointer;
  Offset? _origin;

  void _release(int pointer) {
    if (pointer != _pointer) return;
    _pointer = null;
    _origin = null;
    _setPressed(false);
  }

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final reduced = EmberMotion.reduced(context);
    // Pointer feedback starts immediately rather than waiting for the tap
    // recognizer to win the arena. It never handles the actual tap itself.
    return FocusableActionDetector(
      includeFocusSemantics: !widget.excludeFromSemantics,
      onShowFocusHighlight: (show) {
        if (_showFocus != show) setState(() => _showFocus = show);
      },
      shortcuts: {
        const SingleActivator(LogicalKeyboardKey.enter): const ActivateIntent(),
        const SingleActivator(LogicalKeyboardKey.space): const ActivateIntent(),
        if (widget.onLongPress != null)
          const SingleActivator(LogicalKeyboardKey.f10, shift: true): const _ShowDetailsIntent(),
      },
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) {
          widget.onTap();
          return null;
        }),
        if (widget.onLongPress != null)
          _ShowDetailsIntent: CallbackAction<_ShowDetailsIntent>(onInvoke: (_) {
            widget.onLongPress!();
            return null;
          }),
      },
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (event) {
          if (_pointer != null || event.buttons != kPrimaryButton) return;
          _pointer = event.pointer;
          _origin = event.position;
          _setPressed(true);
        },
        onPointerMove: (event) {
          if (event.pointer == _pointer &&
              (event.position - _origin!).distance > kTouchSlop) {
            _setPressed(false);
          }
        },
        onPointerUp: (event) => _release(event.pointer),
        onPointerCancel: (event) => _release(event.pointer),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: widget.excludeFromSemantics,
          onTapCancel: () => _setPressed(false),
          onTap: widget.onTap,
          onLongPress: widget.onLongPress,
          child: AnimatedScale(
            scale: _pressed && !reduced ? .97 : 1,
            duration: EmberMotion.duration(
              context,
              _pressed ? EmberMotion.press : EmberMotion.quick,
            ),
            curve: EmberMotion.curve,
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                borderRadius: EmberRadius.cardBorder,
                border: _showFocus
                    ? Border.all(color: Theme.of(context).colorScheme.onSurface, width: 2)
                    : null,
              ),
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}
