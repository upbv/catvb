import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../core/palette.dart';

/// A blurred, translucent surface used for the chrome layers.
///
/// Flutter renders this with a backdrop filter, so whatever sits behind it
/// shows through as a soft blur, the way macOS sidebars look.
class FrostedSurface extends StatelessWidget {
  const FrostedSurface({
    super.key,
    required this.child,
    this.blur = 22,
    this.tint,
    this.opacity = 0.72,
    this.borderColor,
    this.borderRadius = BorderRadius.zero,
    this.enabled = true,
  });

  final Widget child;
  final double blur;
  final Color? tint;
  final double opacity;
  final Color? borderColor;
  final BorderRadius borderRadius;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final base = tint ?? (isDark ? Palette.darkSurface : Palette.surface);

    final content = DecoratedBox(
      decoration: BoxDecoration(
        color: base.withValues(alpha: enabled ? opacity : 1),
        borderRadius: borderRadius,
        border: borderColor == null
            ? null
            : Border.all(color: borderColor!, width: 1),
      ),
      child: child,
    );

    if (!enabled) return content;

    return ClipRRect(
      borderRadius: borderRadius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: content,
      ),
    );
  }
}

/// A soft radial wash that gives the canvas some depth, like the macOS
/// Sonoma background gradients.
class AmbientBackground extends StatelessWidget {
  const AmbientBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Stack(
      children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(-0.7, -0.9),
                radius: 1.4,
                colors: isDark
                    ? [
                        const Color(0xFF26301F).withValues(alpha: 0.85),
                        Palette.darkCanvas,
                      ]
                    : [
                        const Color(0xFFE4E9DA).withValues(alpha: 0.9),
                        Palette.canvas,
                      ],
              ),
            ),
          ),
        ),
        Positioned(
          right: -140,
          bottom: -180,
          child: Container(
            width: 460,
            height: 460,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: isDark
                    ? [
                        const Color(0xFF2E3A26).withValues(alpha: 0.55),
                        Colors.transparent,
                      ]
                    : [
                        const Color(0xFFEDE3D2).withValues(alpha: 0.75),
                        Colors.transparent,
                      ],
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}
