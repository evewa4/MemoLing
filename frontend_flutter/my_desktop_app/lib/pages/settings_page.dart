import 'dart:async';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:provider/provider.dart';
import '../providers/app_provider.dart';
import '../services/api_service.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late TextEditingController _deepseekKeyCtrl;
  late TextEditingController _deepseekUrlCtrl;
  late TextEditingController _qwenKeyCtrl;
  late TextEditingController _qwenUrlCtrl;
  late TextEditingController _openaiKeyCtrl;
  late TextEditingController _openaiUrlCtrl;
  late TextEditingController _customKeyCtrl;
  late TextEditingController _customUrlCtrl;
  late TextEditingController _customModelCtrl;

  String? _testResult;
  bool _testing = false;

  @override
  void initState() {
    super.initState();
    final provider = context.read<AppProvider>();
    _deepseekKeyCtrl = TextEditingController(text: provider.deepseekApiKey);
    _deepseekUrlCtrl = TextEditingController(text: provider.deepseekBaseUrl);
    _qwenKeyCtrl = TextEditingController(text: provider.qwenApiKey);
    _qwenUrlCtrl = TextEditingController(text: provider.qwenBaseUrl);
    _openaiKeyCtrl = TextEditingController(text: provider.openaiApiKey);
    _openaiUrlCtrl = TextEditingController(text: provider.openaiBaseUrl);
    _customKeyCtrl = TextEditingController(text: provider.customApiKey);
    _customUrlCtrl = TextEditingController(text: provider.customBaseUrl);
    _customModelCtrl = TextEditingController(text: provider.customModel);
  }

  @override
  void dispose() {
    _deepseekKeyCtrl.dispose();
    _deepseekUrlCtrl.dispose();
    _qwenKeyCtrl.dispose();
    _qwenUrlCtrl.dispose();
    _openaiKeyCtrl.dispose();
    _openaiUrlCtrl.dispose();
    _customKeyCtrl.dispose();
    _customUrlCtrl.dispose();
    _customModelCtrl.dispose();
    super.dispose();
  }

  void _save() {
    final provider = context.read<AppProvider>();
    provider.setDeepseekApiKey(_deepseekKeyCtrl.text);
    provider.setDeepseekBaseUrl(_deepseekUrlCtrl.text);
    provider.setQwenApiKey(_qwenKeyCtrl.text);
    provider.setQwenBaseUrl(_qwenUrlCtrl.text);
    provider.setOpenaiApiKey(_openaiKeyCtrl.text);
    provider.setOpenaiBaseUrl(_openaiUrlCtrl.text);
    provider.setCustomApiKey(_customKeyCtrl.text);
    provider.setCustomBaseUrl(_customUrlCtrl.text);
    provider.setCustomModel(_customModelCtrl.text);
  }

  @override
  Widget build(BuildContext context) {
    final theme = FluentTheme.of(context);

    return ScaffoldPage.scrollable(
      header: const PageHeader(title: Text('设置')),
      children: [
        // 调试模式
        Consumer<AppProvider>(
          builder: (context, p, _) {
            return Row(
              children: [
                Text('调试模式', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: theme.accentColor)),
                const SizedBox(width: 12),
                Text('启用后日志输出到 log/ 目录', style: TextStyle(fontSize: 12, color: theme.resources.textFillColorSecondary)),
                const Spacer(),
                Button(
                  onPressed: p.debugMode ? () => _showLogViewer(context) : null,
                  child: const Text('查看日志'),
                ),
                const SizedBox(width: 8),
                ToggleSwitch(
                  checked: p.debugMode,
                  onChanged: p.toggleDebugMode,
                ),
              ],
            );
          },
        ),
        const Divider(),
        const Text('翻译引擎', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Consumer<AppProvider>(
          builder: (context, provider, _) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ComboBox<String>(
                  value: provider.translationProvider,
                  items: const [
                    ComboBoxItem(value: 'deepseek', child: Text('DeepSeek（国内推荐）')),
                    ComboBoxItem(value: 'qwen', child: Text('通义千问（阿里）')),
                    ComboBoxItem(value: 'openai', child: Text('OpenAI')),
                    ComboBoxItem(value: 'custom', child: Text('自定义接口')),
                    ComboBoxItem(value: 'mock', child: Text('模拟（无需Key）')),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      provider.setTranslationProvider(v);
                      setState(() { _testResult = null; });
                    }
                  },
                ),
                const SizedBox(height: 20),
                if (provider.translationProvider == 'deepseek') ...[
                  _sectionTitle('DeepSeek 配置'),
                  _configField('API Key', _deepseekKeyCtrl, 'sk-...', obscure: true),
                  const SizedBox(height: 8),
                  _configField('Base URL', _deepseekUrlCtrl, 'https://api.deepseek.com'),
                ],
                if (provider.translationProvider == 'qwen') ...[
                  _sectionTitle('通义千问 配置'),
                  _configField('API Key', _qwenKeyCtrl, 'sk-...', obscure: true),
                  const SizedBox(height: 8),
                  _configField('Base URL', _qwenUrlCtrl, 'https://dashscope.aliyuncs.com/compatible-mode'),
                ],
                if (provider.translationProvider == 'openai') ...[
                  _sectionTitle('OpenAI 配置'),
                  _configField('API Key', _openaiKeyCtrl, 'sk-...', obscure: true),
                  const SizedBox(height: 8),
                  _configField('Base URL', _openaiUrlCtrl, 'https://api.openai.com'),
                ],
                if (provider.translationProvider == 'custom') ...[
                  _sectionTitle('自定义接口配置'),
                  _configField('API Key', _customKeyCtrl, 'your-api-key', obscure: true),
                  const SizedBox(height: 8),
                  _configField('Base URL', _customUrlCtrl, 'https://your-api.com'),
                  const SizedBox(height: 8),
                  _configField('Model', _customModelCtrl, 'model-name'),
                ],
                if (provider.translationProvider != 'mock') ...[
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: Button(
                      onPressed: _testing ? null : () async {
                        String testBaseUrl;
                        String testApiKey;
                        String testModel;
                        switch (provider.translationProvider) {
                          case 'deepseek':
                            testBaseUrl = _deepseekUrlCtrl.text;
                            testApiKey = _deepseekKeyCtrl.text;
                            testModel = 'deepseek-chat';
                            break;
                          case 'qwen':
                            testBaseUrl = _qwenUrlCtrl.text;
                            testApiKey = _qwenKeyCtrl.text;
                            testModel = 'qwen-plus';
                            break;
                          case 'openai':
                            testBaseUrl = _openaiUrlCtrl.text;
                            testApiKey = _openaiKeyCtrl.text;
                            testModel = 'gpt-3.5-turbo';
                            break;
                          case 'custom':
                            testBaseUrl = _customUrlCtrl.text;
                            testApiKey = _customKeyCtrl.text;
                            testModel = _customModelCtrl.text;
                            break;
                          default:
                            return;
                        }
                        setState(() { _testing = true; _testResult = null; });
                        final apiService = ApiService();
                        final result = await apiService.testConnection(
                          apiKey: testApiKey,
                          model: testModel,
                          providerBaseUrl: testBaseUrl,
                        );
                        setState(() {
                          _testing = false;
                          _testResult = '${result['success'] == true ? '成功' : '失败'}: ${result['message']} (${result['latency_ms']}ms)';
                        });
                      },
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _testing
                              ? const SizedBox(width: 16, height: 16, child: ProgressRing(strokeWidth: 2))
                              : const Icon(FluentIcons.plug_connected),
                          const SizedBox(width: 8),
                          Text(_testing ? '测试中...' : '测试连接'),
                        ],
                      ),
                    ),
                  ),
                  if (_testResult != null) ...[
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: _testResult!.startsWith('成功') ? Colors.green.withValues(alpha: 0.1) : Colors.red.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(_testResult!, style: TextStyle(
                        fontSize: 12,
                        color: _testResult!.startsWith('成功') ? Colors.green : Colors.red,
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
                    style: TextStyle(fontSize: 12, color: theme.resources.textFillColorSecondary),
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: _save,
            child: const Text('保存'),
          ),
        ),
        const SizedBox(height: 24),
      ],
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

  void _showLogViewer(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => const _LogViewerDialog(),
    );
  }
}

