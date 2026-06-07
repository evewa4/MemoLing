import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show ThemeMode;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_acrylic/flutter_acrylic.dart' as acrylic;
import '../services/api_service.dart';
import '../services/remediate_queue.dart';
import '../models/gloss.dart';
import '../models/syntax.dart';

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
  double _blurSigma = 15.0;
  double _frostOpacity = 0.7;
  bool _frostEnabled = true;
  bool _backendAvailable = true;
  String _errorMessage = '';

  // Gloss: separate notifier to avoid full rebuild
  final Map<String, Gloss> _glossCache = {};
  String? _currentHoverWord;
  Gloss? _hoveredGloss;
  Offset? _tooltipPosition;

  // 后台补救队列（懒加载）
  RemediateQueue? _remediateQueue;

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
  double get blurSigma => _blurSigma;
  double get frostOpacity => _frostOpacity;
  bool get frostEnabled => _frostEnabled;
  bool get backendAvailable => _backendAvailable;
  String get errorMessage => _errorMessage;
  bool get hasError => _errorMessage.isNotEmpty;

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
    _blurSigma = prefs.getDouble('blurSigma') ?? 15.0;
    _frostOpacity = prefs.getDouble('frostOpacity') ?? 0.7;
    _frostEnabled = prefs.getBool('frostEnabled') ?? true;
    notifyListeners();
    _updateWindowEffect();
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
    await prefs.setDouble('blurSigma', _blurSigma);
    await prefs.setDouble('frostOpacity', _frostOpacity);
    await prefs.setBool('frostEnabled', _frostEnabled);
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
  void setBlurSigma(double value) { _blurSigma = value; _savePreferences(); notifyListeners(); }
  void setFrostOpacity(double value) { _frostOpacity = value; _savePreferences(); _updateWindowEffect(); notifyListeners(); }
  void setFrostEnabled(bool value) { _frostEnabled = value; _savePreferences(); _updateWindowEffect(); notifyListeners(); }
  void toggleThemeMode() { _themeMode = _themeMode == ThemeMode.light ? ThemeMode.dark : ThemeMode.light; _savePreferences(); _updateWindowEffect(); notifyListeners(); }

  void setBackendAvailable(bool v) { _backendAvailable = v; notifyListeners(); }

  void clearError() { _errorMessage = ''; notifyListeners(); }

  Future<void> _updateWindowEffect() async {
    try {
      final isDark = _themeMode == ThemeMode.dark;
      if (!_frostEnabled) {
        // Solid opaque background when frost is disabled
        final color = isDark
            ? const Color(0xFF1C1B1F)
            : const Color(0xFFFDFBFF);
        await acrylic.Window.setEffect(
          effect: acrylic.WindowEffect.solid,
          color: color,
        );
        return;
      }
      // Light mode: higher alpha for bright white; Dark mode: moderate alpha for deep black
      final alpha = isDark
          ? (_frostOpacity * 220).round().clamp(0, 255)
          : (_frostOpacity * 240).round().clamp(0, 255);
      final color = isDark
          ? Color.fromARGB(alpha, 10, 10, 15)
          : Color.fromARGB(alpha, 250, 250, 255);
      await acrylic.Window.setEffect(
        effect: acrylic.WindowEffect.acrylic,
        color: color,
      );
    } catch (_) {
      // Acrylic not supported on this OS version, ignore
    }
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
  Future<Gloss> fetchGlossStatic(String word) async {
    if (word.isEmpty) {
      return Gloss(word: word, partOfSpeech: 'unknown', meaning: '未知', phraseUsage: '', example: '');
    }
    if (_glossCache.containsKey(word)) {
      return _glossCache[word]!;
    }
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
    return gloss;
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
