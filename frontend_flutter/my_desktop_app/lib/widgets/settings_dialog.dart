import 'dart:ui';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:provider/provider.dart';
import '../providers/app_provider.dart';
import '../services/api_service.dart';

class SettingsDialog {
  static void show(BuildContext context) {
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
                          _configField(ctx, 'API Key', deepseekKeyCtrl, 'sk-...', obscure: true),
                          const SizedBox(height: 8),
                          _configField(ctx, 'Base URL', deepseekUrlCtrl, 'https://api.deepseek.com'),
                        ],
                        if (provider.translationProvider == 'qwen') ...[
                          _sectionTitle('通义千问 配置'),
                          _configField(ctx, 'API Key', qwenKeyCtrl, 'sk-...', obscure: true),
                          const SizedBox(height: 8),
                          _configField(ctx, 'Base URL', qwenUrlCtrl, 'https://dashscope.aliyuncs.com/compatible-mode'),
                        ],
                        if (provider.translationProvider == 'openai') ...[
                          _sectionTitle('OpenAI 配置'),
                          _configField(ctx, 'API Key', openaiKeyCtrl, 'sk-...', obscure: true),
                          const SizedBox(height: 8),
                          _configField(ctx, 'Base URL', openaiUrlCtrl, 'https://api.openai.com'),
                        ],
                        if (provider.translationProvider == 'custom') ...[
                          _sectionTitle('自定义接口配置'),
                          _configField(ctx, 'API Key', customKeyCtrl, 'your-api-key', obscure: true),
                          const SizedBox(height: 8),
                          _configField(ctx, 'Base URL', customUrlCtrl, 'https://your-api.com'),
                          const SizedBox(height: 8),
                          _configField(ctx, 'Model', customModelCtrl, 'model-name'),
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

  static Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
    );
  }

  static Widget _configField(BuildContext context, String label, TextEditingController controller, String hint, {bool obscure = false}) {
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
