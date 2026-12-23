import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';

import 'glass.dart';

/// 液态玻璃风格轻提示：悬浮胶囊 + 模糊 + 图标，替代原生 SnackBar
class GlassToast {
  static OverlayEntry? _current;
  static Timer? _timer;

  static void show(
    BuildContext context,
    String message, {
    IconData? icon,
    bool error = false,
    Duration duration = const Duration(milliseconds: 1900),
  }) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    _timer?.cancel();
    _current?.remove();
    _current = null;

    final entry = OverlayEntry(
      builder: (ctx) => _GlassToastWidget(
        message: message,
        icon: icon ?? (error ? Icons.error_rounded : Icons.check_circle_rounded),
        error: error,
      ),
    );
    _current = entry;
    overlay.insert(entry);

    _timer = Timer(duration, () {
      entry.remove();
      if (_current == entry) {
        _current = null;
      }
    });
  }
}

class _GlassToastWidget extends StatefulWidget {
  final String message;
  final IconData icon;
  final bool error;

  const _GlassToastWidget({
    required this.message,
    required this.icon,
    required this.error,
  });

  @override
  State<_GlassToastWidget> createState() => _GlassToastWidgetState();
}

class _GlassToastWidgetState extends State<_GlassToastWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    )..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final accent = widget.error ? const Color(0xFFEF4444) : const Color(0xFF10B981);
    return Positioned(
      top: media.padding.top + 14,
      left: 22,
      right: 22,
      child: IgnorePointer(
        child: Center(
          child: FadeTransition(
            opacity: _controller,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, -0.45),
                end: Offset.zero,
              ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic)),
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.92, end: 1.0).animate(
                  CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(26),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(26),
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Colors.white.withValues(alpha: 0.88),
                            Colors.white.withValues(alpha: 0.72),
                          ],
                        ),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.95), width: 1),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF3C48A0).withValues(alpha: 0.22),
                            blurRadius: 26,
                            offset: const Offset(0, 12),
                            spreadRadius: -6,
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: accent.withValues(alpha: 0.16),
                            ),
                            child: Icon(widget.icon, size: 15, color: accent),
                          ),
                          const SizedBox(width: 9),
                          Flexible(
                            child: Text(
                              widget.message,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: GlassColors.ink,
                                height: 1.3,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
