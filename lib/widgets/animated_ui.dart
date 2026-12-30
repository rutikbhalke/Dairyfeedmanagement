import 'package:flutter/material.dart';

import '../localization/formatters.dart';

/// One-shot staggered entrance animation (fade + gentle slide + subtle scale).
/// Uses a single [AnimationController] with an [Interval] (no Timers) so it
/// disposes safely and settles cleanly in widget tests.
class EntranceFadeSlide extends StatefulWidget {
  const EntranceFadeSlide({
    super.key,
    required this.child,
    this.delayMs = 0,
    this.durationMs = 420,
    this.offsetY = 18,
    this.beginScale = 0.97,
  });

  final Widget child;
  final int delayMs;
  final int durationMs;
  final double offsetY;
  final double beginScale;

  @override
  State<EntranceFadeSlide> createState() => _EntranceFadeSlideState();
}

class _EntranceFadeSlideState extends State<EntranceFadeSlide>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _curve;

  @override
  void initState() {
    super.initState();
    final totalMs = widget.delayMs + widget.durationMs;
    final beginInterval = totalMs > 0 ? widget.delayMs / totalMs : 0.0;
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: totalMs.clamp(1, 2000)),
    );
    _curve = CurvedAnimation(
      parent: _controller,
      curve: Interval(
        beginInterval.clamp(0.0, 0.9),
        1.0,
        curve: Curves.easeOutCubic,
      ),
    );
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.maybeOf(context)?.disableAnimations ?? false) {
      return widget.child;
    }
    return AnimatedBuilder(
      animation: _curve,
      child: widget.child,
      builder: (context, child) {
        final t = _curve.value;
        final scale = widget.beginScale + (1.0 - widget.beginScale) * t;
        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, widget.offsetY * (1.0 - t)),
            child: Transform.scale(
              scale: scale,
              child: child,
            ),
          ),
        );
      },
    );
  }
}

/// Tactile press-down micro-interaction for cards, chips, and hero buttons.
class AnimatedPressScale extends StatefulWidget {
  const AnimatedPressScale({
    super.key,
    required this.child,
    this.pressedScale = 0.97,
    this.enabled = true,
  });

  final Widget child;
  final double pressedScale;
  final bool enabled;

  @override
  State<AnimatedPressScale> createState() => _AnimatedPressScaleState();
}

class _AnimatedPressScaleState extends State<AnimatedPressScale> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (!widget.enabled || _pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed ? widget.pressedScale : 1.0,
        duration: Duration(milliseconds: _pressed ? 90 : 180),
        curve: _pressed ? Curves.easeOut : Curves.easeOutBack,
        child: widget.child,
      ),
    );
  }
}

/// Smoothly rolls currency values up/down with tabular figures.
class AnimatedRupeeText extends StatelessWidget {
  const AnimatedRupeeText({
    super.key,
    required this.value,
    this.style,
    this.duration = const Duration(milliseconds: 550),
    this.maxLines = 1,
    this.overflow = TextOverflow.ellipsis,
  });

  final double value;
  final TextStyle? style;
  final Duration duration;
  final int maxLines;
  final TextOverflow overflow;

  @override
  Widget build(BuildContext context) {
    final resolvedStyle = (style ?? const TextStyle()).copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: value),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, animatedValue, _) {
        return Text(
          AppFormatters.formatInr(animatedValue),
          style: resolvedStyle,
          maxLines: maxLines,
          overflow: overflow,
        );
      },
    );
  }
}

/// Smoothly animates a rounded progress indicator bar (0.0 .. 1.0).
class AnimatedProgressBar extends StatelessWidget {
  const AnimatedProgressBar({
    super.key,
    required this.progress,
    required this.fillColor,
    required this.trackColor,
    this.height = 7,
    this.duration = const Duration(milliseconds: 650),
  });

  final double progress;
  final Color fillColor;
  final Color trackColor;
  final double height;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final clamped = progress.isNaN ? 0.0 : progress.clamp(0.0, 1.0);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: clamped),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, animatedProgress, _) {
        return Container(
          height: height,
          decoration: BoxDecoration(
            color: trackColor,
            borderRadius: BorderRadius.circular(height),
          ),
          clipBehavior: Clip.antiAlias,
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: animatedProgress,
            heightFactor: 1.0,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOutCubic,
              decoration: BoxDecoration(
                color: fillColor,
                borderRadius: BorderRadius.circular(height),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// One-shot subtle diagonal sheen sweep over gradient hero cards on mount.
class AnimatedSheenSweep extends StatefulWidget {
  const AnimatedSheenSweep({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(20)),
  });

  final Widget child;
  final BorderRadius borderRadius;

  @override
  State<AnimatedSheenSweep> createState() => _AnimatedSheenSweepState();
}

class _AnimatedSheenSweepState extends State<AnimatedSheenSweep>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    )..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.maybeOf(context)?.disableAnimations ?? false) {
      return widget.child;
    }
    return ClipRRect(
      borderRadius: widget.borderRadius,
      child: Stack(
        children: [
          widget.child,
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  final t = Curves.easeInOutCubic.transform(_controller.value);
                  if (t >= 1.0 || t <= 0.0) return const SizedBox.shrink();
                  final beginX = -1.8 + 3.6 * t;
                  return DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment(beginX, -0.6),
                        end: Alignment(beginX + 0.75, 0.6),
                        colors: [
                          Colors.white.withValues(alpha: 0.0),
                          Colors.white.withValues(alpha: 0.14),
                          Colors.white.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Smoothly morphs between dark-mode moon and light-mode sun icons.
class AnimatedThemeIconButton extends StatelessWidget {
  const AnimatedThemeIconButton({
    super.key,
    required this.isLight,
    required this.tooltip,
    required this.onPressed,
  });

  final bool isLight;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      icon: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        switchInCurve: Curves.easeOutBack,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) => RotationTransition(
          turns: Tween<double>(begin: 0.75, end: 1.0).animate(animation),
          child: ScaleTransition(
            scale: animation,
            child: FadeTransition(opacity: animation, child: child),
          ),
        ),
        child: Icon(
          isLight ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
          key: ValueKey(isLight),
        ),
      ),
    );
  }
}

/// Smooth animated EN / मराठी language switch pill.
class AnimatedLanguagePill extends StatelessWidget {
  const AnimatedLanguagePill({
    super.key,
    required this.label,
    required this.onTap,
    this.showIcon = true,
  });

  final String label;
  final VoidCallback onTap;
  final bool showIcon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AnimatedPressScale(
      pressedScale: 0.92,
      child: Material(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(50),
        child: InkWell(
          borderRadius: BorderRadius.circular(50),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(50),
              border: Border.all(
                color: scheme.primary.withValues(alpha: 0.25),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (showIcon) ...[
                  Icon(
                    Icons.translate_rounded,
                    size: 14,
                    color: scheme.primary,
                  ),
                  const SizedBox(width: 4),
                ],
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  transitionBuilder: (child, animation) => ScaleTransition(
                    scale: animation,
                    child: FadeTransition(opacity: animation, child: child),
                  ),
                  child: Text(
                    label,
                    key: ValueKey(label),
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: scheme.primary,
                        ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
