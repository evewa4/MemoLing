import 'dart:ui';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../providers/app_provider.dart';
import '../models/gloss.dart';
import '../models/grammar_styles.dart';
import '../services/api_service.dart';
import '../widgets/resizable_panel.dart';
import '../widgets/theme_toggle.dart';
import '../widgets/frosted_panel.dart';
import '../widgets/custom_title_bar.dart';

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
                        onPressed: () => _showSettingsDialog(context),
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
                    leftChild: _buildSourcePanel(provider),
                    rightChild: _buildTranslationPanel(provider),
                  ),
                  bottomChild: _buildBottomPanel(provider),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSourcePanel(AppProvider provider) {
    final theme = FluentTheme.of(context);
    return FrostedPanel(
      blurSigma: provider.blurSigma,
      opacity: provider.frostOpacity,
      margin: const EdgeInsets.all(8),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header
          Row(
            children: [
              const Text('原文', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const Spacer(),
              Tooltip(
                message: '粘贴',
                child: IconButton(
                  icon: Icon(FluentIcons.paste),
                  onPressed: () async {
                    final data = await Clipboard.getData(Clipboard.kTextPlain);
                    if (data?.text != null) {
                      _sourceController.text = data!.text!;
                      provider.setSourceText(data.text!);
                    }
                  },
                ),
              ),
              Tooltip(
                message: '清空',
                child: IconButton(
                  icon: Icon(FluentIcons.clear),
                  onPressed: () { _sourceController.clear(); provider.setSourceText(''); },
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // Always-editable text box
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: theme.resources.subtleFillColorSecondary,
                border: Border.all(color: theme.resources.dividerStrokeColorDefault),
                borderRadius: BorderRadius.circular(8),
              ),
              child: TextBox(
                controller: _sourceController,
                maxLines: null,
                expands: true,
                placeholder: '请输入或粘贴要翻译的文本...',
                padding: const EdgeInsets.all(12),
                decoration: WidgetStatePropertyAll(BoxDecoration(
                  border: Border.all(color: Colors.transparent),
                )),
                onChanged: provider.setSourceText,
              ),
            ),
          ),
          // Interactive hints area below the text field - fixed height
          if (provider.sourceText.isNotEmpty && (provider.shouldShowWordHint || provider.shouldShowSyntaxHint))
            Container(
              height: 160,
              margin: const EdgeInsets.only(top: 8),
              child: _buildHintsArea(provider),
            ),
        ],
      ),
    );
  }

  Widget _buildHintsArea(AppProvider provider) {
    // Normal mode: grammar highlighting
    if (provider.shouldShowSyntaxHint && provider.syntaxParse != null) {
      return _buildGrammarHints(provider);
    }
    // Easy mode: word tooltips
    if (provider.shouldShowWordHint) {
      return _buildWordHints(provider);
    }
    // Hard mode / no hints: empty
    return const SizedBox.shrink();
  }

  // Word meaning hints (easy mode)
  Widget _buildWordHints(AppProvider provider) {
    final theme = FluentTheme.of(context);
    final words = provider.sourceText.split(RegExp(r'(\s+)'));
    return Container(
      decoration: BoxDecoration(
        color: theme.resources.subtleFillColorTertiary,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: theme.resources.dividerStrokeColorDefault),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(FluentIcons.dictionary, size: 14, color: Colors.blue),
              const SizedBox(width: 6),
              Text('单词释义（悬停查看）', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.blue)),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: SingleChildScrollView(
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: words.map((word) {
                  if (word.trim().isEmpty) {
                    return Text(word, style: const TextStyle(fontSize: 14));
                  }
                  final cleanWord = word.replaceAll(RegExp(r'[^\w\s]'), '');
                  return _WordTooltipWrapper(
                    word: cleanWord,
                    displayText: word,
                    provider: provider,
                  );
                }).toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Grammar hints (normal mode)
  Widget _buildGrammarHints(AppProvider provider) {
    final theme = FluentTheme.of(context);
    final words = provider.sourceText.split(RegExp(r'(\s+)'));
    final tokens = provider.syntaxParse!.tokens;

    final wordTokenMap = <int, dynamic>{};
    for (int i = 0; i < words.length && i < tokens.length; i++) {
      wordTokenMap[i] = tokens[i];
    }

    // Collect used roles for legend
    final usedRoles = <String>{};
    for (final token in tokens) {
      usedRoles.add(token.role);
    }

    return Container(
      decoration: BoxDecoration(
        color: theme.resources.subtleFillColorTertiary,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: theme.resources.dividerStrokeColorDefault),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Legend row
          Row(
            children: [
              Icon(FluentIcons.branch_fork, size: 14, color: Colors.purple),
              const SizedBox(width: 6),
              Text('语法分析', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.purple)),
              const Spacer(),
              ...usedRoles.map((role) => Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: GrammarStyles.getBackground(role),
                        border: Border.all(color: GrammarStyles.getUnderline(role), width: 1.5),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 3),
                    Text(
                      GrammarStyles.getLabel(role),
                      style: TextStyle(fontSize: 10, color: GrammarStyles.getUnderline(role), fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              )),
            ],
          ),
          const SizedBox(height: 8),
          // Grammar-highlighted words
          Expanded(
            child: SingleChildScrollView(
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: words.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final word = entry.value;
                  if (word.trim().isEmpty) {
                    return Text(word, style: const TextStyle(fontSize: 14, height: 2.0));
                  }
                  final token = wordTokenMap[idx];
                  final role = token?.role ?? 'unknown';
                  return _GrammarWordWidget(text: word, role: role);
                }).toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTranslationPanel(AppProvider provider) {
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
                  onPressed: () { _userTranslationController.clear(); provider.setUserTranslation(''); },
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
                controller: _userTranslationController,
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

  Widget _buildBottomPanel(AppProvider provider) {
    final theme = FluentTheme.of(context);
    return FrostedPanel(
      blurSigma: provider.blurSigma,
      opacity: provider.frostOpacity,
      margin: const EdgeInsets.all(8),
      padding: const EdgeInsets.all(16),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Button(
                    onPressed: provider.isLoading ? null : () async {
                      provider.setSourceText(_sourceController.text);
                      await provider.getReferenceTranslation();
                      await provider.parseSyntax();
                    },
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(FluentIcons.translate),
                        const SizedBox(width: 8),
                        const Text('获取参考翻译'),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: provider.isLoading ? null : () async {
                      provider.setUserTranslation(_userTranslationController.text);
                      await provider.getScore();
                    },
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(FluentIcons.medal),
                        const SizedBox(width: 8),
                        const Text('AI 评分'),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            if (provider.referenceTranslation.isNotEmpty || provider.hasScore) ...[
              const SizedBox(height: 8),
              _buildModeIndicator(provider),
            ],
            if (provider.referenceTranslation.isNotEmpty) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.resources.subtleFillColorSecondary,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: theme.resources.dividerStrokeColorDefault),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('参考翻译', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: theme.resources.textFillColorSecondary)),
                    const SizedBox(height: 8),
                    Text(provider.referenceTranslation, style: const TextStyle(fontSize: 16)),
                  ],
                ),
              ),
            ],
            if (provider.hasScore) ...[
              const SizedBox(height: 16),
              _buildScoreDisplay(provider),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildScoreDisplay(AppProvider provider) {
    final theme = FluentTheme.of(context);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 500),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.resources.cardBackgroundFillColorDefault,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: theme.resources.dividerStrokeColorDefault),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('评分', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: theme.resources.textFillColorSecondary)),
              const Spacer(),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.0, end: provider.score),
                duration: const Duration(milliseconds: 800),
                builder: (context, value, child) {
                  return Text(
                    (value * 100).toStringAsFixed(0),
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                      color: value >= 0.8 ? Colors.green : (value >= 0.6 ? Colors.orange : Colors.red),
                    ),
                  );
                },
              ),
              Text(' 分', style: TextStyle(fontSize: 16, color: theme.resources.textFillColorSecondary)),
            ],
          ),
          if (provider.shouldShowScoreDetails && provider.scoreDetails.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: theme.resources.subtleFillColorTertiary, borderRadius: BorderRadius.circular(8)),
              child: Text(provider.scoreDetails, style: const TextStyle(fontSize: 14)),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildModeIndicator(AppProvider provider) {
    final mode = provider.lastMode;
    final modeLabel = switch (mode) {
      'ai' => 'AI',
      'offline' => '离线',
      'fallback' => '回退',
      _ => mode,
    };
    final modeColor = switch (mode) {
      'ai' => Colors.green,
      'offline' => Colors.blue,
      'fallback' => Colors.orange,
      _ => Colors.grey,
    };

    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: modeColor.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: modeColor.withValues(alpha: 0.3)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(FluentIcons.circle_fill, size: 8, color: modeColor),
            const SizedBox(width: 6),
            Text(
              '模式: $modeLabel',
              style: TextStyle(fontSize: 12, color: modeColor, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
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

  void _showSettingsDialog(BuildContext context) {
    final provider = context.read<AppProvider>();
    final deepseekKeyCtrl = TextEditingController(text: provider.deepseekApiKey);
    final deepseekUrlCtrl = TextEditingController(text: provider.deepseekBaseUrl);
    final qwenKeyCtrl = TextEditingController(text: provider.qwenApiKey);
    final qwenUrlCtrl = TextEditingController(text: provider.qwenBaseUrl);
    final openaiKeyCtrl = TextEditingController(text: provider.openaiApiKey);
    final openaiUrlCtrl = TextEditingController(text: provider.openaiBaseUrl);
    final customKeyCtrl = TextEditingController(text: provider.customApiKey);
    final customUrlCtrl = TextEditingController(text: provider.customBaseUrl);
    final customModelCtrl = TextEditingController(text: provider.customModel);

    String? testResult;
    bool testing = false;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
              child: ContentDialog(
                title: const Text('设置'),
                constraints: const BoxConstraints(maxWidth: 520),
                content: SizedBox(
                  width: 500,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // 毛玻璃效果调节（实时预览）
                        Consumer<AppProvider>(
                          builder: (context, p, _) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text('毛玻璃效果', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: FluentTheme.of(context).accentColor)),
                                    const Spacer(),
                                    ToggleSwitch(
                                      checked: p.frostEnabled,
                                      onChanged: p.setFrostEnabled,
                                    ),
                                  ],
                                ),
                                if (p.frostEnabled) ...[
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      const Text('模糊强度'),
                                      Expanded(
                                        child: Slider(
                                          value: p.blurSigma,
                                          min: 0,
                                          max: 30,
                                          divisions: 30,
                                          label: p.blurSigma.round().toString(),
                                          onChanged: p.setBlurSigma,
                                        ),
                                      ),
                                      SizedBox(width: 50, child: Text(p.blurSigma.round().toString(), textAlign: TextAlign.end)),
                                    ],
                                  ),
                                  Row(
                                    children: [
                                      const Text('着色浓度'),
                                      Expanded(
                                        child: Slider(
                                          value: p.frostOpacity,
                                          min: 0.0,
                                          max: 1.0,
                                          divisions: 20,
                                          label: p.frostOpacity.toStringAsFixed(2),
                                          onChanged: p.setFrostOpacity,
                                        ),
                                      ),
                                      SizedBox(width: 50, child: Text(p.frostOpacity.toStringAsFixed(2), textAlign: TextAlign.end)),
                                    ],
                                  ),
                                ],
                              ],
                            );
                          },
                        ),
                        const Divider(),
                        const Text('翻译引擎', style: TextStyle(fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        ComboBox<String>(
                          value: provider.translationProvider,
                          items: const [
                            ComboBoxItem(value: 'deepseek', child: Text('DeepSeek（国内推荐）')),
                            ComboBoxItem(value: 'qwen', child: Text('通义千问（阿里）')),
                            ComboBoxItem(value: 'openai', child: Text('OpenAI')),
                            ComboBoxItem(value: 'custom', child: Text('自定义接口')),
                            ComboBoxItem(value: 'mock', child: Text('模拟（无需Key）')),
                          ],
                          onChanged: (v) { if (v != null) { provider.setTranslationProvider(v); setDialogState(() { testResult = null; }); } },
                        ),
                        const SizedBox(height: 20),
                        if (provider.translationProvider == 'deepseek') ...[
                          _sectionTitle('DeepSeek 配置'),
                          _configField('API Key', deepseekKeyCtrl, 'sk-...', obscure: true),
                          const SizedBox(height: 8),
                          _configField('Base URL', deepseekUrlCtrl, 'https://api.deepseek.com'),
                        ],
                        if (provider.translationProvider == 'qwen') ...[
                          _sectionTitle('通义千问 配置'),
                          _configField('API Key', qwenKeyCtrl, 'sk-...', obscure: true),
                          const SizedBox(height: 8),
                          _configField('Base URL', qwenUrlCtrl, 'https://dashscope.aliyuncs.com/compatible-mode'),
                        ],
                        if (provider.translationProvider == 'openai') ...[
                          _sectionTitle('OpenAI 配置'),
                          _configField('API Key', openaiKeyCtrl, 'sk-...', obscure: true),
                          const SizedBox(height: 8),
                          _configField('Base URL', openaiUrlCtrl, 'https://api.openai.com'),
                        ],
                        if (provider.translationProvider == 'custom') ...[
                          _sectionTitle('自定义接口配置'),
                          _configField('API Key', customKeyCtrl, 'your-api-key', obscure: true),
                          const SizedBox(height: 8),
                          _configField('Base URL', customUrlCtrl, 'https://your-api.com'),
                          const SizedBox(height: 8),
                          _configField('Model', customModelCtrl, 'model-name'),
                        ],
                        if (provider.translationProvider != 'mock') ...[
                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            child: Button(
                              onPressed: testing ? null : () async {
                                String testBaseUrl;
                                String testApiKey;
                                String testModel;
                                switch (provider.translationProvider) {
                                  case 'deepseek':
                                    testBaseUrl = deepseekUrlCtrl.text;
                                    testApiKey = deepseekKeyCtrl.text;
                                    testModel = 'deepseek-chat';
                                    break;
                                  case 'qwen':
                                    testBaseUrl = qwenUrlCtrl.text;
                                    testApiKey = qwenKeyCtrl.text;
                                    testModel = 'qwen-plus';
                                    break;
                                  case 'openai':
                                    testBaseUrl = openaiUrlCtrl.text;
                                    testApiKey = openaiKeyCtrl.text;
                                    testModel = 'gpt-3.5-turbo';
                                    break;
                                  case 'custom':
                                    testBaseUrl = customUrlCtrl.text;
                                    testApiKey = customKeyCtrl.text;
                                    testModel = customModelCtrl.text;
                                    break;
                                  default:
                                    return;
                                }
                                setDialogState(() { testing = true; testResult = null; });
                                final apiService = ApiService();
                                final result = await apiService.testConnection(
                                  apiKey: testApiKey,
                                  model: testModel,
                                  providerBaseUrl: testBaseUrl,
                                );
                                setDialogState(() {
                                  testing = false;
                                  testResult = '${result['success'] == true ? '成功' : '失败'}: ${result['message']} (${result['latency_ms']}ms)';
                                });
                              },
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  testing
                                      ? SizedBox(width: 16, height: 16, child: ProgressRing(strokeWidth: 2))
                                      : Icon(FluentIcons.plug_connected),
                                  const SizedBox(width: 8),
                                  Text(testing ? '测试中...' : '测试连接'),
                                ],
                              ),
                            ),
                          ),
                          if (testResult != null) ...[
                            const SizedBox(height: 8),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: testResult!.startsWith('成功') ? Colors.green.withValues(alpha: 0.1) : Colors.red.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(testResult!, style: TextStyle(
                                fontSize: 12,
                                color: testResult!.startsWith('成功') ? Colors.green : Colors.red,
                              )),
                            ),
                          ],
                        ],
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(color: Colors.blue.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(8)),
                          child: Text(
                            provider.translationProvider == 'mock'
                              ? '模拟模式：无需配置Key，使用内置模拟翻译。'
                              : '提示：翻译和评分均通过所选AI接口完成，请确保后端服务正在运行且Key有效。',
                            style: TextStyle(fontSize: 12, color: FluentTheme.of(context).resources.textFillColorSecondary),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                actions: [
                  Button(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: const Text('取消'),
                  ),
                  FilledButton(
                    onPressed: () {
                      provider.setDeepseekApiKey(deepseekKeyCtrl.text);
                      provider.setDeepseekBaseUrl(deepseekUrlCtrl.text);
                      provider.setQwenApiKey(qwenKeyCtrl.text);
                      provider.setQwenBaseUrl(qwenUrlCtrl.text);
                      provider.setOpenaiApiKey(openaiKeyCtrl.text);
                      provider.setOpenaiBaseUrl(openaiUrlCtrl.text);
                      provider.setCustomApiKey(customKeyCtrl.text);
                      provider.setCustomBaseUrl(customUrlCtrl.text);
                      provider.setCustomModel(customModelCtrl.text);
                      Navigator.of(ctx).pop();
                    },
                    child: const Text('保存'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
    );
  }

  Widget _configField(String label, TextEditingController controller, String hint, {bool obscure = false}) {
    return TextBox(
      controller: controller,
      placeholder: hint,
      obscureText: obscure,
      prefix: Padding(
        padding: const EdgeInsets.only(left: 8),
        child: Text(label, style: TextStyle(color: FluentTheme.of(context).resources.textFillColorSecondary)),
      ),
    );
  }
}

// Word tooltip widget (easy mode) - improved style
class _WordTooltipWrapper extends StatefulWidget {
  final String word;
  final String displayText;
  final AppProvider provider;

  const _WordTooltipWrapper({required this.word, required this.displayText, required this.provider});

  @override
  State<_WordTooltipWrapper> createState() => _WordTooltipWrapperState();
}

class _WordTooltipWrapperState extends State<_WordTooltipWrapper> {
  Gloss? _gloss;
  bool _loading = false;
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final theme = FluentTheme.of(context);
    final hasGloss = _gloss != null;
    final tooltipMsg = hasGloss
        ? (() {
            final g = _gloss!;
            final buf = StringBuffer();
            buf.writeln('${g.word}：${g.partOfSpeech} ${g.meaning}');
            if (g.phraseUsage.isNotEmpty) {
              buf.writeln(g.phraseUsage);
            }
            if (g.isPolysemous) {
              buf.writeln('—— 多义词（${g.senses.length}个义项）——');
              for (final s in g.senses) {
                buf.writeln('• [${s.context}] ${s.partOfSpeech} ${s.meaning}');
                if (s.phraseUsage.isNotEmpty) buf.writeln('  ${s.phraseUsage}');
              }
            }
            buf.write('例: ${g.example}');
            return buf.toString().trimRight();
          })()
        : (_loading ? '查询中...' : '点击查看释义');

    return Tooltip(
      message: tooltipMsg,
      child: MouseRegion(
        onEnter: (_) { _hovering = true; _onHover(); },
        onExit: (_) { _hovering = false; },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          decoration: BoxDecoration(
            color: hasGloss
                ? Colors.blue.withValues(alpha: 0.06)
                : Colors.grey.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: hasGloss
                  ? Colors.blue.withValues(alpha: 0.15)
                  : Colors.transparent,
              width: 1,
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: Text(
            widget.displayText,
            style: TextStyle(
              fontSize: 14,
              color: theme.resources.textFillColorPrimary,
              fontWeight: hasGloss ? FontWeight.w500 : FontWeight.normal,
            ),
          ),
        ),
      ),
    );
  }

  void _onHover() async {
    if (_loading || _gloss != null) return;
    _loading = true;
    final gloss = await widget.provider.fetchGlossStatic(widget.word);
    if (mounted && _hovering) {
      setState(() { _gloss = gloss; _loading = false; });
    } else {
      _loading = false;
    }
  }
}

// Grammar-highlighted word widget (normal mode) - shows grammar role on hover
class _GrammarWordWidget extends StatelessWidget {
  final String text;
  final String role;

  const _GrammarWordWidget({required this.text, required this.role});

  @override
  Widget build(BuildContext context) {
    final bgColor = GrammarStyles.getBackground(role);
    final underlineColor = GrammarStyles.getUnderline(role);
    final label = GrammarStyles.getLabel(role);
    final description = GrammarStyles.getDescription(role);

    return Tooltip(
      message: '$label · $description',
      child: Container(
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(5),
          border: Border(bottom: BorderSide(color: underlineColor, width: 2.5)),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 14,
            height: 1.3,
            color: underlineColor.withValues(alpha: 0.9),
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
