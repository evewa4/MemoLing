import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show ThemeMode;
import 'package:shared_preferences/shared_preferences.dart';
import '../services/api_service.dart';
import '../services/remediate_queue.dart';
import '../services/storage_service.dart';
import '../models/gloss.dart';
import '../models/syntax.dart';
import '../models/user_progress.dart';

enum DifficultyMode { easy, normal, hard, custom }

class AppProvider extends ChangeNotifier {
  final ApiService _apiService = ApiService();

  String _sourceText = '';
  String _userTranslation = '';
  String _referenceTranslation = '';
  double _score = -1.0;
  String _scoreDetails = '';
  DifficultyMode _mode = DifficultyMode.easy;
  String _translationProvider = 'deepseek';
  bool _showWordHint = true;
  bool _showSyntaxHint = true;
  bool _showScoreDetails = true;
  SyntaxParse? _syntaxParse;
  bool _isLoading = false;
  String _lastMode = 'ai';
  ThemeMode _themeMode = ThemeMode.system;
  bool _backendAvailable = true;
  String _errorMessage = '';
  bool _debugMode = false;

  // Navigation
  int _currentPageIndex = 0;

  // Gloss: separate notifier to avoid full rebuild
  final Map<String, Gloss> _glossCache = {};
  String? _currentHoverWord;
  Gloss? _hoveredGloss;
  Offset? _tooltipPosition;

  // Global gloss fetch concurrency limiter
  int _glossFetching = 0;
  static const int _maxGlossConcurrent = 3;
  final Set<String> _glossInFlight = {};

  // 后台补救队列（懒加载）
  RemediateQueue? _remediateQueue;

  // User progress persistence
  final StorageService _storage = StorageService();
  final Map<String, UserProgress> _userProgress = {};

  // API config
  String _deepseekApiKey = '';
  String _deepseekBaseUrl = 'https://api.deepseek.com';
  String _qwenApiKey = '';
  String _qwenBaseUrl = 'https://dashscope.aliyuncs.com/compatible-mode';
  String _openaiApiKey = '';
  String _openaiBaseUrl = 'https://api.openai.com';
  String _customApiKey = '';
  String _customBaseUrl = '';
  String _customModel = '';

  // Getters
  String get sourceText => _sourceText;
  String get userTranslation => _userTranslation;
  String get referenceTranslation => _referenceTranslation;
  double get score => _score;
  String get scoreDetails => _scoreDetails;
  DifficultyMode get mode => _mode;
  String get translationProvider => _translationProvider;
  bool get showWordHint => _showWordHint;
  bool get showSyntaxHint => _showSyntaxHint;
  bool get showScoreDetails => _showScoreDetails;
  SyntaxParse? get syntaxParse => _syntaxParse;
  bool get isLoading => _isLoading;
  bool get hasScore => _score >= 0;
  String get lastMode => _lastMode;
  ThemeMode get themeMode => _themeMode;
  bool get backendAvailable => _backendAvailable;
  String get errorMessage => _errorMessage;
  bool get hasError => _errorMessage.isNotEmpty;
  bool get debugMode => _debugMode;

  Gloss? get hoveredGloss => _hoveredGloss;
  Offset? get tooltipPosition => _tooltipPosition;

  String get deepseekApiKey => _deepseekApiKey;
  String get deepseekBaseUrl => _deepseekBaseUrl;
  String get qwenApiKey => _qwenApiKey;
  String get qwenBaseUrl => _qwenBaseUrl;
  String get openaiApiKey => _openaiApiKey;
  String get openaiBaseUrl => _openaiBaseUrl;
  String get customApiKey => _customApiKey;
  String get customBaseUrl => _customBaseUrl;
  String get customModel => _customModel;

  // Navigation getters/setters
  int get currentPageIndex => _currentPageIndex;
  void setCurrentPageIndex(int i) { _currentPageIndex = i; notifyListeners(); }

  // Gloss cache getters
  int get glossCacheCount => _glossCache.length;
  List<Gloss> get glossCacheEntries => _glossCache.values.toList();

