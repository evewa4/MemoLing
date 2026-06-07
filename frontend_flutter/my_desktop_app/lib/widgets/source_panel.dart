import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/services.dart';
import '../providers/app_provider.dart';
import '../models/gloss.dart';
import '../models/grammar_styles.dart';
import 'frosted_panel.dart';

class SourcePanel extends StatelessWidget {
  final TextEditingController sourceController;
  final AppProvider provider;

  const SourcePanel({
    super.key,
    required this.sourceController,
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
                      sourceController.text = data!.text!;
                      provider.setSourceText(data.text!);
                    }
                  },
                ),
              ),
              Tooltip(
                message: '清空',
                child: IconButton(
                  icon: Icon(FluentIcons.clear),
                  onPressed: () { sourceController.clear(); provider.setSourceText(''); },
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
                controller: sourceController,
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
              child: _buildHintsArea(context, provider),
            ),
        ],
      ),
    );
  }

  Widget _buildHintsArea(BuildContext context, AppProvider provider) {
    // Normal mode: grammar highlighting
    if (provider.shouldShowSyntaxHint && provider.syntaxParse != null) {
      return _buildGrammarHints(context, provider);
    }
    // Easy mode: word tooltips
    if (provider.shouldShowWordHint) {
      return _buildWordHints(context, provider);
    }
    // Hard mode / no hints: empty
    return const SizedBox.shrink();
  }

  // Word meaning hints (easy mode)
  Widget _buildWordHints(BuildContext context, AppProvider provider) {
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
                  return WordTooltipWrapper(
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
  Widget _buildGrammarHints(BuildContext context, AppProvider provider) {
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
                  return GrammarWordWidget(text: word, role: role);
                }).toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// Word tooltip widget (easy mode) - improved style
class WordTooltipWrapper extends StatefulWidget {
  final String word;
  final String displayText;
  final AppProvider provider;

  const WordTooltipWrapper({super.key, required this.word, required this.displayText, required this.provider});

  @override
  State<WordTooltipWrapper> createState() => _WordTooltipWrapperState();
}

class _WordTooltipWrapperState extends State<WordTooltipWrapper> {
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
class GrammarWordWidget extends StatelessWidget {
  final String text;
  final String role;

  const GrammarWordWidget({super.key, required this.text, required this.role});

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
