import 'dart:async';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:provider/provider.dart';
import '../providers/app_provider.dart';
import '../models/gloss.dart';
import '../models/user_progress.dart';
import '../widgets/vocabulary_card.dart';
import '../widgets/gloss_detail_dialog.dart';

class VocabularyPage extends StatefulWidget {
  const VocabularyPage({super.key});

  @override
  State<VocabularyPage> createState() => _VocabularyPageState();
}

enum VocabSort { recent, aToZ, zToA, mastery, frequency }

class _VocabularyPageState extends State<VocabularyPage> {
  String _searchQuery = '';
  Timer? _debounceTimer;
  VocabSort _sortBy = VocabSort.recent;
  String _filterCategory = 'all';
  String _filterMastery = 'all';

  static const _categories = ['all', 'phrasal_verb', 'idiom', 'collocation', 'saying', 'slang'];
  static const _categoryLabels = ['全部', '动词短语', '习语', '搭配', '谚语', '俚语'];

  @override
  void dispose() {
    _debounceTimer?.cancel();
    super.dispose();
  }

  List<Gloss> _filterAndSort(List<Gloss> entries, AppProvider provider) {
    var filtered = entries.toList();

    // Filter by category
    if (_filterCategory != 'all') {
      filtered = filtered.where((e) => e.category == _filterCategory).toList();
    }

    // Filter by mastery
    if (_filterMastery != 'all') {
      final level = MasteryLevelExtension.fromIndex(
        ['newWord', 'learning', 'familiar', 'mastered'].indexOf(_filterMastery),
      );
      filtered = filtered.where((e) => provider.getMastery(e.word) == level).toList();
    }

    // Search
    if (_searchQuery.isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      filtered = filtered.where((e) {
        return e.word.toLowerCase().contains(q) ||
            e.meaning.toLowerCase().contains(q) ||
            e.example.toLowerCase().contains(q) ||
            e.synonyms.any((s) => s.toLowerCase().contains(q)) ||
            e.notes.toLowerCase().contains(q) ||
            (provider.getUserNote(e.word)).toLowerCase().contains(q);
      }).toList();
    }

    // Sort
    switch (_sortBy) {
      case VocabSort.aToZ:
        filtered.sort((a, b) => a.word.compareTo(b.word));
      case VocabSort.zToA:
        filtered.sort((a, b) => b.word.compareTo(a.word));
      case VocabSort.mastery:
        filtered.sort((a, b) {
          final ma = provider.getMastery(a.word).index;
          final mb = provider.getMastery(b.word).index;
          return mb.compareTo(ma); // high mastery first
        });
      case VocabSort.frequency:
        const freqOrder = {'high': 3, 'medium': 2, 'low': 1};
        filtered.sort((a, b) {
          final fa = freqOrder[a.frequency] ?? 0;
          final fb = freqOrder[b.frequency] ?? 0;
          return fb.compareTo(fa);
        });
      case VocabSort.recent:
      default:
        break; // keep insertion order
    }

    return filtered;
  }

