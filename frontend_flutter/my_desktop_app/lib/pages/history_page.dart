import 'package:fluent_ui/fluent_ui.dart';

class HistoryPage extends StatelessWidget {
  const HistoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = FluentTheme.of(context);

    return ScaffoldPage.scrollable(
      header: const PageHeader(title: Text('练习历史')),
      children: [
        Center(
          child: Padding(
            padding: const EdgeInsets.only(top: 80),
            child: Column(
              children: [
                Icon(FluentIcons.history, size: 48, color: theme.resources.textFillColorSecondary),
                const SizedBox(height: 16),
                Text(
                  '暂无练习记录',
                  style: TextStyle(color: theme.resources.textFillColorSecondary, fontSize: 16),
                ),
                const SizedBox(height: 8),
                Text(
                  '完成翻译练习后，记录会出现在这里',
                  style: TextStyle(fontSize: 12, color: theme.resources.textFillColorTertiary),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
