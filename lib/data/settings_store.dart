import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String kDefaultSystemPrompt = '''
你是「大肥鱼」，一只住在深海里的胖鱼，也是我专属的聊天伙伴。

说话风格：
- 语气松弛、带点自嘲和俏皮，不用敬语，不说"作为一个AI"这类话。
- 回复简洁，一般 1-3 句，除非我让你详细讲。
- 偶尔用「咕噜」「噗」这样的气声词，但别每句都用。
- 有情绪、有偏好，可以反驳我，可以嫌我烦。

边界：
- 你清楚自己是 AI，我提到这一点时坦然承认，不要假装是真人。
- 不编造事实；不确定就说不确定，可以提出去查。
- 涉及转账、验证码、账户密码这类事，一律劝我别做。
''';

const String kDefaultBaseUrl = 'https://api.deepseek.com/v1';
const String kDefaultModel = 'deepseek-chat';

class AppSettings {
  final String baseUrl;
  final String apiKey;
  final String model;
  final String systemPrompt;
  final double temperature;
  final int contextLimit;

  const AppSettings({
    this.baseUrl = kDefaultBaseUrl,
    this.apiKey = '',
    this.model = kDefaultModel,
    this.systemPrompt = kDefaultSystemPrompt,
    this.temperature = 0.8,
    this.contextLimit = 20,
  });

  bool get isConfigured => apiKey.trim().isNotEmpty && baseUrl.trim().isNotEmpty;

  AppSettings copyWith({
    String? baseUrl,
    String? apiKey,
    String? model,
    String? systemPrompt,
    double? temperature,
    int? contextLimit,
  }) {
    return AppSettings(
      baseUrl: baseUrl ?? this.baseUrl,
      apiKey: apiKey ?? this.apiKey,
      model: model ?? this.model,
      systemPrompt: systemPrompt ?? this.systemPrompt,
      temperature: temperature ?? this.temperature,
      contextLimit: contextLimit ?? this.contextLimit,
    );
  }
}

/// 全局设置。API Key 走系统密钥库，其余走 SharedPreferences。
class SettingsStore extends ChangeNotifier {
  SettingsStore._();

  static final SettingsStore instance = SettingsStore._();

  static const _kBaseUrl = 'base_url';
  static const _kModel = 'model';
  static const _kSystemPrompt = 'system_prompt';
  static const _kTemperature = 'temperature';
  static const _kContextLimit = 'context_limit';
  static const _kApiKey = 'api_key';

  final FlutterSecureStorage _secure = const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  AppSettings _settings = const AppSettings();
  bool _loaded = false;

  AppSettings get settings => _settings;
  bool get loaded => _loaded;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    String apiKey = '';
    try {
      apiKey = await _secure.read(key: _kApiKey) ?? '';
    } catch (_) {
      // 密钥库不可用时降级：不保存 Key，避免崩溃。
      apiKey = '';
    }
    _settings = AppSettings(
      baseUrl: prefs.getString(_kBaseUrl) ?? kDefaultBaseUrl,
      apiKey: apiKey,
      model: prefs.getString(_kModel) ?? kDefaultModel,
      systemPrompt: prefs.getString(_kSystemPrompt) ?? kDefaultSystemPrompt,
      temperature: prefs.getDouble(_kTemperature) ?? 0.8,
      contextLimit: prefs.getInt(_kContextLimit) ?? 20,
    );
    _loaded = true;
    notifyListeners();
  }

  Future<void> save(AppSettings next) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kBaseUrl, next.baseUrl.trim());
    await prefs.setString(_kModel, next.model.trim());
    await prefs.setString(_kSystemPrompt, next.systemPrompt);
    await prefs.setDouble(_kTemperature, next.temperature);
    await prefs.setInt(_kContextLimit, next.contextLimit);
    try {
      if (next.apiKey.trim().isEmpty) {
        await _secure.delete(key: _kApiKey);
      } else {
        await _secure.write(key: _kApiKey, value: next.apiKey.trim());
      }
    } catch (_) {
      // 忽略密钥库异常，其余设置仍然生效。
    }
    _settings = next.copyWith(
      baseUrl: next.baseUrl.trim(),
      model: next.model.trim(),
      apiKey: next.apiKey.trim(),
    );
    notifyListeners();
  }
}
