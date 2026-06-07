import 'package:fluent_ui/fluent_ui.dart';
import '../providers/app_provider.dart';
import 'frosted_panel.dart';

class TranslationPanel extends StatelessWidget {
  final TextEditingController userTranslationController;
  final AppProvider provider;

  const TranslationPanel({
    super.key,
    required this.userTranslationController,
    required this.provider,
  });

  @override
  Widget build(BuildContext context) {
    final theme = FluentTheme.of(context);
    return FrostedPanel(
      blurSigma: provider.blurSigma,
      opacity: provider.frostOpacity,
      margin: const EdgeInsets.all(8),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Text('你的翻译', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const Spacer(),
              Tooltip(
                message: '清空',
                child: IconButton(
                  icon: Icon(FluentIcons.clear),
                  onPressed: () { userTranslationController.clear(); provider.setUserTranslation(''); },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: theme.resources.subtleFillColorSecondary,
                border: Border.all(color: theme.resources.dividerStrokeColorDefault),
                borderRadius: BorderRadius.circular(8),
              ),
              child: TextBox(
                controller: userTranslationController,
                maxLines: null,
                expands: true,
                placeholder: '请输入你的翻译...',
                padding: const EdgeInsets.all(12),
                decoration: WidgetStatePropertyAll(BoxDecoration(
                  border: Border.all(color: Colors.transparent),
                )),
                onChanged: provider.setUserTranslation,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
