import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

enum AiProvider { gemini, openai, anthropic, custom }

class AiConfig {
  final AiProvider provider;
  final String model;
  final String apiKey;
  final String customBaseUrl;

  const AiConfig({
    this.provider = AiProvider.gemini,
    this.model = 'gemini-2.5-flash',
    this.apiKey = '',
    this.customBaseUrl = 'https://api.openai.com/v1',
  });
}

class AiService {
  static const _storage = FlutterSecureStorage();
  static const _kKey = 'sbai_api_key';
  static const _kProvider = 'sbai_provider';
  static const _kModel = 'sbai_model';
  static const _kBaseUrl = 'sbai_base_url';

  static Future<void> saveConfig(AiConfig config) async {
    await _storage.write(key: _kKey, value: config.apiKey);
    await _storage.write(key: _kProvider, value: config.provider.name);
    await _storage.write(key: _kModel, value: config.model);
    await _storage.write(key: _kBaseUrl, value: config.customBaseUrl);
  }

  static Future<AiConfig> loadConfig() async {
    final key = await _storage.read(key: _kKey) ?? '';
    final provStr = await _storage.read(key: _kProvider) ?? 'gemini';
    final model = await _storage.read(key: _kModel) ?? 'gemini-2.5-flash';
    final baseUrl =
        await _storage.read(key: _kBaseUrl) ?? 'https://api.openai.com/v1';
    final provider = AiProvider.values.firstWhere(
      (e) => e.name == provStr,
      orElse: () => AiProvider.gemini,
    );
    return AiConfig(
      provider: provider,
      model: model,
      apiKey: key,
      customBaseUrl: baseUrl,
    );
  }

  static Future<String> askBoardAssistant({
    required String prompt,
    String boardTextContext = '',
    Uint8List? boardSnapshotPng,
  }) async {
    final config = await loadConfig();
    if (config.apiKey.trim().isEmpty) {
      return 'يرجى إضافة مفتاح API في إعدادات الذكاء الاصطناعي أولاً لتفعيل المساعد الذكي.';
    }

    final fullPrompt = boardTextContext.isEmpty
        ? prompt
        : 'محتوى السبورة الحالي:\n$boardTextContext\n\nالطلب:\n$prompt';

    switch (config.provider) {
      case AiProvider.gemini:
        return _callGemini(config, fullPrompt, boardSnapshotPng);
      case AiProvider.openai:
      case AiProvider.custom:
        return _callOpenAiCompatible(config, fullPrompt, boardSnapshotPng);
      case AiProvider.anthropic:
        return _callAnthropic(config, fullPrompt, boardSnapshotPng);
    }
  }

  static Future<String> _callGemini(
      AiConfig config, String prompt, Uint8List? imagePng) async {
    final uri = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/${config.model}:generateContent?key=${config.apiKey}',
    );
    final parts = <Map<String, dynamic>>[
      {'text': prompt},
    ];
    if (imagePng != null) {
      parts.add({
        'inlineData': {
          'mimeType': 'image/png',
          'data': base64Encode(imagePng),
        }
      });
    }
    final res = await http.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'contents': [
          {'parts': parts}
        ]
      }),
    );
    if (res.statusCode >= 200 && res.statusCode < 300) {
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final candidates = data['candidates'] as List<dynamic>?;
      if (candidates != null && candidates.isNotEmpty) {
        final content = candidates.first['content']['parts'] as List<dynamic>;
        return content.map((p) => p['text'] ?? '').join('\n');
      }
    }
    return 'خطأ من Gemini (${res.statusCode}): ${res.body}';
  }

  static Future<String> _callOpenAiCompatible(
      AiConfig config, String prompt, Uint8List? imagePng) async {
    final base = config.customBaseUrl.replaceAll(RegExp(r'/+$'), '');
    final uri = Uri.parse('$base/chat/completions');
    final content = <Map<String, dynamic>>[
      {'type': 'text', 'text': prompt},
    ];
    if (imagePng != null) {
      content.add({
        'type': 'image_url',
        'image_url': {'url': 'data:image/png;base64,${base64Encode(imagePng)}'},
      });
    }
    final res = await http.post(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer ${config.apiKey}',
      },
      body: jsonEncode({
        'model': config.model,
        'messages': [
          {'role': 'user', 'content': content}
        ],
      }),
    );
    if (res.statusCode >= 200 && res.statusCode < 300) {
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      return data['choices'][0]['message']['content'] as String;
    }
    return 'خطأ من المزود (${res.statusCode}): ${res.body}';
  }

  static Future<String> _callAnthropic(
      AiConfig config, String prompt, Uint8List? imagePng) async {
    final uri = Uri.parse('https://api.anthropic.com/v1/messages');
    final content = <Map<String, dynamic>>[];
    if (imagePng != null) {
      content.add({
        'type': 'image',
        'source': {
          'type': 'base64',
          'media_type': 'image/png',
          'data': base64Encode(imagePng),
        }
      });
    }
    content.add({'type': 'text', 'text': prompt});
    final res = await http.post(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'x-api-key': config.apiKey,
        'anthropic-version': '2023-06-01',
      },
      body: jsonEncode({
        'model': config.model,
        'max_tokens': 2048,
        'messages': [
          {'role': 'user', 'content': content}
        ],
      }),
    );
    if (res.statusCode >= 200 && res.statusCode < 300) {
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      return (data['content'] as List<dynamic>)
          .map((c) => c['text'] ?? '')
          .join('\n');
    }
    return 'خطأ من Anthropic (${res.statusCode}): ${res.body}';
  }
}
