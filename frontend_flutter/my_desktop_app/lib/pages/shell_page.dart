import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/material.dart' as material;
import 'package:provider/provider.dart';
import 'package:window_manager/window_manager.dart';
import '../providers/app_provider.dart';
import '../widgets/theme_toggle.dart';
import 'home_page.dart';
import 'practice_page.dart';
import 'vocabulary_page.dart';
import 'history_page.dart';
import 'settings_page.dart';

class ShellPage extends StatefulWidget {
  const ShellPage({super.key});

  @override
  State<ShellPage> createState() => _ShellPageState();
}

class _ShellPageState extends State<ShellPage> {
  @override
  void initState() {
    super.initState();
    final provider = context.read<AppProvider>();
    provider.addListener(_onProviderChanged);
  }

  void _onProviderChanged() {
    setState(() {});
  }

  @override
  void dispose() {
    final provider = context.read<AppProvider>();
    provider.removeListener(_onProviderChanged);
    super.dispose();
  }

  static const _pages = [
    HomePage(),
    PracticePage(),
    VocabularyPage(),
    HistoryPage(),
    SettingsPage(),
  ];

  Widget _buildTitleBar(BuildContext context, AppProvider provider) {
    final theme = FluentTheme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bgColor = isDark
        ? const Color(0xFF202020)
        : const Color(0xFFF3F3F3);

    return DragToMoveArea(
      child: Container(
        width: double.infinity,
        height: 40,
        color: bgColor,
        child: Row(
          children: [
            const SizedBox(width: 12),
            Icon(FluentIcons.translate, size: 14, color: theme.accentColor),
            const SizedBox(width: 8),
            Text(
              '记译 MemoLing',
              style: theme.typography.caption?.copyWith(fontWeight: FontWeight.w600),
            ),
            const Spacer(),
            ThemeToggleIconButton(
              isDark: provider.themeMode == material.ThemeMode.dark,
              onToggle: provider.toggleThemeMode,
            ),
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
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AppProvider>(
      builder: (context, provider, _) {
        final selectedIndex = provider.currentPageIndex;
        return Column(
          children: [
            _buildTitleBar(context, provider),
            Expanded(
              child: NavigationView(
                pane: NavigationPane(
                  selected: selectedIndex,
                  onChanged: (i) => provider.setCurrentPageIndex(i),
                  displayMode: PaneDisplayMode.auto,
                  items: [
                    PaneItem(icon: const Icon(FluentIcons.home), title: const Text('主页'), body: _pages[0]),
                    PaneItem(icon: const Icon(FluentIcons.translate), title: const Text('练习'), body: _pages[1]),
                    PaneItem(icon: const Icon(FluentIcons.book_answers), title: const Text('单词本'), body: _pages[2]),
                    PaneItem(icon: const Icon(FluentIcons.history), title: const Text('历史'), body: _pages[3]),
                  ],
                  footerItems: [
                    PaneItem(icon: const Icon(FluentIcons.settings), title: const Text('设置'), body: _pages[4]),
                  ],
                ),
              ),
            ),
          ],
        );
      },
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
