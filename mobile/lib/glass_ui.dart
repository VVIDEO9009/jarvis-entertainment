import 'dart:ui';

import 'package:flutter/material.dart';

/// Shared ambient background used by authenticated app surfaces.
class JarvisGlassBackdrop extends StatelessWidget {
  const JarvisGlassBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
        fit: StackFit.expand,
        children: [
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFF100D25),
                  Color(0xFF27204C),
                  Color(0xFF120F22),
                ],
              ),
            ),
          ),
          const Positioned(
            top: -110,
            right: -90,
            child: _GlowOrb(size: 290, color: Color(0xFF8C4DFF)),
          ),
          const Positioned(
            bottom: 10,
            left: -110,
            child: _GlowOrb(size: 280, color: Color(0xFFE34DAF)),
          ),
          const Positioned(
            top: 280,
            left: 70,
            child: _GlowOrb(size: 110, color: Color(0xFF4F9CFF)),
          ),
          child,
        ],
      );
}

class _GlowOrb extends StatelessWidget {
  const _GlowOrb({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: SizedBox(
          width: size,
          height: size,
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: .30),
                  blurRadius: 88,
                  spreadRadius: 18,
                ),
              ],
            ),
          ),
        ),
      );
}

/// Reusable blurred panel for profile, casting, portfolio, and chat surfaces.
class JarvisGlassCard extends StatelessWidget {
  const JarvisGlassCard({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.margin = const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
    this.borderRadius,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final BorderRadiusGeometry? borderRadius;

  @override
  Widget build(BuildContext context) => Padding(
        padding: margin,
        child: ClipRRect(
          borderRadius: borderRadius ?? BorderRadius.circular(18),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
            child: Container(
              padding: padding,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .085),
                borderRadius: borderRadius ?? BorderRadius.circular(18),
                border: Border.all(color: Colors.white.withValues(alpha: .20)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: .16),
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: child,
            ),
          ),
        ),
      );
}
