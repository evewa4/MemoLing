import 'package:fluent_ui/fluent_ui.dart';
import 'package:provider/provider.dart';
import '../providers/app_provider.dart';
import '../widgets/resizable_panel.dart';
import '../widgets/theme_toggle.dart';
import '../widgets/frosted_panel.dart';
import '../widgets/custom_title_bar.dart';
import '../widgets/source_panel.dart';
import '../widgets/translation_panel.dart';
import '../widgets/bottom_panel.dart';
import '../widgets/settings_dialog.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final TextEditingController _sourceController = TextEditingController();
  final TextEditingController _userTranslationController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _sourceController.text = 'The cat sits on the mat.';
  }

  @override
  void dispose() {
    _sourceController.dispose();
    _userTranslationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AppProvider>(
      builder: (context, provider, child) {
        return Container(
          color: Colors.transparent,
          child: Column(
            children: [
              CustomTitleBar(
                blurSigma: provider.blurSigma,
                frostOpacity: provider.frostOpacity,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ThemeToggleIconButton(
                      isDark: provider.themeMode == ThemeMode.dark,
                      onToggle: provider.toggleThemeMode,
                    ),
                    Tooltip(
                      message: '设置',
                      child: IconButton(
                        icon: Icon(FluentIcons.settings),
                        onPressed: () => SettingsDialog.show(context),
                      ),
                    ),
                  ],
                ),
              ),
              _buildModeSelector(provider),
              Expanded(
                child: ResizableColumn(
                  initialTopRatio: 0.7,
                  topChild: ResizableRow(
                    initialLeftRatio: 0.5,
                    leftChild: SourcePanel(
                      sourceController: _sourceController,
                      provider: provider,
                    ),
                    rightChild: TranslationPanel(
                      userTranslationController: _userTranslationController,
                      provider: provider,
                    ),
                  ),
                  bottomChild: BottomPanel(
                    provider: provider,
                    onGetTranslation: () async {
                      provider.setSourceText(_sourceController.text);
                      await provider.getReferenceTranslation();
                      await provider.parseSyntax();
                    },
                    onGetScore: () async {
                      provider.setUserTranslation(_userTranslationController.text);
                      await provider.getScore();
                    },
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildModeSelector(AppProvider provider) {
    return FrostedPanel(
      blurSigma: provider.blurSigma,
      opacity: provider.frostOpacity,
      margin: const EdgeInsets.fromLTRB(8, 4, 8, 0),
      padding: const EdgeInsets.all(12),
      borderRadius: BorderRadius.circular(12),
      child: Row(
        children: [
          Expanded(
            child: RadioGroup<DifficultyMode>(
              groupValue: provider.mode,
              onChanged: (v) { if (v != null) provider.setMode(v); },
              child: Row(
                children: DifficultyMode.values.map((mode) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: RadioButton<DifficultyMode>(
                      value: mode,
                      content: Text(_modeLabel(mode)),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          const SizedBox(width: 16),
          if (provider.mode == DifficultyMode.custom)
            Row(
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('单词提示'),
                    const SizedBox(width: 6),
                    ToggleSwitch(
                      checked: provider.showWordHint,
                      onChanged: provider.toggleWordHint,
                    ),
                  ],
                ),
                const SizedBox(width: 16),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('语法提示'),
                    const SizedBox(width: 6),
                    ToggleSwitch(
                      checked: provider.showSyntaxHint,
                      onChanged: provider.toggleSyntaxHint,
                    ),
                  ],
                ),
                const SizedBox(width: 16),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('评分详情'),
                    const SizedBox(width: 6),
                    ToggleSwitch(
                      checked: provider.showScoreDetails,
                      onChanged: provider.toggleScoreDetails,
                    ),
                  ],
                ),
              ],
            ),
        ],
      ),
    );
  }

  String _modeLabel(DifficultyMode mode) {
    switch (mode) {
      case DifficultyMode.easy: return '简单';
      case DifficultyMode.normal: return '普通';
      case DifficultyMode.hard: return '困难';
      case DifficultyMode.custom: return '自定义';
    }
  }
}
