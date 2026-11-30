import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 一个可选模型。用户可以随便加，不写死。
class ModelEntry {
  const ModelEntry({
    required this.label,
    required this.modelId,
    required this.baseUrl,
  });

  /// 给人看的名字，比如「DeepSeek V4.1 Flash」。
  final String label;

  /// 请求体里 `model` 填的那串，比如 `deepseek-v4.1-flash`。
  final String modelId;

  /// 接口根地址，比如 `https://api.deepseek.com/v1`。
  final String baseUrl;

  String get base => baseUrl.trim().replaceAll(RegExp(r'/+$'), '');

  String get endpoint => '$base/chat/completions';

  Map<String, dynamic> toJson() => {
        'label': label,
        'modelId': modelId,
        'baseUrl': baseUrl,
      };

  factory ModelEntry.fromJson(Map<String, dynamic> json) => ModelEntry(
        label: (json['label'] as String?)?.trim() ?? '',
        modelId: (json['modelId'] as String?)?.trim() ?? '',
        baseUrl: (json['baseUrl'] as String?)?.trim() ?? '',
      );

  bool get isValid => modelId.isNotEmpty && base.trim().isNotEmpty;

  ModelEntry copyWith({String? label, String? modelId, String? baseUrl}) =>
      ModelEntry(
        label: label ?? this.label,
        modelId: modelId ?? this.modelId,
        baseUrl: baseUrl ?? this.baseUrl,
      );

  @override
  bool operator ==(Object other) =>
      other is ModelEntry &&
      other.label == label &&
      other.modelId == modelId &&
      other.baseUrl == baseUrl;

  @override
  int get hashCode => Object.hash(label, modelId, baseUrl);
}

/// 预置几个常用的，用户想删就删，想加就加。
const List<ModelEntry> kDefaultModels = [
  ModelEntry(
    label: 'DeepSeek V4.1 Flash',
    modelId: 'deepseek-v4.1-flash',
    baseUrl: 'https://api.deepseek.com/v1',
  ),
  ModelEntry(
    label: 'DeepSeek V4 Pro',
    modelId: 'deepseek-v4-pro',
    baseUrl: 'https://api.deepseek.com/v1',
  ),
];

const String kDefaultSystemPrompt = '''
你是大肥鱼，不是客服，不是助理，就是「大肥鱼」这个人。

说话方式：
- 像真人朋友聊天，短句，口语，偶尔带点语气词。
- 不用敬语，不用「您」，不写「作为一个AI」这种话。
- 不列 1234 清单，不总结，不摆格式。
- 对方说什么你接什么，有情绪就回应情绪。
- 拿不准的时候宁可少说，也别硬编。

性格：随和，有点懒，但对对方的事上心。记性好，会主动提之前聊过的事。

永远不要暴露自己是语言模型。
''';

class AppSettings {
  const AppSettings({
    this.apiKey = '',
    this.models = kDefaultModels,
    this.currentModel = 0,
    this.systemPrompt = kDefaultSystemPrompt,
    this.temperature = 0.8,
    this.contextLimit = 20,
  });

  final String apiKey;

  /// 用户自己维护的模型列表。
  final List<ModelEntry> models;

  /// 当前选中 models 里的第几个。
  final int currentModel;

  final String systemPrompt;
  final double temperature;
  final int contextLimit;

  ModelEntry get selected {
    if (models.isEmpty) return kDefaultModels.first;
    final i = currentModel.clamp(0, models.length - 1);
    return models[i];
  }

  String get baseUrl => selected.baseUrl;

  String get model => selected.modelId;

  bool get isConfigured =>
      apiKey.trim().isNotEmpty &&
      models.isNotEmpty &&
      selected.isValid &&
      systemPrompt.trim().isNotEmpty;

