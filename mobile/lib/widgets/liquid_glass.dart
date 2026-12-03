import 'dart:ui';
import 'package:flutter/material.dart';
import '../theme/whis_theme.dart';

class LiquidGlassCard extends StatelessWidget {
  final Widget child;
  final WhisPalette palette;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double radius;
  final double blurSigma;
  final VoidCallback? onTap;

  const LiquidGlassCard({
    super.key,
    required this.child,
    required this.palette,
    this.padding,
    this.margin,
    this.radius = 20,
    this.blurSigma = 22,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isLight = palette.brightness == Brightness.light;
    final body = Container(
      margin: margin,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isLight
              ? [
                  Colors.white.withValues(alpha: 0.78),
                  Colors.white.withValues(alpha: 0.56),
                ]
              : [
                  Colors.white.withValues(alpha: 0.11),
                  Colors.white.withValues(alpha: 0.04),
                ],
        ),
        border: Border.all(
          color: isLight
              ? Colors.white.withValues(alpha: 0.85)
              : Colors.white.withValues(alpha: 0.18),
          width: 0.9,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isLight ? 0.08 : 0.32),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
        child: padding != null ? Padding(padding: padding!, child: child) : child,
      ),
    );

    if (onTap == null) return body;
    return GestureDetector(onTap: onTap, child: body);
  }
}

class LiquidGlassIconButton extends StatelessWidget {
  final IconData icon;
  final Color? iconColor;
  final double size;
  final double iconSize;
  final WhisPalette palette;
  final String? tooltip;
  final VoidCallback onPressed;

  const LiquidGlassIconButton({
    super.key,
    required this.icon,
    required this.palette,
    required this.onPressed,
    this.iconColor,
    this.size = 42,
    this.iconSize = 22,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final isLight = palette.brightness == Brightness.light;
    final btn = GestureDetector(
      onTap: onPressed,
      child: Container(
        width: size,
        height: size,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isLight
                ? [
                    Colors.white.withValues(alpha: 0.82),
                    Colors.white.withValues(alpha: 0.55),
                  ]
                : [
                    Colors.white.withValues(alpha: 0.16),
                    Colors.white.withValues(alpha: 0.06),
                  ],
          ),
          border: Border.all(
            color: isLight
                ? Colors.black.withValues(alpha: 0.08)
                : Colors.white.withValues(alpha: 0.20),
            width: 0.8,
          ),
        ),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Icon(
            icon,
            size: iconSize,
            color: iconColor ?? palette.foreground,
          ),
        ),
      ),
    );
    if (tooltip == null) return btn;
    return Tooltip(message: tooltip!, child: btn);
  }
}
