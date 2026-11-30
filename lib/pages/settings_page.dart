import 'package:flutter/material.dart';

import '../data/settings_store.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late final TextEditingController _baseUrlCtrl;
  late final TextEditingController _apiKeyCtrl;
  late final TextEditingController _modelCtrl;
  late final TextEditingController _promptCtrl;

  double _temperature = 0.8;
  int _contextLimit = 20;
  bool _obscureKey = true;
  bool _saving = false;

  static const _presets = <String, String>{
    'DeepSeek': 'https://api.deepseek.com/v1',
    'Kimi (Moonshot)': 'https://api.moonshot.cn/v1',
    '智谱 GLM': 'https://open.bigmodel.cn/api/paas/v4',
    'OpenAI': 'https://api.openai.com/v1',
  };

  static const _modelPresets = <String>[
    'deepseek-chat',
    'deepseek-reasoner',
    'moonshot-v1-8k',
    'glm-4-flash',
    'gpt-4o-mini',
  ];

  @override
  void initState() {
    super.initState();
    final s = SettingsStore.instance.settings;
    _baseUrlCtrl = TextEditingController(text: s.baseUrl);
    _apiKeyCtrl = TextEditingController(text: s.apiKey);
    _modelCtrl = TextEditingController(text: s.model);
    _promptCtrl = TextEditingController(text: s.systemPrompt);
    _temperature = s.temperature;
    _contextLimit = s.contextLimit;
  }

  @override
  void dispose() {
    _baseUrlCtrl.dispose();
    _apiKeyCtrl.dispose();
    _modelCtrl.dispose();
    _promptCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final next = SettingsStore.instance.settings.copyWith(
      baseUrl: _baseUrlCtrl.text,
      apiKey: _apiKeyCtrl.text,
      model: _modelCtrl.text,
      systemPrompt: _promptCtrl.text,
      temperature: _temperature,
      contextLimit: _contextLimit,
    );
    await SettingsStore.instance.save(next);
    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已保存')),
    );
  }

  void _applyPreset(String label, String url) {
    setState(() => _baseUrlCtrl.text = url);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('设置'),
        actions: [
          TextButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('保存'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          _sectionTitle('接口', scheme),
          const SizedBox(height: 8),
          TextField(
            controller: _baseUrlCtrl,
            decoration: const InputDecoration(
              labelText: 'Base URL',
              hintText: 'https://api.deepseek.com/v1',
            ),
            keyboardType: TextInputType.url,
            autocorrect: false,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 0,
            children: _presets.entries
                .map(
                  (e) => ActionChip(
                    label: Text(e.key, style: const TextStyle(fontSize: 12)),
                    onPressed: () => _applyPreset(e.key, e.value),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _apiKeyCtrl,
            obscureText: _obscureKey,
            autocorrect: false,
            enableSuggestions: false,
            decoration: InputDecoration(
              labelText: 'API Key',
              hintText: 'sk-...',
              suffixIcon: IconButton(
                icon: Icon(
                  _obscureKey ? Icons.visibility_off : Icons.visibility,
                ),
                onPressed: () => setState(() => _obscureKey = !_obscureKey),
              ),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _modelCtrl,
            decoration: const InputDecoration(
              labelText: '模型',
              hintText: 'deepseek-chat',
            ),
            autocorrect: false,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: _modelPresets
                .map(
                  (m) => ActionChip(
                    label: Text(m, style: const TextStyle(fontSize: 12)),
                    onPressed: () => setState(() => _modelCtrl.text = m),
                  ),
                )
                .toList(),
          ),
          const Divider(height: 32),
          _sectionTitle('生成参数', scheme),
          const SizedBox(height: 4),
          Row(
            children: [
              const Text('温度'),
              Expanded(
                child: Slider(
                  value: _temperature,
                  min: 0,
                  max: 2,
                  divisions: 20,
                  label: _temperature.toStringAsFixed(1),
                  onChanged: (v) => setState(() => _temperature = v),
                ),
              ),
              Text(_temperature.toStringAsFixed(1)),
            ],
          ),
          Row(
            children: [
              const Text('上下文'),
              Expanded(
                child: Slider(
                  value: _contextLimit.toDouble(),
                  min: 4,
                  max: 60,
                  divisions: 28,
                  label: '$_contextLimit 条',
                  onChanged: (v) =>
                      setState(() => _contextLimit = v.round()),
                ),
              ),
              Text('$_contextLimit 条'),
            ],
          ),
          const Divider(height: 32),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _sectionTitle('人设 System Prompt', scheme),
              TextButton(
                onPressed: () =>
                    setState(() => _promptCtrl.text = kDefaultSystemPrompt),
                child: const Text('恢复默认'),
              ),
            ],
          ),
          TextField(
            controller: _promptCtrl,
            minLines: 8,
            maxLines: 16,
            decoration: const InputDecoration(
              hintText: '描述她的名字、性格、说话风格和边界',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text('保存设置'),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'API Key 存在系统密钥库，不会写进聊天数据库。',
            style: TextStyle(fontSize: 12, color: scheme.outline),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String text, ColorScheme scheme) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: scheme.primary,
        ),
      ),
    );
  }
}