  /// Lookup the current cached gloss for a word (null if not cached).
  /// Used by widget-level listeners (e.g. WordTooltipWrapper) to pick up
  /// contextual AI upgrades triggered by [fetchGlossStatic] in the background.
  Gloss? getCachedGloss(String word) => _glossCache[word];

  bool get shouldShowWordHint {
    if (_mode == DifficultyMode.hard) return false;
    if (_mode == DifficultyMode.custom) return _showWordHint;
    return _mode == DifficultyMode.easy;
  }

  bool get shouldShowSyntaxHint {
    if (_mode == DifficultyMode.hard) return false;
    if (_mode == DifficultyMode.custom) return _showSyntaxHint;
    return _mode == DifficultyMode.normal;
  }

  bool get shouldShowScoreDetails {
    if (_mode == DifficultyMode.hard) return false;
    if (_mode == DifficultyMode.custom) return _showScoreDetails;
    return true;
  }

  AppProvider() {
    _loadPreferences();
    _remediateQueue = RemediateQueue(
      apiService: _apiService,
      cacheGetter: () => _glossCache,
      cacheSetter: (word, gloss) {
        _glossCache[word] = gloss;
        // 通知监听者，让仍在显示的 Tooltip 可以刷新（但避免全量重建）
        notifyListeners();
      },
      configGetter: _getProviderConfig,
      isOfflineGetter: () => false,
    );
  }

  Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    _showWordHint = prefs.getBool('showWordHint') ?? true;
    _showSyntaxHint = prefs.getBool('showSyntaxHint') ?? true;
    _showScoreDetails = prefs.getBool('showScoreDetails') ?? true;
    _mode = DifficultyMode.values[prefs.getInt('difficultyMode') ?? 0];
    _deepseekApiKey = prefs.getString('deepseekApiKey') ?? '';
    _deepseekBaseUrl = prefs.getString('deepseekBaseUrl') ?? 'https://api.deepseek.com';
    _qwenApiKey = prefs.getString('qwenApiKey') ?? '';
    _qwenBaseUrl = prefs.getString('qwenBaseUrl') ?? 'https://dashscope.aliyuncs.com/compatible-mode';
    _openaiApiKey = prefs.getString('openaiApiKey') ?? '';
    _openaiBaseUrl = prefs.getString('openaiBaseUrl') ?? 'https://api.openai.com';
    _customApiKey = prefs.getString('customApiKey') ?? '';
    _customBaseUrl = prefs.getString('customBaseUrl') ?? '';
    _customModel = prefs.getString('customModel') ?? '';
    _translationProvider = prefs.getString('translationProvider') ?? 'deepseek';
    _themeMode = ThemeMode.values[prefs.getInt('theme_mode') ?? 2]; // default system (index 2)
    // Load user progress
    _loadUserProgress();
    notifyListeners();
    // Fetch debug status from backend
    fetchDebugStatus();
  }

  Future<void> _savePreferences() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('showWordHint', _showWordHint);
    await prefs.setBool('showSyntaxHint', _showSyntaxHint);
    await prefs.setBool('showScoreDetails', _showScoreDetails);
    await prefs.setInt('difficultyMode', _mode.index);
    await prefs.setString('deepseekApiKey', _deepseekApiKey);
    await prefs.setString('deepseekBaseUrl', _deepseekBaseUrl);
    await prefs.setString('qwenApiKey', _qwenApiKey);
    await prefs.setString('qwenBaseUrl', _qwenBaseUrl);
    await prefs.setString('openaiApiKey', _openaiApiKey);
    await prefs.setString('openaiBaseUrl', _openaiBaseUrl);
    await prefs.setString('customApiKey', _customApiKey);
    await prefs.setString('customBaseUrl', _customBaseUrl);
    await prefs.setString('customModel', _customModel);
    await prefs.setString('translationProvider', _translationProvider);
    await prefs.setInt('theme_mode', _themeMode.index);
  }

  void setSourceText(String text) {
    _sourceText = text;
    notifyListeners();
  }

  void setUserTranslation(String text) {
    _userTranslation = text;
    notifyListeners();
  }

  void setMode(DifficultyMode mode) {
    _mode = mode;
    _savePreferences();
    if (_mode == DifficultyMode.normal || _mode == DifficultyMode.easy) {
      if (_sourceText.isNotEmpty) _parseSyntax();
    }
    notifyListeners();
  }

  void setTranslationProvider(String provider) {
    _translationProvider = provider;
    _savePreferences();
    notifyListeners();
  }

  void setDeepseekApiKey(String key) { _deepseekApiKey = key; _savePreferences(); }
  void setDeepseekBaseUrl(String url) { _deepseekBaseUrl = url; _savePreferences(); }
  void setQwenApiKey(String key) { _qwenApiKey = key; _savePreferences(); }
  void setQwenBaseUrl(String url) { _qwenBaseUrl = url; _savePreferences(); }
  void setOpenaiApiKey(String key) { _openaiApiKey = key; _savePreferences(); }
  void setOpenaiBaseUrl(String url) { _openaiBaseUrl = url; _savePreferences(); }
  void setCustomApiKey(String key) { _customApiKey = key; _savePreferences(); }
  void setCustomBaseUrl(String url) { _customBaseUrl = url; _savePreferences(); }
  void setCustomModel(String model) { _customModel = model; _savePreferences(); }

  void toggleWordHint(bool value) { _showWordHint = value; _savePreferences(); notifyListeners(); }
  void toggleSyntaxHint(bool value) { _showSyntaxHint = value; _savePreferences(); notifyListeners(); }
  void toggleScoreDetails(bool value) { _showScoreDetails = value; _savePreferences(); notifyListeners(); }

  void toggleTheme(ThemeMode mode) { _themeMode = mode; _savePreferences(); notifyListeners(); }
  void toggleThemeMode() { _themeMode = _themeMode == ThemeMode.light ? ThemeMode.dark : ThemeMode.light; _savePreferences(); notifyListeners(); }

  void setBackendAvailable(bool v) { _backendAvailable = v; notifyListeners(); }

  void clearError() { _errorMessage = ''; notifyListeners(); }

  Future<void> toggleDebugMode(bool enabled) async {
    _debugMode = enabled;
    notifyListeners();
    try {
      await _apiService.setDebugMode(enabled);
    } catch (_) {}
  }

  Future<void> fetchDebugStatus() async {
    try {
      final result = await _apiService.getDebugStatus();
      _debugMode = result;
      notifyListeners();
    } catch (_) {}
  }

  Map<String, String> _getProviderConfig() {
    switch (_translationProvider) {
      case 'deepseek':
        return {'base_url': _deepseekBaseUrl, 'api_key': _deepseekApiKey, 'model': 'deepseek-chat'};
      case 'qwen':
        return {'base_url': _qwenBaseUrl, 'api_key': _qwenApiKey, 'model': 'qwen-plus'};
      case 'openai':
        return {'base_url': _openaiBaseUrl, 'api_key': _openaiApiKey, 'model': 'gpt-3.5-turbo'};
      case 'custom':
        return {'base_url': _customBaseUrl, 'api_key': _customApiKey, 'model': _customModel};
      default:
        return {'base_url': '', 'api_key': '', 'model': ''};
    }
  }

  Future<void> getReferenceTranslation() async {
    if (_sourceText.isEmpty) return;
    _errorMessage = '';
    _isLoading = true;
    notifyListeners();

    try {
      final config = _getProviderConfig();
      final result = await _apiService.translate(
        text: _sourceText,
        sourceLang: 'auto',
        targetLang: 'zh',
        provider: _translationProvider,
        providerBaseUrl: config['base_url'] ?? '',
        apiKey: config['api_key'] ?? '',
        model: config['model'] ?? '',
        offline: false,
      );

      _referenceTranslation = result['translated_text'] ?? '';
      _lastMode = result['mode'] ?? 'ai';
    } catch (e) {
      _errorMessage = '翻译服务不可用，请检查后端连接或API配置';
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<void> getScore() async {
    if (_referenceTranslation.isEmpty || _userTranslation.isEmpty) return;
    _errorMessage = '';
    _isLoading = true;
    notifyListeners();

    try {
      final config = _getProviderConfig();
      final result = await _apiService.score(
        reference: _referenceTranslation,
        candidate: _userTranslation,
        method: 'llm',
        providerBaseUrl: config['base_url'] ?? '',
        apiKey: config['api_key'] ?? '',
        model: config['model'] ?? '',
        offline: false,
      );

      _score = (result['score'] as num?)?.toDouble() ?? 0.0;
      _scoreDetails = result['details'] ?? '';
      _lastMode = result['mode'] ?? 'ai';
    } catch (e) {
      _errorMessage = '评分服务不可用';
    }

    _isLoading = false;
    notifyListeners();
  }

  // Gloss: only notify gloss-specific listeners
  Future<void> fetchGloss(String word) async {
    if (word.isEmpty || _currentHoverWord == word) return;
    _currentHoverWord = word;

    if (_glossCache.containsKey(word)) {
      _hoveredGloss = _glossCache[word];
      notifyListeners();
      return;
    }

    final config = _getProviderConfig();
    final gloss = await _apiService.getGloss(
      word, 'en',
      providerBaseUrl: config['base_url'] ?? '',
      apiKey: config['api_key'] ?? '',
      model: config['model'] ?? '',
    );
    _glossCache[word] = gloss;
    if (_currentHoverWord == word) {
      _hoveredGloss = gloss;
      notifyListeners();
    }
  }

  // Static fetch - returns Gloss without triggering notifyListeners (for tooltip widgets)
  // Includes concurrency limiting to prevent flooding the API on rapid mouse movement.
  // Strategy:
  //   1) Fast path: getGloss() returns dict hit (no AI) or unknown (AI fallback)
  //   2) If a sentence is available, immediately fire a background
  //      getGlossRemediateForced() to get the *contextually correct* meaning
  //      (this ignores the generic dict sense, so polysemous words get the
  //      right meaning for the current sentence).
  //   3) When the contextual answer arrives, overwrite the cache entry and
  //      notify listeners so any open tooltip can re-render.
  Future<Gloss> fetchGlossStatic(String word) async {
    if (word.isEmpty) {
      return Gloss(word: word, partOfSpeech: 'unknown', meaning: '未知', phraseUsage: '', example: '');
    }
    if (_glossCache.containsKey(word)) {
      return _glossCache[word]!;
    }
    // Skip if already being fetched by another tooltip
    if (_glossInFlight.contains(word)) {
      // Wait for the in-flight request to complete
      for (int i = 0; i < 50; i++) {
        await Future.delayed(const Duration(milliseconds: 100));
        if (_glossCache.containsKey(word)) return _glossCache[word]!;
        if (!_glossInFlight.contains(word)) break;
      }
      // Fallback: return unknown if still not available
      return _glossCache[word] ?? Gloss(word: word, partOfSpeech: 'unknown', meaning: '未知', phraseUsage: '', example: '');
    }
    // Throttle: wait if too many concurrent requests
    while (_glossFetching >= _maxGlossConcurrent) {
      await Future.delayed(const Duration(milliseconds: 50));
    }
    _glossFetching++;
    _glossInFlight.add(word);
    try {
      final config = _getProviderConfig();
      final gloss = await _apiService.getGloss(
        word, 'en',
        providerBaseUrl: config['base_url'] ?? '',
        apiKey: config['api_key'] ?? '',
        model: config['model'] ?? '',
      );
      _glossCache[word] = gloss;
      // 触发补救：把同句未缓存词一起预热（unknown 时尤其有价值）
      if (gloss.isUnknown && _sourceText.isNotEmpty) {
        _remediateQueue?.enqueueSentence(_sourceText);
      }
      // NEW: always schedule a contextual lookup in background when we have
      // a sentence, so dict-matched polysemous words get upgraded to the
      // sentence-correct meaning without blocking the hover.
      if (_sourceText.isNotEmpty && _sourceText.trim() != word) {
        _scheduleContextualLookup(word);
      }
      return gloss;
    } finally {
      _glossFetching--;
      _glossInFlight.remove(word);
    }
  }

  /// Fire-and-forget contextual lookup. Throttled to one in-flight per
  /// source text to avoid hammering the API.
  String? _contextualInFlightSentence;
  void _scheduleContextualLookup(String word) {
    final sentence = _sourceText;
    if (sentence.isEmpty) return;
    // Only one contextual fetch at a time per source text
    if (_contextualInFlightSentence == sentence) return;
    _contextualInFlightSentence = sentence;
    () async {
      try {
        // Wait briefly so we don't fire on every single hover
        await Future.delayed(const Duration(milliseconds: 250));
        final config = _getProviderConfig();
        // Skip if API key is empty - no point forcing AI
        if ((config['api_key'] ?? '').isEmpty) return;
        final contextual = await _apiService.getGlossRemediateForced(
          word: word,
          sentence: sentence,
          providerBaseUrl: config['base_url'] ?? '',
          apiKey: config['api_key'] ?? '',
          model: config['model'] ?? '',
        );
        // Only overwrite if we got a real result (not the failure placeholder)
        if (!contextual.isUnknown && contextual.meaning != '上下文查询失败') {
          final prev = _glossCache[word];
          _glossCache[word] = contextual;
          // Notify only when the entry actually changed (so tooltips refresh)
          if (prev == null || prev.meaning != contextual.meaning) {
            notifyListeners();
          }
        }
      } catch (_) {
        // Swallow - the dict result is still on screen
      } finally {
        _contextualInFlightSentence = null;
      }
    }();
  }

  void updateTooltipPosition(Offset position) {
    _tooltipPosition = position;
    // Don't call notifyListeners for position-only updates
  }

  void clearHoveredGloss() {
    _hoveredGloss = null;
    _currentHoverWord = null;
    _tooltipPosition = null;
    notifyListeners();
  }

  Future<void> _parseSyntax() async {
    if (_sourceText.isEmpty) return;
    _syntaxParse = await _apiService.parseSyntax(_sourceText);
    notifyListeners();
  }

  Future<void> parseSyntax() async => _parseSyntax();

  // ── User progress (mastery / favorite / notes) ──

  Future<void> _loadUserProgress() async {
    final loaded = await _storage.loadUserProgress();
    _userProgress.addAll(loaded);
  }

  Map<String, UserProgress> get userProgress => Map.unmodifiable(_userProgress);
  UserProgress? getProgress(String word) => _userProgress[word];

  MasteryLevel getMastery(String word) =>
      _userProgress[word]?.mastery ?? MasteryLevel.newWord;

  bool isFavorite(String word) =>
      _userProgress[word]?.isFavorite ?? false;

  String getUserNote(String word) =>
      _userProgress[word]?.userNote ?? '';

  Future<void> setMastery(String word, MasteryLevel level) async {
    await _storage.setMastery(word, level);
    final existing = _userProgress[word];
    _userProgress[word] = (existing ?? UserProgress(word: word)).copyWith(
      mastery: level,
      lastReviewed: DateTime.now(),
      reviewCount: (existing?.reviewCount ?? 0) + 1,
    );
    notifyListeners();
  }

  Future<void> toggleFavorite(String word) async {
    await _storage.toggleFavorite(word);
    final existing = _userProgress[word];
    _userProgress[word] = (existing ?? UserProgress(word: word)).copyWith(
      isFavorite: !(existing?.isFavorite ?? false),
    );
    notifyListeners();
  }

  Future<void> setUserNote(String word, String note) async {
    await _storage.setUserNote(word, note);
    final existing = _userProgress[word];
    _userProgress[word] = (existing ?? UserProgress(word: word)).copyWith(userNote: note);
    notifyListeners();
  }

  Future<void> removeProgress(String word) async {
    await _storage.removeProgress(word);
    _userProgress.remove(word);
    notifyListeners();
  }

  Future<void> clearAllProgress() async {
    await _storage.clearAll();
    _userProgress.clear();
    notifyListeners();
  }

  void reset() {
    _sourceText = '';
    _userTranslation = '';
    _referenceTranslation = '';
    _score = -1.0;
    _scoreDetails = '';
    _hoveredGloss = null;
    _syntaxParse = null;
    _currentHoverWord = null;
    _tooltipPosition = null;
    notifyListeners();
  }
}
