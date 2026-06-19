import 'package:fluent_ui/fluent_ui.dart';
import 'package:provider/provider.dart';
import '../models/gloss.dart';
import '../models/user_progress.dart';
import '../providers/app_provider.dart';

class GlossDetailDialog extends StatefulWidget {
  final Gloss gloss;
  final VoidCallback? onDelete;

  const GlossDetailDialog({super.key, required this.gloss, this.onDelete});

  @override
  State<GlossDetailDialog> createState() => _GlossDetailDialogState();
}

class _GlossDetailDialogState extends State<GlossDetailDialog> {
  late TextEditingController _noteCtrl;

  @override
  void initState() {
    super.initState();
    final provider = context.read<AppProvider>();
    _noteCtrl = TextEditingController(text: provider.getUserNote(widget.gloss.word));
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  static Color _categoryColor(String category) {
    switch (category) {
      case 'phrasal_verb': return Colors.blue;
      case 'idiom': return Colors.orange;
      case 'collocation': return Colors.green;
      case 'saying': return Colors.purple;
      case 'slang': return Colors.red;
      default: return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = FluentTheme.of(context);
    final g = widget.gloss;
    final catColor = _categoryColor(g.category);

    return Consumer<AppProvider>(
      builder: (context, provider, _) {
        final progress = provider.getProgress(g.word);
        final mastery = progress?.mastery ?? MasteryLevel.newWord;
        final isFav = progress?.isFavorite ?? false;

        return ContentDialog(
          constraints: const BoxConstraints(maxWidth: 420, maxHeight: 620),
          title: Row(
            children: [
              if (g.category.isNotEmpty) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: catColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    g.categoryLabel,
                    style: TextStyle(fontSize: 11, color: catColor, fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(g.word, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: theme.resources.textFillColorPrimary)),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () => provider.toggleFavorite(g.word),
                child: Icon(
                  isFav ? FluentIcons.heart_fill : FluentIcons.heart,
                  size: 20,
                  color: isFav ? Colors.yellow : theme.resources.textFillColorTertiary,
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 380,
            height: 520,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Part of speech + register + frequency
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: catColor.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(g.partOfSpeech, style: TextStyle(fontSize: 11, color: catColor, fontWeight: FontWeight.w600)),
                      ),
                      const SizedBox(width: 6),
                      Text(g.phraseUsage, style: TextStyle(fontSize: 12, color: Colors.teal, fontWeight: FontWeight.w500)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  if (g.registerLabel.isNotEmpty || g.frequencyLabel.isNotEmpty || g.level.isNotEmpty)
                    Row(
                      children: [
                        if (g.registerLabel.isNotEmpty) _miniBadge(g.registerLabel, Colors.grey),
                        if (g.registerLabel.isNotEmpty && g.frequencyLabel.isNotEmpty) const SizedBox(width: 4),
                        if (g.frequencyLabel.isNotEmpty) _miniBadge(g.frequencyLabel, Colors.blue),
                        if ((g.registerLabel.isNotEmpty || g.frequencyLabel.isNotEmpty) && g.level.isNotEmpty) const SizedBox(width: 4),
                        if (g.level.isNotEmpty) _miniBadge(g.level, Colors.teal),
                      ],
                    ),
                  // Main meaning
                  const SizedBox(height: 10),
                  Text(g.meaning, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: theme.resources.textFillColorPrimary)),
                  // Notes
                  if (g.hasNotes) ...[
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.orange.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: Colors.orange.withValues(alpha: 0.15)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('💡 注意', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Colors.orange)),
                          const SizedBox(height: 2),
                          Text(g.notes, style: TextStyle(fontSize: 12, color: theme.resources.textFillColorPrimary)),
                        ],
                      ),
                    ),
                  ],
                  // Example with translation
                  if (g.example.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    _sectionTitle('例句'),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: theme.resources.subtleFillColorSecondary,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(g.example, style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic, color: theme.resources.textFillColorPrimary)),
                          if (g.hasExampleTranslation) ...[
                            const SizedBox(height: 4),
                            Text('→ ${g.exampleTranslation}', style: TextStyle(fontSize: 12, color: Colors.teal.withValues(alpha: 0.8))),
                          ],
                        ],
                      ),
                    ),
                  ],
                  // Senses
                  if (g.isPolysemous) ...[
                    const SizedBox(height: 10),
                    _sectionTitle('多义项（${g.senses.length} 个）'),
                    ...g.senses.map((s) => Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            margin: const EdgeInsets.only(top: 4),
                            width: 2, height: 12,
                            color: Colors.orange.withValues(alpha: 0.5),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(spacing: 4, children: [
                                  if (s.context.isNotEmpty) Text('[${s.context}]', style: TextStyle(fontSize: 10, color: Colors.grey)),
                                  Text(s.partOfSpeech, style: TextStyle(fontSize: 10, color: Colors.blue)),
                                ]),
                                Text(s.meaning, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: theme.resources.textFillColorPrimary)),
                                if (s.phraseUsage.isNotEmpty) Text(s.phraseUsage, style: TextStyle(fontSize: 10, color: Colors.teal)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    )),
                  ],
                  // Synonyms
                  if (g.hasSynonyms) ...[
                    const SizedBox(height: 10),
                    _sectionTitle('同义短语'),
                    Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: g.synonyms.map((s) => Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.blue.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(s, style: TextStyle(fontSize: 11, color: Colors.blue)),
                      )).toList(),
                    ),
                  ],
                  // Antonyms
                  if (g.hasAntonyms) ...[
                    const SizedBox(height: 10),
                    _sectionTitle('反义短语'),
                    Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: g.antonyms.map((a) => Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.red.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(a, style: TextStyle(fontSize: 11, color: Colors.red)),
                      )).toList(),
                    ),
                  ],
                  // Related
                  if (g.hasRelated) ...[
                    const SizedBox(height: 10),
                    _sectionTitle('联想短语'),
                    Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: g.related.map((r) => Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.purple.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(r, style: TextStyle(fontSize: 11, color: Colors.purple)),
                      )).toList(),
                    ),
                  ],
                  // Mastery selector
                  const SizedBox(height: 12),
                  _sectionTitle('掌握度'),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: MasteryLevel.values.map((level) {
                      final selected = mastery == level;
                      return GestureDetector(
                        onTap: () => provider.setMastery(g.word, level),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: selected
                                ? Colors.blue.withValues(alpha: 0.15)
                                : theme.resources.subtleFillColorSecondary,
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(
                              color: selected ? Colors.blue : Colors.transparent,
                            ),
                          ),
                          child: Text(
                            level.label,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
                              color: selected ? Colors.blue : theme.resources.textFillColorSecondary,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  // User note
                  const SizedBox(height: 10),
                  _sectionTitle('私人笔记'),
                  const SizedBox(height: 4),
                  TextBox(
                    controller: _noteCtrl,
                    minLines: 2,
                    maxLines: 4,
                    placeholder: '可以在这里写私人备注...',
                    onChanged: (_) {},
                  ),
                ],
              ),
            ),
          ),
          actions: [
            if (widget.onDelete != null)
              Button(
                onPressed: () {
                  provider.removeProgress(g.word);
                  Navigator.pop(context);
                  widget.onDelete?.call();
                },
                child: const Text('删除'),
              ),
            Button(
              onPressed: () {
                provider.setUserNote(g.word, _noteCtrl.text);
                Navigator.pop(context);
              },
              child: const Text('保存备注'),
            ),
            Button(
              onPressed: () => Navigator.pop(context),
              child: const Text('关闭'),
            ),
          ],
        );
      },
    );
  }

  Widget _sectionTitle(String title) {
    return Text(title, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: FluentTheme.of(context).resources.textFillColorSecondary));
  }

  Widget _miniBadge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Text(label, style: TextStyle(fontSize: 9, color: color, fontWeight: FontWeight.w500)),
    );
  }
}
