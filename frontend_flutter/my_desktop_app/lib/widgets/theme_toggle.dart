import 'dart:math';
import 'package:fluent_ui/fluent_ui.dart';

class ThemeToggleIconButton extends StatefulWidget {
  final VoidCallback onToggle;
  final bool isDark;

  const ThemeToggleIconButton({super.key, required this.onToggle, required this.isDark});

  @override
  State<ThemeToggleIconButton> createState() => _ThemeToggleIconButtonState();
}

class _ThemeToggleIconButtonState extends State<ThemeToggleIconButton>
    with TickerProviderStateMixin {
  bool _animating = false;

  void _animateToggle() {
    if (_animating) return;
    _animating = true;

    final box = context.findRenderObject() as RenderBox;
    final offset = box.localToGlobal(Offset.zero);
    final center = Offset(
      offset.dx + box.size.width / 2,
      offset.dy + box.size.height / 2,
    );

    final screenSize = MediaQuery.of(context).size;
    final maxRadius = _calculateMaxRadius(center, screenSize);

    final oldIsDark = widget.isDark;
    final oldOverlayColor = oldIsDark
        ? const Color(0xFF1C1B1F)
        : const Color(0xFFFDFBFF);

    // Switch theme immediately
    widget.onToggle();

    // Overlay the OLD theme color with an INVERTED clip
    final overlay = Overlay.of(context);
    final controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );

    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) {
        return Semantics(
          excludeSemantics: true,
          child: AnimatedBuilder(
            animation: controller,
            builder: (context, child) {
              return ClipPath(
                clipper: _InvertedCircularClipper(
                  center: center,
                  radius: controller.value * maxRadius,
                ),
                child: child!,
              );
            },
            child: Container(
              width: screenSize.width,
              height: screenSize.height,
              color: oldOverlayColor,
            ),
          ),
        );
      },
    );

    overlay.insert(entry);

    controller.forward().then((_) {
      entry.remove();
      controller.dispose();
      _animating = false;
    });
  }

  double _calculateMaxRadius(Offset center, Size screenSize) {
    final dx = [center.dx, screenSize.width - center.dx].reduce(max);
    final dy = [center.dy, screenSize.height - center.dy].reduce(max);
    return sqrt(dx * dx + dy * dy);
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: Icon(widget.isDark ? FluentIcons.sunny : FluentIcons.clear_night),
      onPressed: _animateToggle,
    );
  }
}

/// Clips everything OUTSIDE the circle (inverted clip)
class _InvertedCircularClipper extends CustomClipper<Path> {
  final Offset center;
  final double radius;

  _InvertedCircularClipper({required this.center, required this.radius});

  @override
  Path getClip(Size size) {
    final fullRect = Path()..addRect(Rect.fromLTWH(0, 0, size.width, size.height));
    final circle = Path()..addOval(Rect.fromCircle(center: center, radius: radius));
    return Path.combine(PathOperation.difference, fullRect, circle);
  }

  @override
  bool shouldReclip(_InvertedCircularClipper oldClipper) {
    return oldClipper.radius != radius;
  }
}
