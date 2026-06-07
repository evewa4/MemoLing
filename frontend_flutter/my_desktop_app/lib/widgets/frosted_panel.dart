import 'dart:ui';
import 'package:fluent_ui/fluent_ui.dart';

/// Frosted glass panel: native acrylic provides desktop blur,
/// this widget adds semi-transparent tint for readability
class FrostedPanel extends StatelessWidget {
  final Widget child;
  final double blurSigma;
  final double opacity;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final BorderRadius? borderRadius;
  final Border? border;

  const FrostedPanel({
    super.key,
    required this.child,
    this.blurSigma = 10,
    this.opacity = 0.6,
    this.padding,
    this.margin,
    this.borderRadius,
    this.border,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = FluentTheme.of(context).brightness == Brightness.dark;
    // Light tint for readability - native acrylic already blurs the desktop
    final bgColor = isDark
        ? Colors.black.withValues(alpha: opacity * 0.35)
        : Colors.white.withValues(alpha: opacity * 0.6);
    final radius = borderRadius ?? BorderRadius.circular(8);

    return Container(
      margin: margin,
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: radius,
              border: border ?? Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.06)
                    : Colors.black.withValues(alpha: 0.08),
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
