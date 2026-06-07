import 'dart:ui';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:window_manager/window_manager.dart';

class CustomTitleBar extends StatelessWidget {
  final Widget? trailing;
  final double blurSigma;
  final double frostOpacity;

  const CustomTitleBar({
    super.key,
    this.trailing,
    this.blurSigma = 15,
    this.frostOpacity = 0.7,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = FluentTheme.of(context).brightness == Brightness.dark;
    final bgColor = isDark
        ? Colors.black.withValues(alpha: frostOpacity * 0.25)
        : Colors.white.withValues(alpha: frostOpacity * 0.5);

    return GestureDetector(
      onDoubleTap: () async {
        if (await windowManager.isMaximized()) {
          await windowManager.unmaximize();
        } else {
          await windowManager.maximize();
        }
      },
      onPanStart: (_) async {
        if (await windowManager.isMaximized()) {
          await windowManager.unmaximize();
        }
        await windowManager.startDragging();
      },
      child: ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
          child: Container(
            height: 40,
            padding: const EdgeInsets.only(left: 16),
            decoration: BoxDecoration(
              color: bgColor,
              border: Border(
                bottom: BorderSide(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.06)
                      : Colors.black.withValues(alpha: 0.08),
                ),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  FluentIcons.translate,
                  size: 14,
                  color: FluentTheme.of(context).accentColor,
                ),
                const SizedBox(width: 8),
                Text(
                  '记译 MemoLing',
                  style: FluentTheme.of(context).typography.caption?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                if (trailing != null) trailing!,
                _WindowButton(
                  icon: FluentIcons.remove,
                  tooltip: '最小化',
                  onPressed: () => windowManager.minimize(),
                ),
                _WindowButton(
                  icon: FluentIcons.checkbox_composite,
                  iconSize: 12,
                  tooltip: '最大化',
                  onPressed: () async {
                    if (await windowManager.isMaximized()) {
                      await windowManager.unmaximize();
                    } else {
                      await windowManager.maximize();
                    }
                  },
                ),
                _WindowButton(
                  icon: FluentIcons.chrome_close,
                  tooltip: '关闭',
                  onPressed: () => windowManager.close(),
                  isClose: true,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WindowButton extends StatefulWidget {
  final IconData icon;
  final double iconSize;
  final String tooltip;
  final VoidCallback onPressed;
  final bool isClose;

  const _WindowButton({
    required this.icon,
    this.iconSize = 14,
    required this.tooltip,
    required this.onPressed,
    this.isClose = false,
  });

  @override
  State<_WindowButton> createState() => _WindowButtonState();
}

class _WindowButtonState extends State<_WindowButton> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final isDark = FluentTheme.of(context).brightness == Brightness.dark;
    Color bgColor;
    if (widget.isClose) {
      bgColor = _hovering ? Colors.red : Colors.transparent;
    } else {
      bgColor = _hovering
          ? (isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.04))
          : Colors.transparent;
    }
    Color iconColor = widget.isClose && _hovering
        ? Colors.white
        : (isDark ? Colors.white.withValues(alpha: 0.7) : Colors.black.withValues(alpha: 0.6));

    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovering = true),
        onExit: (_) => setState(() => _hovering = false),
        child: GestureDetector(
          onTap: widget.onPressed,
          child: Container(
            width: 46,
            height: 40,
            color: bgColor,
            child: Icon(widget.icon, size: widget.iconSize, color: iconColor),
          ),
        ),
      ),
    );
  }
}
