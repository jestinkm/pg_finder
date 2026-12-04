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
  late final CurvedAnimation _curve;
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
    _curve = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _opacity = _curve;
    _offset = Tween<Offset>(
      begin: widget.beginOffset,
      end: Offset.zero,
    ).animate(_curve);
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
    _curve.dispose();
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

/// Smooth soft-gradient backdrop for authentication screens with a gentle
/// finite entrance transition that settles cleanly and honors reduced motion.
class AnimatedAuthBackground extends StatefulWidget {
  const AnimatedAuthBackground({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  State<AnimatedAuthBackground> createState() => _AnimatedAuthBackgroundState();
}

class _AnimatedAuthBackgroundState extends State<AnimatedAuthBackground> {
  bool _entered = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_entered) {
        setState(() => _entered = true);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final bool disableMotion = MediaQuery.disableAnimationsOf(context);
    final bool active = _entered || disableMotion;

    return AnimatedContainer(
      duration: disableMotion ? Duration.zero : const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: active ? Alignment.topLeft : Alignment.topCenter,
          end: active ? Alignment.bottomRight : Alignment.bottomLeft,
          colors: <Color>[
            AppTheme.softTeal.withValues(alpha: active ? 0.55 : 0.3),
            AppTheme.background,
            const Color(0xFFE0F2FE).withValues(alpha: active ? 0.45 : 0.2),
          ],
          stops: const <double>[0.0, 0.55, 1.0],
        ),
      ),
      child: widget.child,
    );
  }
}

/// Animated badge wrapper that smoothly scales in/out when unread count changes.
class AnimatedNotificationBadge extends StatelessWidget {
  const AnimatedNotificationBadge({
    super.key,
    required this.count,
    required this.child,
  });

  final int count;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final bool disableMotion = MediaQuery.disableAnimationsOf(context);
    return Badge(
      isLabelVisible: count > 0,
      label: AnimatedSwitcher(
        duration:
            disableMotion ? Duration.zero : const Duration(milliseconds: 220),
        transitionBuilder: (Widget item, Animation<double> animation) =>
            ScaleTransition(scale: animation, child: item),
        child: Text(
          count > 99 ? '99+' : '$count',
          key: ValueKey<int>(count),
        ),
      ),
      child: child,
    );
  }
}

/// Subtle bottom navigation icon scale/crossfade transition.
class AnimatedNavIcon extends StatelessWidget {
  const AnimatedNavIcon({
    super.key,
    required this.icon,
    required this.selected,
  });

  final IconData icon;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final bool disableMotion = MediaQuery.disableAnimationsOf(context);
    return AnimatedScale(
      scale: selected && !disableMotion ? 1.12 : 1.0,
      duration:
          disableMotion ? Duration.zero : const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      child: Icon(icon),
    );
  }
}

/// Lightweight 3-dot wave indicator shown while the other chat participant types.
class AnimatedTypingIndicator extends StatefulWidget {
  const AnimatedTypingIndicator({super.key});

  @override
  State<AnimatedTypingIndicator> createState() =>
      _AnimatedTypingIndicatorState();
}

class _AnimatedTypingIndicatorState extends State<AnimatedTypingIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool disableMotion = MediaQuery.disableAnimationsOf(context);
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(16),
            topRight: Radius.circular(16),
            bottomRight: Radius.circular(16),
            bottomLeft: Radius.circular(4),
          ),
          border: Border.all(color: AppTheme.borderColor),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: List<Widget>.generate(3, (int index) {
            if (disableMotion) {
              return Container(
                width: 7,
                height: 7,
                margin: EdgeInsets.only(right: index < 2 ? 5 : 0),
                decoration: const BoxDecoration(
                  color: AppTheme.teal,
                  shape: BoxShape.circle,
                ),
              );
            }
            return AnimatedBuilder(
              animation: _controller,
              builder: (_, __) {
                final double t = (_controller.value + index * 0.2) % 1.0;
                final double wave = (1.0 - (2.0 * (t - 0.5)).abs()).clamp(0, 1);
                return Transform.translate(
                  offset: Offset(0, -3.0 * wave),
                  child: Opacity(
                    opacity: 0.4 + 0.6 * wave,
                    child: Container(
                      width: 7,
                      height: 7,
                      margin: EdgeInsets.only(right: index < 2 ? 5 : 0),
                      decoration: const BoxDecoration(
                        color: AppTheme.teal,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                );
              },
            );
          }),
        ),
      ),
    );
  }
}

/// Lightweight built-in shimmer box for loading skeleton placeholders.
class PgShimmerBox extends StatefulWidget {
  const PgShimmerBox({
    super.key,
    required this.height,
    this.width = double.infinity,
    this.borderRadius = 12,
  });

  final double height;
  final double width;
  final double borderRadius;

  @override
  State<PgShimmerBox> createState() => _PgShimmerBoxState();
}

class _PgShimmerBoxState extends State<PgShimmerBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool disableMotion = MediaQuery.disableAnimationsOf(context);
    if (disableMotion) {
      return Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: const Color(0xFFE2E8F0),
          borderRadius: BorderRadius.circular(widget.borderRadius),
        ),
      );
    }

    return AnimatedBuilder(
      animation: _controller,
      builder: (_, __) {
        final double slide = -1.0 + 2.0 * _controller.value;
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.borderRadius),
            gradient: LinearGradient(
              begin: Alignment(slide - 1.0, 0),
              end: Alignment(slide + 1.0, 0),
              colors: const <Color>[
                Color(0xFFE2E8F0),
                Color(0xFFF1F5F9),
                Color(0xFFE2E8F0),
              ],
            ),
          ),
        );
      },
    );
  }
}
