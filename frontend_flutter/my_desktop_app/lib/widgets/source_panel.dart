import 'dart:async';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/material.dart' as material;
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

  // Common phrasal verb patterns for detection
  static const _threeWordPhrases = {
    'look forward to', 'put up with', 'come up with', 'get along with',
    'run out of', 'catch up with', 'keep up with', 'go on with',
    'look down on', 'look up to', 'get away with', 'make up for',
    'come down with', 'cut down on', 'do away with',
    'face up to', 'fall back on', 'get on with', 'go back on',
    'live up to', 'look back on', 'make off with', 'run away with',
    'stand up for', 'stand up to', 'think back to', 'walk away from',
  };

  static const _twoWordPhrases = {
    'look up', 'look for', 'look after', 'look into', 'look out',
    'give up', 'give in', 'give back', 'give away', 'give out',
    'take off', 'take over', 'take up', 'take on', 'take out', 'take in',
    'put on', 'put off', 'put out', 'put away', 'put down',
    'turn on', 'turn off', 'turn out', 'turn down', 'turn up',
    'get up', 'get over', 'get through', 'get along', 'get back',
    'make up', 'make out', 'make off',
    'carry out', 'carry on',
    'come across', 'come along', 'come back', 'come down', 'come in',
    'break down', 'break up', 'break out', 'break in',
    'set up', 'set off', 'set out',
    'run into', 'run away',
    'go on', 'go through', 'go over', 'go out', 'go off',
    'work out', 'figure out', 'point out', 'find out', 'check out',
    'bring up', 'bring about', 'bring in',
    'call off', 'call on',
    'hold on', 'hold up',
    'pick up', 'pass away', 'show up', 'stand out',
    'sit down', 'sit on',
    'wake up', 'grow up', 'hang out', 'hang up',
    'try on', 'try out',
    'throw away', 'cut down', 'cut off',
    'check in', 'log in', 'log out',
    'fill in', 'fill out',
    'drop out', 'drop by',
    'keep up', 'keep on',
    'let down', 'let go',
    'pull over', 'pull through',
    'stand by', 'stand up',
    'think over', 'write down',
    'catch up', 'move on', 'end up', 'wind up',
  };

  @override
  Widget build(BuildContext context) {
    final theme = FluentTheme.of(context);
    return FrostedPanel(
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
    final tokens = _tokenizeWithPhrases(provider.sourceText);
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
              Text('词语释义（悬停查看）', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.blue)),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: SingleChildScrollView(
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: tokens.map((token) {
                  if (token.isSpace) {
                    return Text(token.text, style: const TextStyle(fontSize: 14));
                  }
                  return WordTooltipWrapper(
                    word: token.lookupKey,
                    displayText: token.text,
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

  /// Tokenize text into words and phrases, detecting phrasal verbs
  List<_PhraseToken> _tokenizeWithPhrases(String text) {
    final rawTokens = text.split(RegExp(r'(\s+)'));
    final result = <_PhraseToken>[];
    int i = 0;
    while (i < rawTokens.length) {
      if (rawTokens[i].trim().isEmpty) {
        result.add(_PhraseToken(text: rawTokens[i], lookupKey: '', isSpace: true));
        i++;
        continue;
      }
      // Try 3-word phrase match
      if (i + 2 < rawTokens.length) {
        final three = '${_clean(rawTokens[i])} ${_clean(rawTokens[i+1])} ${_clean(rawTokens[i+2])}';
        if (_threeWordPhrases.contains(three)) {
          result.add(_PhraseToken(
            text: '${rawTokens[i]} ${rawTokens[i+1]} ${rawTokens[i+2]}',
            lookupKey: three,
            isSpace: false,
          ));
          i += 3;
          continue;
        }
      }
      // Try 2-word phrase match
      if (i + 1 < rawTokens.length) {
        final two = '${_clean(rawTokens[i])} ${_clean(rawTokens[i+1])}';
        if (_twoWordPhrases.contains(two)) {
          result.add(_PhraseToken(
            text: '${rawTokens[i]} ${rawTokens[i+1]}',
            lookupKey: two,
            isSpace: false,
          ));
          i += 2;
          continue;
        }
      }
      // Single word
      final cleanWord = _clean(rawTokens[i]);
      result.add(_PhraseToken(text: rawTokens[i], lookupKey: cleanWord, isSpace: false));
      i++;
    }
    return result;
  }

  static String _clean(String word) => word.replaceAll(RegExp(r'[^\w\s]'), '').trim().toLowerCase();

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
  Timer? _debounceTimer;

  @override
  void dispose() {
    _debounceTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = FluentTheme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final hasGloss = _gloss != null;

    // Sync gloss from provider cache (e.g. contextual AI upgrade)
    final cached = widget.provider.getCachedGloss(widget.word);
    if (cached != null && cached.meaning != _gloss?.meaning) {
      _gloss = cached;
      _loading = false;
    }

    final tooltipMsg = hasGloss
        ? _buildTooltipMessage(_gloss!)
        : (_loading ? '查询中...' : '悬停或点击查看释义');

    return material.Tooltip(
      message: tooltipMsg,
      textStyle: material.TextStyle(
        fontSize: 12,
        color: isDark ? const Color(0xFFF5F5F5) : const Color(0xFF1F1F1F),
      ),
      decoration: material.BoxDecoration(
        color: isDark ? const Color(0xFF2B2B2B) : const Color(0xFFFFFFFF),
        borderRadius: material.BorderRadius.circular(6),
        border: material.Border.all(
          color: isDark ? const Color(0xFF444444) : const Color(0xFFCCCCCC),
        ),
        boxShadow: [
          material.BoxShadow(
            blurRadius: 8,
            color: Colors.black.withValues(alpha: 0.2),
            offset: const Offset(0, 2),
          ),
        ],
      ),
      waitDuration: const Duration(milliseconds: 300),
      child: MouseRegion(
        onEnter: (_) {
          _hovering = true;
          _onHover();
        },
        onExit: (_) {
          _hovering = false;
        },
        child: GestureDetector(
          onTap: () {
            if (hasGloss) {
              _showGlossPopup(context);
            } else if (!_loading) {
              _fetchGloss().then((_) {
                if (mounted && _gloss != null) _showGlossPopup(context);
              });
            }
          },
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
      ),
    );
  }

  void _onHover() {
    if (_loading || _gloss != null) return;
    // Debounce: wait 200ms before fetching. If mouse leaves before that, cancel.
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 200), () {
      if (!mounted || !_hovering || _loading || _gloss != null) return;
      _fetchGloss();
    });
  }

  void _showGlossPopup(BuildContext context) {
    final g = _gloss!;
    final theme = FluentTheme.of(context);
    showDialog(
      context: context,
      builder: (ctx) => ContentDialog(
        constraints: const BoxConstraints(maxWidth: 380, maxHeight: 520),
        title: Row(
          children: [
            Flexible(
              child: Text(g.word, style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: theme.resources.textFillColorPrimary), overflow: TextOverflow.ellipsis),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.blue.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(g.partOfSpeech, style: TextStyle(fontSize: 10, color: Colors.blue, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
        content: SizedBox(
          height: 380,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Main meaning
                Text(g.meaning, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: theme.resources.textFillColorPrimary)),
                if (g.phraseUsage.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(g.phraseUsage, style: TextStyle(fontSize: 12, color: Colors.teal, fontWeight: FontWeight.w500)),
                ],
                // Senses
                if (g.isPolysemous) ...[
                  const SizedBox(height: 10),
                  Text('多义词（${g.senses.length}个义项）', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.purple)),
                  const SizedBox(height: 4),
                  ...g.senses.map((s) => Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(spacing: 4, children: [
                          if (s.context.isNotEmpty) Text('[${s.context}]', style: TextStyle(fontSize: 10, color: Colors.grey)),
                          if (s.partOfSpeech.isNotEmpty) Text(s.partOfSpeech, style: TextStyle(fontSize: 10, color: Colors.blue)),
                        ]),
                        Text(s.meaning, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: theme.resources.textFillColorPrimary)),
                        if (s.phraseUsage.isNotEmpty) Text(s.phraseUsage, style: TextStyle(fontSize: 10, color: Colors.teal)),
                      ],
                    ),
                  )),
                ],
                // Related phrases
                if (g.hasRelated) ...[
                  const SizedBox(height: 10),
                  Text('联想短语', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.orange)),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: g.related.map((r) => HyperlinkButton(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _lookupRelated(r);
                      },
                      child: Text(r, style: const TextStyle(fontSize: 11)),
                    )).toList(),
                  ),
                ],
                // Example
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: theme.resources.subtleFillColorSecondary,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text('例: ${g.example}', style: TextStyle(fontSize: 11, color: theme.resources.textFillColorSecondary)),
                ),
              ],
            ),
          ),
        ),
        actions: [
          Button(onPressed: () => Navigator.pop(ctx), child: const Text('关闭')),
        ],
      ),
    );
  }

  Future<void> _lookupRelated(String phrase) async {
    final gloss = await widget.provider.fetchGlossStatic(phrase);
    if (mounted) {
      setState(() { _gloss = gloss; _loading = false; });
      _showGlossPopup(context);
    }
  }

  String _buildTooltipMessage(Gloss g) {
    final buf = StringBuffer();
    if (g.hasBaseForm) {
      buf.writeln('${g.baseForm} → ${g.word}：${g.partOfSpeech} ${g.meaning}');
    } else {
      buf.writeln('${g.word}：${g.partOfSpeech} ${g.meaning}');
    }
    if (g.hasInflectionTags) {
      buf.writeln('标签: ${g.inflectionLabel}');
    }
    if (g.phraseUsage.isNotEmpty) {
      buf.writeln(g.phraseUsage);
    }
    if (g.isPolysemous) {
      buf.writeln('多义词（${g.senses.length}个义项）');
      for (final s in g.senses) {
        buf.writeln('• [${s.context}] ${s.partOfSpeech} ${s.meaning}');
      }
    }
    if (g.hasSynonyms) {
      buf.writeln('同义: ${g.synonyms.join(", ")}');
    }
    if (g.hasRelated) {
      buf.writeln('联想: ${g.related.join(", ")}');
    }
    if (g.hasExampleTranslation) {
      buf.write('例: ${g.example} → ${g.exampleTranslation}');
    } else {
      buf.write('例: ${g.example}');
    }
    return buf.toString().trimRight();
  }

  Future<void> _fetchGloss() async {
    _loading = true;
    final gloss = await widget.provider.fetchGlossStatic(widget.word);
    if (mounted) {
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

class _PhraseToken {
  final String text;       // Original display text (with punctuation)
  final String lookupKey;  // Lowercase cleaned text for dictionary lookup
  final bool isSpace;

  _PhraseToken({required this.text, required this.lookupKey, required this.isSpace});
}
