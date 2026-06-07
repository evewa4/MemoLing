import 'package:fluent_ui/fluent_ui.dart';
import '../providers/app_provider.dart';
import 'frosted_panel.dart';

class BottomPanel extends StatelessWidget {
  final AppProvider provider;
  final VoidCallback onGetTranslation;
  final VoidCallback onGetScore;

  const BottomPanel({
    super.key,
    required this.provider,
    required this.onGetTranslation,
    required this.onGetScore,
  });

  @override
  Widget build(BuildContext context) {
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
            // Backend unavailable warning
            if (!provider.backendAvailable)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: InfoBar(
                  title: const Text('后端服务未连接'),
                  content: const Text('部分功能不可用。请确保 language_learning_backend.exe 正在运行。'),
                  severity: InfoBarSeverity.warning,
                ),
              ),
            Row(
              children: [
                Expanded(
                  child: Button(
                    onPressed: provider.isLoading ? null : onGetTranslation,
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
                    onPressed: provider.isLoading ? null : onGetScore,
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
            // Error feedback with retry
            if (provider.hasError) ...[
              const SizedBox(height: 12),
              InfoBar(
                title: const Text('操作失败'),
                content: Text(provider.errorMessage),
                severity: InfoBarSeverity.error,
                action: IconButton(
                  icon: Icon(FluentIcons.refresh),
                  onPressed: provider.isLoading ? null : onGetTranslation,
                ),
              ),
            ],
            if (provider.hasScore) ...[
              const SizedBox(height: 16),
              _buildScoreDisplay(context, provider),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildScoreDisplay(BuildContext context, AppProvider provider) {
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
      'ai' => Colors.teal,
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
}
