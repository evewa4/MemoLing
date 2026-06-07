import 'dart:async';
import '../models/gloss.dart';
import 'api_service.dart';

/// 后台补救队列：当用户 hover 单词拿到 unknown 时，
/// 把同句中所有未缓存的单词以限流方式调用 AI 补救，
/// 写入本地缓存以便下次命中。
class RemediateQueue {
  final ApiService apiService;
  final Map<String, Gloss> Function() cacheGetter;
  final void Function(String word, Gloss gloss) cacheSetter;
  final Map<String, String> Function() configGetter;
  final bool Function() isOfflineGetter;

  static const int _maxConcurrent = 3;
  static const int _maxPerSentence = 10;
  int _running = 0;
  bool _busy = false;
  final Set<String> _inFlight = <String>{};

  // 常见停用词（与后端 parse_syntax 同步：不在这些词上发起补救）
  static const _stopWords = <String>{
    // 冠词
    'a', 'an', 'the', 'this', 'that', 'these', 'those',
    'my', 'your', 'his', 'her', 'its', 'our', 'their',
    // 介词
    'in', 'on', 'at', 'to', 'for', 'with', 'by', 'from', 'of',
    'about', 'into', 'through', 'over', 'under', 'between',
    'after', 'before',
    // 连词
    'and', 'but', 'or', 'so', 'yet', 'because', 'although',
    'while', 'if', 'when', 'which', 'who', 'whom', 'whose',
    // 代词
    'i', 'you', 'he', 'she', 'it', 'we', 'they',
    'me', 'him', 'us', 'them',
    // 助动词
    'is', 'am', 'are', 'was', 'were', 'be', 'been', 'being',
    'have', 'has', 'had', 'do', 'does', 'did',
    'will', 'would', 'shall', 'should', 'can', 'could', 'may', 'might', 'must',
  };

  RemediateQueue({
    required this.apiService,
    required this.cacheGetter,
    required this.cacheSetter,
    required this.configGetter,
    required this.isOfflineGetter,
  });

  /// 入队一句话的补救任务。
  /// - 提取句中所有词（小写、去标点）
  /// - 过滤停用词与已缓存词
  /// - 限制最多 _maxPerSentence 个
  /// - 通过 _throttle 限流调用 getGlossRemediate
  Future<void> enqueueSentence(String sentence) async {
    if (sentence.trim().isEmpty) return;
    if (isOfflineGetter()) return;
    if (_busy) return; // 避免在多 Tooltip 同时触发时反复入队
    _busy = true;

    try {
      final candidates = _extractWords(sentence);
      final uncached = candidates
          .where((w) => !cacheGetter().containsKey(w))
          .toSet()
          .take(_maxPerSentence);

      for (final word in uncached) {
        // 跳过缓存里已经被填过（可能在另一处并发补救过）
        if (cacheGetter().containsKey(word)) continue;
        // 用一个"哨兵"占位，避免下次再触发
        cacheSetter(word, Gloss(
          word: word,
          partOfSpeech: 'unknown',
          meaning: '查询中...',
          phraseUsage: '',
          example: '',
        ));
        await _throttle(() => _remediateOne(word, sentence));
      }
    } finally {
      _busy = false;
    }
  }

  Future<void> _throttle(Future<void> Function() task) async {
    // 简单轮询等待，最长不阻塞入队方
    while (_running >= _maxConcurrent) {
      await Future.delayed(const Duration(milliseconds: 80));
    }
    _running++;
    try {
      await task();
    } finally {
      _running--;
    }
  }

  Future<void> _remediateOne(String word, String sentence) async {
    try {
      final config = configGetter();
      final gloss = await apiService.getGlossRemediate(
        word: word,
        sentence: sentence,
        providerBaseUrl: config['base_url'] ?? '',
        apiKey: config['api_key'] ?? '',
        model: config['model'] ?? '',
      );
      // 写入或覆盖缓存（包括 unknown 状态，避免重复补救同一词）
      cacheSetter(word, gloss);
    } finally {
      _inFlight.remove(word);
    }
  }

  List<String> _extractWords(String sentence) {
    return sentence
        .toLowerCase()
        .split(RegExp(r'[^a-z0-9]+'))
        .where((w) => w.isNotEmpty && w.length > 1 && !_stopWords.contains(w))
        .toList();
  }
}
