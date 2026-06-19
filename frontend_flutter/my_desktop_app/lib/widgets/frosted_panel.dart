import 'package:fluent_ui/fluent_ui.dart';

/// Simple panel container with solid background (no blur/acrylic).
class FrostedPanel extends StatelessWidget {
  final Widget child;
  final double blurSigma; // ignored, kept for API compat
  final double opacity;   // ignored, kept for API compat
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
    final bgColor = isDark
        ? const Color(0xFF2C2C2C)
        : const Color(0xFFFAFAFA);
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.06)
        : Colors.black.withValues(alpha: 0.08);
    final radius = borderRadius ?? BorderRadius.circular(8);

    return Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: radius,
        border: border ?? Border.all(color: borderColor),
      ),
      child: child,
    );
  }
}