  void _showDetail(Gloss g, AppProvider provider) {
    showDialog(
      context: context,
      builder: (ctx) => GlossDetailDialog(
        gloss: g,
        onDelete: () {
          setState(() {}); // refresh list after delete
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final entries = provider.glossCacheEntries;
    final theme = FluentTheme.of(context);

    final filtered = _filterAndSort(entries, provider);

    return ScaffoldPage(
      header: PageHeader(
        title: const Text('单词本'),
        commandBar: Text(
          '${entries.length} 个单词',
          style: TextStyle(color: theme.resources.textFillColorSecondary),
        ),
      ),
      content: Column(
        children: [
          // Toolbar: search + sort + category tabs
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    // Search box
                    SizedBox(
                      width: 220,
                      height: 32,
                      child: TextBox(
                        placeholder: '搜索单词、释义、例句...',
                        onChanged: (v) {
                          _debounceTimer?.cancel();
                          _debounceTimer = Timer(const Duration(milliseconds: 250), () {
                            setState(() => _searchQuery = v);
                          });
                        },
                        suffix: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: const [
                            Icon(FluentIcons.search, size: 14),
                            SizedBox(width: 4),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Sort dropdown
                    ComboBox<VocabSort>(
                      value: _sortBy,
                      items: const [
                        ComboBoxItem(value: VocabSort.recent, child: Text('最近添加')),
                        ComboBoxItem(value: VocabSort.aToZ, child: Text('A → Z')),
                        ComboBoxItem(value: VocabSort.zToA, child: Text('Z → A')),
                        ComboBoxItem(value: VocabSort.mastery, child: Text('掌握度')),
                        ComboBoxItem(value: VocabSort.frequency, child: Text('使用频率')),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _sortBy = v);
                      },
                    ),
                    const SizedBox(width: 8),
                    // Mastery filter
                    ComboBox<String>(
                      value: _filterMastery,
                      items: const [
                        ComboBoxItem(value: 'all', child: Text('全部掌握度')),
                        ComboBoxItem(value: 'newWord', child: Text('陌生')),
                        ComboBoxItem(value: 'learning', child: Text('学习中')),
                        ComboBoxItem(value: 'familiar', child: Text('熟悉')),
                        ComboBoxItem(value: 'mastered', child: Text('已掌握')),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _filterMastery = v);
                      },
                    ),
                    const Spacer(),
                    if (entries.isNotEmpty)
                      Button(
                        onPressed: () async {
                          final result = await showDialog<bool>(
                            context: context,
                            builder: (ctx) => ContentDialog(
                              title: const Text('清空单词本'),
                              content: Text('确定要清空所有 ${entries.length} 个单词缓存吗？学习记录不会丢失。'),
                              actions: [
                                Button(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
                                FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('清空')),
                              ],
                            ),
                          );
                          if (result == true) {
                            provider.reset();
                            if (mounted) setState(() {});
                          }
                        },
                        child: const Text('清空缓存'),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                // Category tabs
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: List.generate(_categories.length, (i) {
                      final cat = _categories[i];
                      final selected = _filterCategory == cat;
                      return Padding(
                        padding: const EdgeInsets.only(right: 4),
                        child: Button(
                          onPressed: () {
                            setState(() => _filterCategory = cat);
                          },
                          style: ButtonStyle(
                            padding: WidgetStatePropertyAll(const EdgeInsets.symmetric(horizontal: 10, vertical: 4)),
                            backgroundColor: WidgetStatePropertyAll(
                              selected
                                  ? theme.accentColor.withValues(alpha: 0.12)
                                  : Colors.transparent,
                            ),
                            foregroundColor: WidgetStatePropertyAll(
                              selected ? theme.accentColor : theme.resources.textFillColorSecondary,
                            ),
                            shape: WidgetStatePropertyAll(RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(4),
                            )),
                          ),
                          child: Text(_categoryLabels[i], style: const TextStyle(fontSize: 12)),
                        ),
                      );
                    }),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
          // Grid of cards
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(FluentIcons.book_answers, size: 48, color: theme.resources.textFillColorSecondary),
                        const SizedBox(height: 16),
                        Text(
                          entries.isEmpty ? '还没有缓存的单词' : '没有匹配的单词',
                          style: TextStyle(color: theme.resources.textFillColorSecondary, fontSize: 16),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          entries.isEmpty
                              ? '在练习中悬停单词即可自动缓存释义'
                              : '试试修改筛选条件或搜索词',
                          style: TextStyle(fontSize: 12, color: theme.resources.textFillColorTertiary),
                        ),
                      ],
                    ),
                  )
                : GridView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 240,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: 0.95,
                    ),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final g = filtered[index];
                      final progress = provider.getProgress(g.word);
                      return VocabularyCard(
                        gloss: g,
                        progress: progress,
                        onTap: () => _showDetail(g, provider),
                        onFavoriteToggle: () => provider.toggleFavorite(g.word),
                        onMasteryChanged: (level) => provider.setMastery(g.word, level),
                        onDelete: () {
                          provider.removeProgress(g.word);
                          setState(() {});
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