class _LogViewerDialog extends StatefulWidget {
  const _LogViewerDialog();

  @override
  State<_LogViewerDialog> createState() => _LogViewerDialogState();
}

class _LogViewerDialogState extends State<_LogViewerDialog> {
  List<String> _lines = [];
  bool _loading = true;
  Timer? _refreshTimer;
  final ScrollController _scrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    _fetchLogs();
    // Auto-refresh every 2 seconds
    _refreshTimer = Timer.periodic(const Duration(seconds: 2), (_) => _fetchLogs());
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetchLogs() async {
    final lines = await ApiService().getDebugLogs(tail: 300);
    if (mounted) {
      setState(() {
        _lines = lines;
        _loading = false;
      });
      // Auto-scroll to bottom
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scrollCtrl.hasClients) {
          _scrollCtrl.jumpTo(_scrollCtrl.position.maxScrollExtent);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = FluentTheme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF1E1E1E) : const Color(0xFFF5F5F5);
    final fgColor = isDark ? const Color(0xFFD4D4D4) : const Color(0xFF1E1E1E);

    return ContentDialog(
      constraints: const BoxConstraints(maxWidth: 700, maxHeight: 600),
      title: Row(
        children: [
          const Text('后端日志'),
          const Spacer(),
          if (_loading)
            const SizedBox(width: 16, height: 16, child: ProgressRing(strokeWidth: 2)),
        ],
      ),
      content: SizedBox(
        width: 660,
        height: 480,
        child: _lines.isEmpty
            ? Center(child: Text('暂无日志', style: TextStyle(color: theme.resources.textFillColorSecondary)))
            : Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: ListView.builder(
                  controller: _scrollCtrl,
                  itemCount: _lines.length,
                  itemBuilder: (ctx, i) {
                    final line = _lines[i];
                    Color lineColor = fgColor;
                    if (line.contains('[ERROR]')) lineColor = Colors.red;
                    else if (line.contains('[WARN]')) lineColor = Colors.orange;
                    else if (line.contains('[INFO]')) lineColor = Colors.green.withValues(alpha: 0.8);
                    return Text(
                      line,
                      style: TextStyle(fontSize: 11, fontFamily: 'Consolas', color: lineColor, height: 1.3),
                    );
                  },
                ),
              ),
      ),
      actions: [
        Button(
          onPressed: _fetchLogs,
          child: const Text('刷新'),
        ),
        Button(
          onPressed: () => Navigator.pop(context),
          child: const Text('关闭'),
        ),
      ],
    );
  }
}
