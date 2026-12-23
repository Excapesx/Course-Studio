import 'dart:ui';

import 'package:flutter/material.dart';

/// 液态玻璃设计系统（极光 Aurora 主题）
class GlassColors {
  static const ink = Color(0xFF101426);
  static const muted = Color(0x99101426);
  static const faint = Color(0x5C101426);
  static const accent = Color(0xFF5B6CFF);
  static const accent2 = Color(0xFFA855F7);
  static const gradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF5B6CFF), Color(0xFF8B5CF6), Color(0xFFC084FC)],
  );
  static const screenGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFF8FAFF), Color(0xFFFBF8FF), Color(0xFFFFFAFC), Color(0xFFF7FDFF)],
    stops: [0.0, 0.38, 0.72, 1.0],
  );
}

/// 全局极光背景：奶白底 + 柔和模糊光斑
class AuroraBackground extends StatelessWidget {
  final Widget? child;

  const AuroraBackground({super.key, this.child});

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        // 背景用径向渐变模拟柔焦光斑，避免大尺寸 ImageFilter 带来的 GPU 开销
        const RepaintBoundary(
          child: IgnorePointer(
            child: Stack(
              fit: StackFit.expand,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(gradient: GlassColors.screenGradient),
                ),
                _AuroraBlob(
                  alignment: Alignment(1.02, -0.86),
                  size: 500,
                  color: Color(0xFF6B7CFF),
                  opacity: 0.92,
                ),
                _AuroraBlob(
                  alignment: Alignment(-1.08, -0.02),
                  size: 470,
                  color: Color(0xFFFF74C6),
                  opacity: 0.82,
                ),
                _AuroraBlob(
                  alignment: Alignment(1.12, 0.88),
                  size: 500,
                  color: Color(0xFFFFB04A),
                  opacity: 0.78,
                ),
                _AuroraBlob(
                  alignment: Alignment(-1.04, 0.9),
                  size: 480,
                  color: Color(0xFF4FE3D8),
                  opacity: 0.85,
                ),
                _AuroraBlob(
                  alignment: Alignment(-0.15, 0.18),
                  size: 300,
                  color: Color(0xFF9B5CFF),
                  opacity: 0.5,
                ),
              ],
            ),
          ),
        ),
        Positioned.fill(child: child ?? const SizedBox.shrink()),
      ],
    );
  }
}

class _AuroraBlob extends StatelessWidget {
  final Alignment alignment;
  final double size;
  final Color color;
  final double opacity;

  const _AuroraBlob({
    required this.alignment,
    required this.size,
    required this.color,
    required this.opacity,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: alignment,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            stops: const [0.0, 0.5, 1.0],
            colors: [
              color.withValues(alpha: opacity),
              color.withValues(alpha: opacity * 0.5),
              color.withValues(alpha: 0.0),
            ],
          ),
        ),
      ),
    );
  }
}

/// 液态玻璃容器：背景模糊 + 饱和度增强 + 半透明渐变 + 亮边高光
class GlassPanel extends StatelessWidget {
  final Widget child;
  final double radius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final bool strong;
  final double blur;
  final double opacity;
  final Color? tint;
  final bool showShadow;

  const GlassPanel({
    super.key,
    required this.child,
    this.radius = 26,
    this.padding,
    this.margin,
    this.strong = false,
    this.blur = 0,
    this.opacity = 0.0,
    this.tint,
    this.showShadow = true,
  });

  static const _saturation = ColorFilter.matrix(<double>[
    1.9, 0, 0, 0, 0,
    0, 1.9, 0, 0, 0,
    0, 0, 1.9, 0, 0,
    0, 0, 0, 1, 0,
  ]);

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(radius);
    final fill = tint ?? Colors.white;
    final alpha = opacity > 0 ? opacity : (strong ? 0.18 : 0.085);