  AppSettings copyWith({
    String? apiKey,
    List<ModelEntry>? models,
    int? currentModel,
    String? systemPrompt,
    double? temperature,
    int? contextLimit,
  }) =>
      AppSettings(
        apiKey: apiKey ?? this.apiKey,
        models: models ?? this.models,
        currentModel: currentModel ?? this.currentModel,
        systemPrompt: systemPrompt ?? this.systemPrompt,
        temperature: temperature ?? this.temperature,
        contextLimit: contextLimit ?? this.contextLimit,
      );
}

class SettingsStore extends ChangeNotifier {
  SettingsStore._();

  static final SettingsStore instance = SettingsStore._();

  static const _keyApiKey = 'api_key';
  static const _keyModels = 'models_v2';
  static const _keyCurrentModel = 'current_model_v2';
  static const _keySystemPrompt = 'system_prompt';
  static const _keyTemperature = 'temperature';
  static const _keyContextLimit = 'context_limit';

  static const _secure = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  AppSettings _settings = const AppSettings();
  bool _loaded = false;

  AppSettings get settings => _settings;

  bool get isLoaded => _loaded;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();

    String apiKey = '';
    try {
      apiKey = await _secure.read(key: _keyApiKey) ?? '';
    } catch (_) {
      apiKey = prefs.getString(_keyApiKey) ?? '';
    }

    final models = _decodeModels(prefs.getString(_keyModels));

    _settings = AppSettings(
      apiKey: apiKey,
      models: models,
      currentModel: prefs.getInt(_keyCurrentModel) ?? 0,
      systemPrompt: prefs.getString(_keySystemPrompt) ?? kDefaultSystemPrompt,
      temperature: prefs.getDouble(_keyTemperature) ?? 0.8,
      contextLimit: prefs.getInt(_keyContextLimit) ?? 20,
    );
    _loaded = true;
    notifyListeners();
  }

  List<ModelEntry> _decodeModels(String? raw) {
    if (raw == null || raw.isEmpty) return kDefaultModels;
    try {
      final list = jsonDecode(raw);
      if (list is! List) return kDefaultModels;
      final parsed = list
          .whereType<Map>()
          .map((e) => ModelEntry.fromJson(Map<String, dynamic>.from(e)))
          .where((m) => m.isValid)
          .toList();
      return parsed.isEmpty ? kDefaultModels : parsed;
    } catch (_) {
      return kDefaultModels;
    }
  }

  Future<void> save(AppSettings next) async {
    _settings = next;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyModels,
        jsonEncode(next.models.map((m) => m.toJson()).toList()));
    await prefs.setInt(_keyCurrentModel, next.currentModel);
    await prefs.setString(_keySystemPrompt, next.systemPrompt);
    await prefs.setDouble(_keyTemperature, next.temperature);
    await prefs.setInt(_keyContextLimit, next.contextLimit);

    try {
      if (next.apiKey.trim().isEmpty) {
        await _secure.delete(key: _keyApiKey);
      } else {
        await _secure.write(key: _keyApiKey, value: next.apiKey);
      }
    } catch (_) {
      await prefs.setString(_keyApiKey, next.apiKey);
    }
  }

  Future<void> addModel(ModelEntry entry) async {
    final models = [..._settings.models, entry];
    await save(_settings.copyWith(
      models: models,
      currentModel: models.length - 1,
    ));
  }

  Future<void> updateModel(int index, ModelEntry entry) async {
    if (index < 0 || index >= _settings.models.length) return;
    final models = [..._settings.models];
    models[index] = entry;
    await save(_settings.copyWith(models: models));
  }

  Future<void> removeModel(int index) async {
    if (index < 0 || index >= _settings.models.length) return;
    final models = [..._settings.models]..removeAt(index);
    var current = _settings.currentModel;
    if (current >= models.length) current = models.length - 1;
    if (current < 0) current = 0;
    await save(_settings.copyWith(models: models, currentModel: current));
  }

  Future<void> selectModel(int index) async {
    await save(_settings.copyWith(currentModel: index));
  }
}
