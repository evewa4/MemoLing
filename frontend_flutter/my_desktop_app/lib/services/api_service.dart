import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/gloss.dart';
import '../models/syntax.dart';

class ApiService {
  static const String serverUrl = 'http://localhost:3000';

  Future<Map<String, dynamic>> translate({
    required String text,
    required String sourceLang,
    required String targetLang,
    required String provider,
    String providerBaseUrl = '',
    String apiKey = '',
    String model = '',
    bool offline = false,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$serverUrl/translate'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'text': text,
          'source_lang': sourceLang,
          'target_lang': targetLang,
          'provider': provider,
          'base_url': providerBaseUrl,
          'api_key': apiKey,
          'model': model,
          'offline': offline,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return {
          'translated_text': data['translated_text'] ?? '',
          'mode': data['mode'] ?? 'ai',
        };
      }
      throw Exception('Translation failed: ${response.statusCode}');
    } catch (e) {
      return {
        'translated_text': '【模拟翻译】$text',
        'mode': 'fallback',
      };
    }
  }

  Future<Map<String, dynamic>> score({
    required String reference,
    required String candidate,
    required String method,
    String providerBaseUrl = '',
    String apiKey = '',
    String model = '',
    bool offline = false,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$serverUrl/score'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'reference': reference,
          'candidate': candidate,
          'method': method,
          'base_url': providerBaseUrl,
          'api_key': apiKey,
          'model': model,
          'offline': offline,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return {
          'score': data['score'] ?? 0.0,
          'details': data['details'] ?? '',
          'mode': data['mode'] ?? 'ai',
        };
      }
      throw Exception('Scoring failed: ${response.statusCode}');
    } catch (e) {
      return {'score': 0.0, 'details': '评分服务不可用，请检查后端连接', 'mode': 'fallback'};
    }
  }

  Future<Gloss> getGloss(String word, String lang, {String providerBaseUrl = '', String apiKey = '', String model = ''}) async {
    try {
      final response = await http.post(
        Uri.parse('$serverUrl/gloss'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'word': word,
          'lang': lang,
          'base_url': providerBaseUrl,
          'api_key': apiKey,
          'model': model,
        }),
      );

      if (response.statusCode == 200) {
        return Gloss.fromJson(jsonDecode(response.body));
      }
      throw Exception('Gloss lookup failed');
    } catch (e) {
      return Gloss(
        word: word,
        partOfSpeech: 'unknown',
        meaning: '未知词汇',
        phraseUsage: '',
        example: 'No example available.',
      );
    }
  }

  // 带句子上下文的 gloss 补救调用
  Future<Gloss> getGlossRemediate({
    required String word,
    required String sentence,
    String providerBaseUrl = '',
    String apiKey = '',
    String model = '',
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$serverUrl/gloss/remediate'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'word': word,
          'sentence': sentence,
          'lang': 'en',
          'base_url': providerBaseUrl,
          'api_key': apiKey,
          'model': model,
        }),
      );

      if (response.statusCode == 200) {
        return Gloss.fromJson(jsonDecode(response.body));
      }
      throw Exception('Gloss remediate failed: ${response.statusCode}');
    } catch (e) {
      return Gloss(
        word: word,
        partOfSpeech: 'unknown',
        meaning: '未知词汇',
        phraseUsage: '',
        example: 'No example available.',
      );
    }
  }

  /// Context-aware gloss that *forces* AI to disambiguate by sentence,
  /// ignoring the dictionary fast-path and the on-disk cache.
  /// Used by the easy-mode hover so that the meaning shown matches the
  /// current sentence, not a generic first-dictionary sense.
  Future<Gloss> getGlossRemediateForced({
    required String word,
    required String sentence,
    String providerBaseUrl = '',
    String apiKey = '',
    String model = '',
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$serverUrl/gloss/remediate'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'word': word,
          'sentence': sentence,
          'lang': 'en',
          'base_url': providerBaseUrl,
          'api_key': apiKey,
          'model': model,
          'force_ai': true,
        }),
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        return Gloss.fromJson(jsonDecode(response.body));
      }
      throw Exception('Gloss remediate forced failed: ${response.statusCode}');
    } catch (e) {
      return Gloss(
        word: word,
        partOfSpeech: 'unknown',
        meaning: '上下文查询失败',
        phraseUsage: '',
        example: '',
      );
    }
  }

  Future<SyntaxParse> parseSyntax(String sentence) async {
    try {
      final response = await http.post(
        Uri.parse('$serverUrl/parse_syntax'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'sentence': sentence}),
      );

      if (response.statusCode == 200) {
        return SyntaxParse.fromJson(jsonDecode(response.body));
      }
      throw Exception('Syntax parsing failed');
    } catch (e) {
      return SyntaxParse(tokens: [], relations: []);
    }
  }

  Future<Map<String, dynamic>> testConnection({
    required String apiKey,
    required String model,
    String providerBaseUrl = '',
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$serverUrl/test_connection'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'base_url': providerBaseUrl,
          'api_key': apiKey,
          'model': model,
        }),
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      }
      return {'success': false, 'message': '后端返回错误 ${response.statusCode}', 'latency_ms': 0};
    } catch (e) {
      return {'success': false, 'message': '无法连接后端服务: $e', 'latency_ms': 0};
    }
  }

  /// Request graceful shutdown of the backend server
  Future<void> shutdown() async {
    try {
      await http.post(
        Uri.parse('$serverUrl/shutdown'),
        headers: {'Content-Type': 'application/json'},
      ).timeout(const Duration(milliseconds: 500));
    } catch (_) {
      // Backend may already be down, ignore
    }
  }

  /// Toggle debug mode on the backend (enables detailed logging to log/ directory)
  Future<void> setDebugMode(bool enabled) async {
    try {
      await http.post(
        Uri.parse('$serverUrl/debug/toggle'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'enabled': enabled}),
      ).timeout(const Duration(milliseconds: 3000));
    } catch (_) {}
  }

  /// Get current debug mode status from the backend
  Future<bool> getDebugStatus() async {
    try {
      final response = await http.post(
        Uri.parse('$serverUrl/debug/status'),
        headers: {'Content-Type': 'application/json'},
      ).timeout(const Duration(milliseconds: 2000));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['debug_mode'] == true;
      }
    } catch (_) {}
    return false;
  }

  /// Fetch the last N lines of the backend log file
  Future<List<String>> getDebugLogs({int tail = 200}) async {
    try {
      final response = await http.post(
        Uri.parse('$serverUrl/debug/logs'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'tail': tail}),
      ).timeout(const Duration(milliseconds: 3000));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return List<String>.from(data['lines'] ?? []);
      }
    } catch (_) {}
    return [];
  }
}