    Widget surface = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            fill.withValues(alpha: alpha + 0.09),
            fill.withValues(alpha: alpha * 0.55),
            fill.withValues(alpha: alpha + 0.05),
          ],
          stops: const [0.0, 0.46, 1.0],
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.86),
          width: 1.15,
        ),
      ),
      child: Stack(
        children: [
          // 左上镜面高光弧 + 右下折射柔光
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: borderRadius,
                  gradient: RadialGradient(
                    center: const Alignment(-0.75, -1.1),
                    radius: 1.15,
                    colors: [
                      Colors.white.withValues(alpha: 0.58),
                      Colors.white.withValues(alpha: 0.0),
                    ],
                    stops: const [0.0, 0.55],
                  ),
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: borderRadius,
                  gradient: RadialGradient(
                    center: const Alignment(1.05, 1.15),
                    radius: 0.8,
                    colors: [
                      Colors.white.withValues(alpha: 0.26),
                      Colors.white.withValues(alpha: 0.0),
                    ],
                    stops: const [0.0, 0.6],
                  ),
                ),
              ),
            ),
          ),
          Padding(padding: padding ?? EdgeInsets.zero, child: child),
        ],
      ),
    );

    // lens 模式（blur > 0）：一次背景模糊 + 饱和度增强；普通卡片不加滤镜以保流畅
    if (blur > 0) {
      surface = ClipRRect(
        borderRadius: borderRadius,
        child: BackdropFilter(
          filter: ImageFilter.compose(
            outer: _saturation,
            inner: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          ),
          child: surface,
        ),
      );
    } else {
      surface = ClipRRect(borderRadius: borderRadius, child: surface);
    }

    final panel = surface;

    return Container(
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: showShadow
            ? [
                BoxShadow(
                  color: const Color(0xFF3C48A0).withValues(alpha: 0.15),
                  blurRadius: 28,
                  offset: const Offset(0, 14),
                  spreadRadius: -6,
                ),
              ]
            : null,
      ),
      child: panel,
    );
  }
}

/// 圆角图标玻璃按钮
class GlassIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final double size;
  final Color? iconColor;
  final String? tooltip;

  const GlassIconButton({
    super.key,
    required this.icon,
    this.onTap,
    this.size = 42,
    this.iconColor,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final button = SizedBox(
      width: size,
      height: size,
      child: GlassPanel(
        radius: size / 2,
        blur: 24,
        showShadow: true,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(size / 2),
            onTap: onTap,
            child: Icon(icon, size: size * 0.46, color: iconColor ?? GlassColors.ink),
          ),
        ),
      ),
    );
    if (tooltip == null) return button;
    return Tooltip(message: tooltip!, child: button);
  }
}

/// 渐变液态主按钮
class GlassPrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final double height;

  const GlassPrimaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.height = 52,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final radius = BorderRadius.circular(22);
    return Opacity(
      opacity: enabled ? 1 : 0.55,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          borderRadius: radius,
          gradient: GlassColors.gradient,
          boxShadow: [
            BoxShadow(
              color: GlassColors.accent.withValues(alpha: 0.36),
              blurRadius: 26,
              offset: const Offset(0, 14),
              spreadRadius: -4,
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: Center(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 18, color: Colors.white),
                    const SizedBox(width: 8),
                  ],
                  Text(
                    label,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.2,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 次级玻璃按钮
class GlassSecondaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final double height;

  const GlassSecondaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.height = 52,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(22);
    return SizedBox(
      height: height,
      child: GlassPanel(
        radius: 22,
        strong: true,
        blur: 24,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: radius,
            onTap: onPressed,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 17, color: GlassColors.ink),
                    const SizedBox(width: 7),
                  ],
                  Text(
                    label,
                    style: const TextStyle(
                      color: GlassColors.ink,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 悬浮玻璃 Dock（底部导航）
class GlassDock extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<GlassDockItem> items;

  const GlassDock({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(22, 0, 22, 14),
      child: GlassPanel(
        radius: 34,
        blur: 22,
        opacity: 0.22,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Row(
          children: List.generate(items.length, (index) {
            final item = items[index];
            final active = index == currentIndex;
            return Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onTap(index),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOut,
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(26),
                    gradient: active
                        ? LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Colors.white.withValues(alpha: 0.72),
                              Colors.white.withValues(alpha: 0.34),
                            ],
                          )
                        : null,
                    border: active
                        ? Border.all(color: Colors.white.withValues(alpha: 0.85), width: 1)
                        : null,
                    boxShadow: active
                        ? [
                            BoxShadow(
                              color: const Color(0xFF3C48A0).withValues(alpha: 0.22),
                              blurRadius: 14,
                              offset: const Offset(0, 7),
                              spreadRadius: -4,
                            ),
                          ]
                        : null,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        item.icon,
                        size: 22,
                        color: active ? GlassColors.accent : GlassColors.faint,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        item.label,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: active ? GlassColors.accent : GlassColors.faint,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}

class GlassDockItem {
  final IconData icon;
  final String label;

  const GlassDockItem({required this.icon, required this.label});
}
