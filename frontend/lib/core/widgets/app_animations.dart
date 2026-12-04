import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Lightweight entrance animation combining a gentle fade and vertical slide.
/// Automatically skips animation when system reduced-motion is enabled.
class FadeSlideEntrance extends StatefulWidget {
  const FadeSlideEntrance({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: 260),
    this.beginOffset = const Offset(0, 0.035),
  });

  final Widget child;
  final Duration delay;
  final Duration duration;
  final Offset beginOffset;

  @override
  State<FadeSlideEntrance> createState() => _FadeSlideEntranceState();
}

class _FadeSlideEntranceState extends State<FadeSlideEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _offset;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    );
    final CurvedAnimation curve = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _opacity = curve;
    _offset = Tween<Offset>(
      begin: widget.beginOffset,
      end: Offset.zero,
    ).animate(curve);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;

    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
      return;
    }

    if (widget.delay == Duration.zero) {
      _controller.forward();
    } else {
      Future<void>.delayed(widget.delay, () {
        if (mounted) {
          _controller.forward();
        }
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(
        position: _offset,
        child: widget.child,
      ),
    );
  }
}

/// Adds subtle press scale feedback without interfering with nested gestures.
class AnimatedPressScale extends StatefulWidget {
  const AnimatedPressScale({
    super.key,
    required this.child,
    this.enabled = true,
    this.pressedScale = 0.98,
  });

  final Widget child;
  final bool enabled;
  final double pressedScale;

  @override
  State<AnimatedPressScale> createState() => _AnimatedPressScaleState();
}

class _AnimatedPressScaleState extends State<AnimatedPressScale> {
  bool _pressed = false;

  void _setPressed(bool next) {
    if (_pressed == next || !mounted) return;
    setState(() => _pressed = next);
  }

  @override
  Widget build(BuildContext context) {
    final bool disableMotion = MediaQuery.disableAnimationsOf(context);
    final double scale =
        widget.enabled && _pressed && !disableMotion ? widget.pressedScale : 1.0;

    return Listener(
      onPointerDown: widget.enabled ? (_) => _setPressed(true) : null,
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: scale,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// Compact favourite heart toggle with smooth scale & icon crossfade.
class AnimatedFavouriteButton extends StatefulWidget {
  const AnimatedFavouriteButton({
    super.key,
    required this.isFavourite,
    required this.onPressed,
    this.iconSize = 21,
    this.padding = const EdgeInsets.all(8),
    this.activeColor = const Color(0xFFE11D48),
    this.inactiveColor = AppTheme.deepBlue,
  });

  final bool isFavourite;
  final VoidCallback onPressed;
  final double iconSize;
  final EdgeInsetsGeometry padding;
  final Color activeColor;
  final Color inactiveColor;

  @override
  State<AnimatedFavouriteButton> createState() =>
      _AnimatedFavouriteButtonState();
}

class _AnimatedFavouriteButtonState extends State<AnimatedFavouriteButton> {
  bool _bouncing = false;

  void _handleTap() {
    setState(() => _bouncing = true);
    widget.onPressed();
    Future<void>.delayed(const Duration(milliseconds: 180), () {
      if (mounted) {
        setState(() => _bouncing = false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message:
          widget.isFavourite ? 'Remove from favourites' : 'Add to favourites',
      child: Material(
        color: Colors.white.withValues(alpha: 0.94),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: _handleTap,
          child: Padding(
            padding: widget.padding,
            child: AnimatedScale(
              scale: _bouncing ? 1.2 : 1.0,
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOutBack,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                transitionBuilder: (Widget child, Animation<double> anim) =>
                    ScaleTransition(scale: anim, child: child),
                child: Icon(
                  widget.isFavourite
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  key: ValueKey<bool>(widget.isFavourite),
                  size: widget.iconSize,
                  color: widget.isFavourite
                      ? widget.activeColor
                      : widget.inactiveColor,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
