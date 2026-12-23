import 'package:dio/dio.dart';

import '../utils/logger.dart';
import '../utils/storage.dart';

/// 大模型配置（OpenAI 兼容的 Chat Completions 接口）
class AiConfig {
  static const _urlKey = 'ai_url';
  static const _keyKey = 'ai_key';
  static const _modelKey = 'ai_model';
  static const _enableKey = 'enable_ai_answer';
  static const _forceImageKey = 'ai_force_image';
  static const _delayKey = 'ai_delay_seconds';

  static const defaultUrl = 'https://api.openai.com/v1/chat/completions';
  static const defaultModel = 'gpt-4o-mini';

  static String get url =>
      _nonEmpty(StorageManager.prefs.getString(_urlKey)) ?? defaultUrl;

  static String get apiKey => StorageManager.prefs.getString(_keyKey) ?? '';

  static String get model =>
      _nonEmpty(StorageManager.prefs.getString(_modelKey)) ?? defaultModel;

  /// 是否开启雨课堂自动答题
  static bool get enabled => StorageManager.prefs.getBool(_enableKey) ?? false;

  /// 是否强制把 PPT 图片发送给模型（选项为图片时需要）
  static bool get forceImage =>
      StorageManager.prefs.getBool(_forceImageKey) ?? false;

  /// 卡点提交：倒计时剩余多少秒时开始答题
  static int get delaySeconds =>
      StorageManager.prefs.getInt(_delayKey) ?? 0;

  static bool get isConfigured => apiKey.trim().isNotEmpty;

  static Future<void> save({
    required String url,
    required String apiKey,
    required String model,
  }) async {
    final prefs = StorageManager.prefs;
    await prefs.setString(_urlKey, url.trim());
    await prefs.setString(_keyKey, apiKey.trim());
    await prefs.setString(_modelKey, model.trim());
  }

  static Future<void> setEnabled(bool value) async {
    await StorageManager.prefs.setBool(_enableKey, value);
  }

  static Future<void> setForceImage(bool value) async {
    await StorageManager.prefs.setBool(_forceImageKey, value);
  }

  static Future<void> setDelaySeconds(int value) async {
    await StorageManager.prefs.setInt(_delayKey, value);
  }

  static String? _nonEmpty(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    return value.trim();
  }
}

class AiException implements Exception {
  final String message;

  AiException(this.message);

  @override
  String toString() => message;
}

/// 大模型对话客户端
class AiClient {
  static final Dio _dio = Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 15),
    receiveTimeout: const Duration(seconds: 60),
    sendTimeout: const Duration(seconds: 15),
    validateStatus: (status) => status != null,
  ));

  /// 兼容只填域名、/v1 或完整 /chat/completions 的地址
  static String _endpoint(String url) {
    var endpoint = url.trim();
    while (endpoint.endsWith('/')) {
      endpoint = endpoint.substring(0, endpoint.length - 1);
    }
    if (endpoint.endsWith('/chat/completions')) return endpoint;
    return '$endpoint/chat/completions';
  }

  /// 发送对话并返回助手回复文本
  static Future<String> chat(
    List<Map<String, dynamic>> messages, {
    String? url,
    String? apiKey,
    String? model,
  }) async {
    final key = (apiKey ?? AiConfig.apiKey).trim();
    if (key.isEmpty) {
      throw AiException('未配置大模型 API Key');
    }

    final endpoint = _endpoint(url ?? AiConfig.url);

    Response response;
    try {
      response = await _dio.post(
        endpoint,
        options: Options(headers: {
          'Authorization': 'Bearer $key',
          'Content-Type': 'application/json',
        }),
        data: {
          'model': (model ?? AiConfig.model).trim(),
          'messages': messages,
          'temperature': 0.1,
          'stream': false,
        },
      );
    } on DioException catch (e) {
      logger.e('AI 请求异常: ${e.type} ${e.message}');
      throw AiException('网络请求失败：${e.message ?? e.type.name}');
    }

    final data = response.data;
    final status = response.statusCode ?? 0;
    if (status < 200 || status >= 300 || data is! Map) {
      final detail = data is Map
          ? (data['error']?['message'] ??
              data['message'] ??
              data['error'] ??
              data.toString())
          : response.data.toString();
      throw AiException('请求失败（$status）：$detail');
    }

    final choices = data['choices'];
    if (choices is! List || choices.isEmpty) {
      throw AiException('模型未返回内容');
    }
    final content = choices.first['message']?['content'];
    if (content is String) return content;
    if (content is List) {
      return content
          .map((part) => part is Map ? (part['text'] ?? '') : part)
          .join()
          .toString();
    }
    throw AiException('模型返回格式异常');
  }

  /// 由对话地址推导模型列表地址（GET /models）
  static String _modelsEndpoint(String url) {
    var base = _endpoint(url);
    base = base.substring(0, base.length - '/chat/completions'.length);
    final uri = Uri.tryParse(base);
    if (uri != null && (uri.path.isEmpty || uri.path == '/')) {
      return '$base/v1/models';
    }
    return '$base/models';
  }

  /// 自动获取接口下可用的模型列表
  static Future<List<String>> listModels({String? url, String? apiKey}) async {
    final key = (apiKey ?? AiConfig.apiKey).trim();
    if (key.isEmpty) {
      throw AiException('请先填写 API Key');
    }
    final endpoint = _modelsEndpoint(url ?? AiConfig.url);

    Response response;
    try {
      response = await _dio.get(
        endpoint,
        options: Options(headers: {
          'Authorization': 'Bearer $key',
          'Content-Type': 'application/json',
        }),
      );
    } on DioException catch (e) {
      logger.e('获取模型列表异常: ${e.type} ${e.message}');
      throw AiException('获取模型失败：${e.message ?? e.type.name}');
    }

    final data = response.data;
    final status = response.statusCode ?? 0;
    if (status < 200 || status >= 300 || data is! Map) {
      final detail = data is Map
          ? (data['error']?['message'] ??
              data['message'] ??
              data['error'] ??
              data.toString())
          : response.data.toString();
      throw AiException('获取模型失败（$status）：$detail');
    }

    final raw = data['data'] ?? data['models'];
    if (raw is! List) {
      throw AiException('接口未返回模型列表');
    }
    final ids = <String>[];
    for (final item in raw) {
      if (item is String) {
        ids.add(item);
      } else if (item is Map) {
        final id = item['id'] ?? item['name'] ?? item['model'];
        if (id is String) ids.add(id);
      }
    }
    if (ids.isEmpty) {
      throw AiException('未获取到可用模型');
    }
    ids.sort();
    return ids;
  }
}
