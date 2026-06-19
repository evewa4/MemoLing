import 'package:fluent_ui/fluent_ui.dart';
import 'package:provider/provider.dart';
import '../providers/app_provider.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final theme = FluentTheme.of(context);

    return ScaffoldPage.scrollable(
      header: PageHeader(
        title: const Text('欢迎回来'),
        commandBar: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!provider.backendAvailable)
              InfoBar(
                title: const Text('后端未连接'),
                content: const Text('部分功能不可用'),
                severity: InfoBarSeverity.warning,
              ),
          ],
        ),
      ),
      children: [
        const SizedBox(height: 8),
        Wrap(
          spacing: 16,
          runSpacing: 16,
          children: [
            _ActionCard(
              icon: FluentIcons.translate,
              title: '开始练习',
              description: '翻译一段文本并获得 AI 评分',
              color: Colors.blue,
              onTap: () => provider.setCurrentPageIndex(1),
            ),
            _ActionCard(
              icon: FluentIcons.book_answers,
              title: '单词本',
              description: '查看已缓存的 ${provider.glossCacheCount} 个单词',
              color: Colors.teal,
              onTap: () => provider.setCurrentPageIndex(2),
            ),
            _ActionCard(
              icon: FluentIcons.history,
              title: '练习历史',
              description: '查看过去的练习记录',
              color: Colors.purple,
              onTap: () => provider.setCurrentPageIndex(3),
            ),
          ],
        ),
        const SizedBox(height: 32),
        Text('快速入门', style: theme.typography.subtitle?.copyWith(fontWeight: FontWeight.w600)),
        const SizedBox(height: 12),
        _StepItem(
          step: 1,
          title: '输入原文',
          description: '在练习页面的左侧面板输入或粘贴要翻译的英文文本',
        ),
        _StepItem(
          step: 2,
          title: '获取参考翻译',
          description: '点击「获取参考翻译」按钮，AI 将生成参考译文和语法分析',
        ),
        _StepItem(
          step: 3,
          title: '写出你的翻译',
          description: '在右侧面板输入你自己的翻译，然后点击「AI 评分」获取反馈',
        ),
      ],
    );
  }
}

class _ActionCard extends StatefulWidget {
  final IconData icon;
  final String title;
  final String description;
  final Color color;
  final VoidCallback onTap;

  const _ActionCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.color,
    required this.onTap,
  });

  @override
  State<_ActionCard> createState() => _ActionCardState();
}

class _ActionCardState extends State<_ActionCard> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final theme = FluentTheme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: 220,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: isDark
                ? Colors.white.withValues(alpha: _hovering ? 0.06 : 0.03)
                : widget.color.withValues(alpha: _hovering ? 0.08 : 0.04),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: widget.color.withValues(alpha: _hovering ? 0.5 : 0.2),
              width: 1.5,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: widget.color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(widget.icon, size: 20, color: widget.color),
              ),
              const SizedBox(height: 12),
              Text(
                widget.title,
                style: theme.typography.body?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              Text(
                widget.description,
                style: TextStyle(
                  fontSize: 12,
                  color: theme.resources.textFillColorSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StepItem extends StatelessWidget {
  final int step;
  final String title;
  final String description;

  const _StepItem({
    required this.step,
    required this.title,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    final theme = FluentTheme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: Colors.blue.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Center(
              child: Text(
                '$step',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.blue,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(
                  description,
                  style: TextStyle(fontSize: 13, color: theme.resources.textFillColorSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
