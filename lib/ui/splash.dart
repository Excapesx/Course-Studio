import 'package:flutter/material.dart';

import 'glass.dart';

/// 应用启动动画：Logo 缩放淡入 + 品牌文字上滑 + 开发者署名
class AppSplash extends StatefulWidget {
  const AppSplash({super.key});

  @override
  State<AppSplash> createState() => _AppSplashState();
}

class _AppSplashState extends State<AppSplash> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Animation<double> _interval(double begin, double end, {Curve curve = Curves.easeOutCubic}) {
    return CurvedAnimation(
      parent: _controller,
      curve: Interval(begin, end, curve: curve),
    );
  }

  @override
  Widget build(BuildContext context) {
    final logoScale = _interval(0.0, 0.55, curve: Curves.easeOutBack);
    final logoFade = _interval(0.0, 0.4);
    final titleFade = _interval(0.25, 0.7);
    final titleSlide = _interval(0.25, 0.7);
    final creditFade = _interval(0.55, 1.0);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ScaleTransition(
              scale: Tween<double>(begin: 0.72, end: 1.0).animate(logoScale),
              child: FadeTransition(
                opacity: logoFade,
                child: Container(
                  width: 112,
                  height: 112,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(32),
                    color: Colors.white.withValues(alpha: 0.55),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.9), width: 1.2),
                    boxShadow: [
                      BoxShadow(
                        color: GlassColors.accent.withValues(alpha: 0.28),
                        blurRadius: 36,
                        offset: const Offset(0, 16),
                        spreadRadius: -4,
                      ),
                    ],
                  ),
                  padding: const EdgeInsets.all(8),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(26),
                    child: Image.asset(
                      'images/logo.png',
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 28),
            FadeTransition(
              opacity: titleFade,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.35),
                  end: Offset.zero,
                ).animate(titleSlide),
                child: const Column(
                  children: [
                    Text(
                      'Course Studio',
                      style: TextStyle(
                        fontSize: 27,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.4,
                        color: GlassColors.ink,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      '课 程 助 手',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 3,
                        color: GlassColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 40),
            FadeTransition(
              opacity: creditFade,
              child: GlassPanel(
                radius: 22,
                blur: 0,
                opacity: 0.32,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 18,
                      height: 18,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: GlassColors.gradient,
                      ),
                      child: const Icon(Icons.auto_awesome_rounded, size: 11, color: Colors.white),
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'Designed & Developed by Excapesx',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.4,
                        color: GlassColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
