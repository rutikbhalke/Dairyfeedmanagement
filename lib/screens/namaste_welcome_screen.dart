import 'package:flutter/material.dart';

import '../models/app_preferences.dart';
import '../theme/app_theme.dart';

/// Apple-style minimalist animated greeting ("Namaste" / "नमस्ते") shown
/// smoothly whenever an authenticated user opens the app or completes login.
/// Uses a single AnimationController (no stray Timers) so widget tests settle
/// cleanly.
class NamasteWelcomeScreen extends StatefulWidget {
  const NamasteWelcomeScreen({
    super.key,
    required this.language,
    required this.dairyName,
    required this.onFinished,
  });

  final AppLanguage language;
  final String dairyName;
  final VoidCallback onFinished;

  @override
  State<NamasteWelcomeScreen> createState() => _NamasteWelcomeScreenState();
}

class _NamasteWelcomeScreenState extends State<NamasteWelcomeScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fadeIn;
  late final Animation<double> _fadeOut;
  late final Animation<double> _scale;
  late final Animation<double> _slideY;
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1450),
    );
    _fadeIn = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.35, curve: Curves.easeOutCubic),
    );
    _fadeOut = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.75, 1.0, curve: Curves.easeInCubic),
    );
    _scale = Tween<double>(begin: 0.88, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.55, curve: Curves.easeOutBack),
      ),
    );
    _slideY = Tween<double>(begin: 18, end: 0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.45, curve: Curves.easeOutCubic),
      ),
    );
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _finish();
      }
    });
    _controller.forward();
  }

  void _finish() {
    if (_completed || !mounted) return;
    _completed = true;
    widget.onFinished();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isMr = widget.language == AppLanguage.marathi;
    final greeting = isMr ? 'नमस्ते' : 'Namaste';
    final sub = isMr ? 'आपले स्वागत आहे' : 'Welcome back';

    return Scaffold(
      key: const Key('namaste_welcome_screen'),
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _finish,
        child: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: BoxDecoration(
            gradient: AppTheme.heroGradient(theme.brightness),
          ),
          child: SafeArea(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                final opacity =
                    (_fadeIn.value * (1.0 - _fadeOut.value)).clamp(0.0, 1.0);
                return Opacity(
                  opacity: opacity,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 28),
                      child: Transform.translate(
                        offset: Offset(0, _slideY.value),
                        child: Transform.scale(
                          scale: _scale.value,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 68,
                                height: 68,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.18),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.35),
                                    width: 1.4,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.waving_hand_rounded,
                                  color: Colors.white,
                                  size: 32,
                                ),
                              ),
                              const SizedBox(height: 22),
                              Text(
                                greeting,
                                textAlign: TextAlign.center,
                                style: theme.textTheme.displayMedium?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: isMr ? 1.0 : -1.0,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                sub,
                                textAlign: TextAlign.center,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: Colors.white.withValues(alpha: 0.88),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              if (widget.dairyName.trim().isNotEmpty) ...[
                                const SizedBox(height: 18),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(50),
                                  ),
                                  child: Text(
                                    widget.dairyName.trim(),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.labelLarge?.copyWith(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
