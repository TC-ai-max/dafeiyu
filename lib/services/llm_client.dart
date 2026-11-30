import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';

/// 调 OpenAI 兼容接口，按 SSE 逐段吐出文字。
class LlmClient {
  static final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 20),
      receiveTimeout: const Duration(minutes: 3),
    ),
  );

  /// 返回一个字符流；调用方取消订阅即停止接收。
  static Future<Stream<String>> streamChat({
    required String baseUrl,
    required String apiKey,
    required String model,
    required List<Map<String, String>> messages,
    double temperature = 0.8,
  }) async {
    final response = await _dio.post<ResponseBody>(
      '$baseUrl/chat/completions',
      data: {
        'model': model,
        'messages': messages,
        'stream': true,
        'temperature': temperature,
      },
      options: Options(
        responseType: ResponseType.stream,
        headers: {
          'Authorization': 'Bearer $apiKey',
          'Content-Type': 'application/json',
          'Accept': 'text/event-stream',
        },
      ),
    );

    final body = response.data;
    if (body == null) {
      throw Exception('服务器没有返回内容');
    }

    final controller = StreamController<String>();

    void finish() {
      if (!controller.isClosed) controller.close();
    }

    body.stream
        .cast<List<int>>()
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(
      (line) {
        if (!line.startsWith('data:')) return;
        final payload = line.substring(5).trim();
        if (payload.isEmpty) return;
        if (payload == '[DONE]') {
          finish();
          return;
        }
        try {
          final obj = jsonDecode(payload);
          if (obj is! Map) return;
          final choices = obj['choices'];
          if (choices is! List || choices.isEmpty) return;
          final first = choices.first;
          if (first is! Map) return;
          final delta = first['delta'];
          if (delta is! Map) return;
          final content = delta['content'];
          if (content is String && content.isNotEmpty) {
            controller.add(content);
          }
        } catch (_) {
          // 单个坏包直接跳过，不影响整体
        }
      },
      onError: (Object error) {
        if (!controller.isClosed) controller.addError(error);
        finish();
      },
      onDone: finish,
      cancelOnError: false,
    );

    return controller.stream;
  }
}
