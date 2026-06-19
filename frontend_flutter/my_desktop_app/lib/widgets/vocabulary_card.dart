import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/material.dart' as material;
import '../models/gloss.dart';
import '../models/user_progress.dart';
import '../providers/app_provider.dart';

class VocabularyCard extends StatelessWidget {
  final Gloss gloss;
  final UserProgress? progress;
  final VoidCallback? onTap;
  final VoidCallback? onFavoriteToggle;
  final ValueChanged<MasteryLevel>? onMasteryChanged;
  final VoidCallback? onDelete;

  const VocabularyCard({
    super.key,
    required this.gloss,
    this.progress,
    this.onTap,
    this.onFavoriteToggle,
    this.onMasteryChanged,
    this.onDelete,
  });

  static Color _categoryColor(String category, bool isDark) {
    switch (category) {
      case 'phrasal_verb': return Colors.blue;
      case 'idiom': return Colors.orange;
      case 'collocation': return Colors.green;
      case 'saying': return Colors.purple;
      case 'slang': return Colors.red;
      default: return isDark ? Colors.grey[100] : Colors.grey[60];
    }
  }

  String _categoryIcon(String category) {
    switch (category) {
      case 'phrasal_verb': return '⚡';
      case 'idiom': return '💬';
      case 'collocation': return '🔗';
      case 'saying': return '📜';
      case 'slang': return '🎯';
      default: return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = FluentTheme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final catColor = _categoryColor(gloss.category, isDark);
    final mastery = progress?.mastery ?? MasteryLevel.newWord;
    final isFav = progress?.isFavorite ?? false;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: isDark
              ? Colors.white.withValues(alpha: 0.04)
              : Colors.white.withValues(alpha: 0.7),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: mastery == MasteryLevel.mastered
                ? Colors.green.withValues(alpha: 0.3)
                : mastery == MasteryLevel.familiar
                    ? Colors.blue.withValues(alpha: 0.2)
                    : isDark
                        ? Colors.white.withValues(alpha: 0.08)
                        : Colors.black.withValues(alpha: 0.06),
            width: mastery == MasteryLevel.mastered ? 1.5 : 1,
          ),
        ),
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Row 1: category badge + word + favorite
            Row(
              children: [
                if (gloss.category.isNotEmpty) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(
                      color: catColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: Text(
                      _categoryIcon(gloss.category),
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                Expanded(
                  child: Text(
                    gloss.word,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                GestureDetector(
                  onTap: onFavoriteToggle,
                  child: Icon(
                    isFav ? FluentIcons.heart_fill : FluentIcons.heart,
                    size: 16,
                    color: isFav ? Colors.yellow : theme.resources.textFillColorTertiary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            // Row 2: part of speech badge + mastery bar
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                  decoration: BoxDecoration(
                    color: catColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(3),
                  ),
                  child: Text(
                    gloss.partOfSpeech,
                    style: TextStyle(fontSize: 10, color: catColor, fontWeight: FontWeight.w600),
                  ),
                ),
                if (gloss.registerLabel.isNotEmpty) ...[
                  const SizedBox(width: 4),
                  Text(gloss.registerLabel, style: TextStyle(fontSize: 9, color: theme.resources.textFillColorTertiary)),
                ],
                if (gloss.frequencyLabel.isNotEmpty) ...[
                  const SizedBox(width: 4),
                  Text(gloss.frequencyLabel, style: TextStyle(fontSize: 9, color: theme.resources.textFillColorTertiary)),
                ],
                if (gloss.hasInflectionTags) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                    decoration: BoxDecoration(
                      color: Colors.teal.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: Text(gloss.inflectionLabel, style: TextStyle(fontSize: 9, color: Colors.teal)),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 6),
            // Row 3: main meaning
            Text(
              gloss.meaning,
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: theme.resources.textFillColorPrimary),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            if (gloss.phraseUsage.isNotEmpty) ...[
              const SizedBox(height: 4),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                decoration: BoxDecoration(
                  color: theme.resources.subtleFillColorTertiary,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  gloss.phraseUsage,
                  style: TextStyle(fontSize: 11, color: theme.resources.textFillColorSecondary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
            if (gloss.hasNotes) ...[
              const SizedBox(height: 4),
              Text(
                gloss.notes,
                style: TextStyle(fontSize: 10, color: Colors.orange.withValues(alpha: 0.8)),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
            const Spacer(),
            // Bottom row: example + mastery dots
            if (gloss.example.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                '例: ${gloss.example}',
                style: TextStyle(fontSize: 10, color: theme.resources.textFillColorTertiary, fontStyle: FontStyle.italic),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
            if (gloss.hasExampleTranslation) ...[
              const SizedBox(height: 2),
              Text(
                '→ ${gloss.exampleTranslation}',
                style: TextStyle(fontSize: 10, color: Colors.teal.withValues(alpha: 0.8)),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
