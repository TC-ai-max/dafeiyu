import 'dart:io';

import 'package:flutter/material.dart';

import '../data/profile_store.dart';
import '../data/settings_store.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late AppSettings _draft;
  late final TextEditingController _apiKeyCtrl;
  late final TextEditingController _promptCtrl;

  bool _obscure = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _draft = SettingsStore.instance.settings;
    _apiKeyCtrl = TextEditingController(text: _draft.apiKey);
    _promptCtrl = TextEditingController(text: _draft.systemPrompt);
  }

  @override
  void dispose() {
    _apiKeyCtrl.dispose();
    _promptCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final next = _draft.copyWith(
      apiKey: _apiKeyCtrl.text.trim(),
      systemPrompt: _promptCtrl.text,
      temperature: _draft.temperature,
      contextLimit: _draft.contextLimit,
    );
    await SettingsStore.instance.save(next);
    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已保存')),
    );
    Navigator.of(context).pop();
  }

  Future<void> _pickModel() async {
    final picked = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 4, 20, 8),
                child: Text('选择模型', style: TextStyle(fontSize: 16)),
              ),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: _draft.models.length,
                  itemBuilder: (context, i) {
                    final m = _draft.models[i];
                    final selected = i == _draft.currentModel;
                    return ListTile(
                      leading: Icon(
                        selected
                            ? Icons.radio_button_checked
                            : Icons.radio_button_unchecked,
                        size: 20,
                      ),
                      title: Text(m.label.isEmpty ? m.modelId : m.label),
                      subtitle: Text(
                        m.modelId,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.edit_outlined, size: 20),
                            tooltip: '编辑',
                            onPressed: () async {
                              final edited = await _showModelEditor(
                                initial: m,
                                title: '编辑模型',
                              );
                              if (edited == null) return;
                              setSheetState(() {
                                final list = [..._draft.models];
                                list[i] = edited;
                                _draft = _draft.copyWith(models: list);
                              });
                              setState(() {});
                            },
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline, size: 20),
                            tooltip: '删除',
                            onPressed: _draft.models.length <= 1
                                ? null
                                : () {
                                    setSheetState(() {
                                      final list = [..._draft.models]
                                        ..removeAt(i);
                                      var cur = _draft.currentModel;
                                      if (cur >= list.length) {
                                        cur = list.length - 1;
                                      }
                                      if (cur < 0) cur = 0;
                                      _draft = _draft.copyWith(
                                        models: list,
                                        currentModel: cur,
                                      );
                                    });
                                    setState(() {});
                                  },
                          ),
                        ],
                      ),
                      onTap: () {
                        setState(() {
                          _draft = _draft.copyWith(currentModel: i);
                        });
                        Navigator.of(sheetContext).pop(i);
                      },
                    );
                  },
                ),
              ),
              ListTile(
                leading: const Icon(Icons.add),
                title: const Text('添加模型'),
                onTap: () async {
                  final created = await _showModelEditor(
                    initial: ModelEntry(
                      label: '',
                      modelId: '',
                      baseUrl: _draft.selected.baseUrl,
                    ),
                    title: '添加模型',
                  );
                  if (created == null) return;
                  setSheetState(() {
                    final list = [..._draft.models, created];
                    _draft = _draft.copyWith(
                      models: list,
                      currentModel: list.length - 1,
                    );
                  });
                  setState(() {});
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
    if (picked != null) setState(() {});
  }

  Future<ModelEntry?> _showModelEditor({
    required ModelEntry initial,
    required String title,
  }) async {
    final labelCtrl = TextEditingController(text: initial.label);
    final idCtrl = TextEditingController(text: initial.modelId);
    final urlCtrl = TextEditingController(text: initial.baseUrl);
    final result = await showDialog<ModelEntry>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: labelCtrl,
                decoration: const InputDecoration(
                  labelText: '显示名称',
                  hintText: '随便起，比如 大肥鱼默认',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: idCtrl,
                decoration: const InputDecoration(
                  labelText: '模型 ID',
                  hintText: 'deepseek-v4.1-flash',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: urlCtrl,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  labelText: '接口地址',
                  hintText: 'https://api.deepseek.com/v1',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () {
              final entry = ModelEntry(
                label: labelCtrl.text.trim(),
                modelId: idCtrl.text.trim(),
                baseUrl: urlCtrl.text.trim(),
              );
              if (!entry.isValid) {
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  const SnackBar(content: Text('模型 ID 和接口地址不能空')),
                );
                return;
              }
              Navigator.of(dialogContext).pop(
                entry.label.isEmpty ? entry.copyWith(label: entry.modelId) : entry,
              );
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
    labelCtrl.dispose();
    idCtrl.dispose();
    urlCtrl.dispose();
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final current = _draft.selected;

    return Scaffold(
      appBar: AppBar(
        title: const Text('设置'),
        actions: [
          TextButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? '保存中…' : '保存'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          _sectionTitle(theme, '头像和名字'),
          const _PersonRow(),
          const SizedBox(height: 20),
          _sectionTitle(theme, '接口'),
          TextField(
            controller: _apiKeyCtrl,
            obscureText: _obscure,
            decoration: InputDecoration(
              labelText: '密钥',
              hintText: 'sk-...',
              suffixIcon: IconButton(
                icon: Icon(
                  _obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                ),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              _sectionTitle(theme, '模型'),
              const Spacer(),
              TextButton.icon(
                onPressed: _pickModel,
                icon: const Icon(Icons.tune, size: 18),
                label: const Text('管理'),
              ),
            ],
          ),
          Card(
            margin: EdgeInsets.zero,
            child: ListTile(
              title: Text(current.label.isEmpty ? current.modelId : current.label),
              subtitle: Text(
                '${current.modelId}\n${current.baseUrl}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              isThreeLine: true,
              trailing: const Icon(Icons.chevron_right),
              onTap: _pickModel,
            ),
          ),
          const SizedBox(height: 20),
          _sectionTitle(theme, '对话'),
          Row(
            children: [
              const Text('温度'),
              Expanded(
                child: Slider(
                  value: _draft.temperature,
                  min: 0,
                  max: 2,
                  divisions: 20,
                  label: _draft.temperature.toStringAsFixed(1),
                  onChanged: (v) =>
                      setState(() => _draft = _draft.copyWith(temperature: v)),
                ),
              ),
              Text(
                _draft.temperature.toStringAsFixed(1),
                style: theme.textTheme.bodyMedium,
              ),
            ],
          ),
          Text('越高越发散，聊天建议 0.7 – 0.9',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              )),
          const SizedBox(height: 12),
          Row(
            children: [
              const Text('记住最近'),
              Expanded(
                child: Slider(
                  value: _draft.contextLimit.toDouble(),
                  min: 4,
                  max: 60,
                  divisions: 28,
                  label: '${_draft.contextLimit}',
                  onChanged: (v) => setState(() =>
                      _draft = _draft.copyWith(contextLimit: v.round())),
                ),
              ),
              Text('${_draft.contextLimit} 条',
                  style: theme.textTheme.bodyMedium),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              _sectionTitle(theme, '人设'),
              const Spacer(),
              TextButton(
                onPressed: () {
                  _promptCtrl.text = kDefaultSystemPrompt;
                  setState(() {});
                },
                child: const Text('恢复默认'),
              ),
            ],
          ),
          TextField(
            controller: _promptCtrl,
            minLines: 8,
            maxLines: 16,
            decoration: const InputDecoration(
              hintText: '告诉大肥鱼它是谁、该怎么说话',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(_saving ? '保存中…' : '保存设置'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(ThemeData theme, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          text,
          style: theme.textTheme.titleSmall?.copyWith(
            color: theme.colorScheme.primary,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
}

class _PersonRow extends StatelessWidget {
  const _PersonRow();

  @override
  Widget build(BuildContext context) {
    final store = ProfileStore.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: _PersonCard(
              forMe: true,
              name: store.profile.myName,
              avatarPath: store.profile.myAvatar,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _PersonCard(
              forMe: false,
              name: store.profile.aiName,
              avatarPath: store.profile.aiAvatar,
            ),
          ),
        ],
      ),
    );
  }
}

class _PersonCard extends StatefulWidget {
  const _PersonCard({
    required this.forMe,
    required this.name,
    required this.avatarPath,
  });

  final bool forMe;
  final String name;
  final String avatarPath;

  @override
  State<_PersonCard> createState() => _PersonCardState();
}

class _PersonCardState extends State<_PersonCard> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.name);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final ok = await ProfileStore.instance.pickAvatar(forMe: widget.forMe);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('没选到图片')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasAvatar =
        widget.avatarPath.isNotEmpty && File(widget.avatarPath).existsSync();

    return Column(
      children: [
        GestureDetector(
          onTap: _pick,
          onLongPress: () =>
              ProfileStore.instance.clearAvatar(forMe: widget.forMe),
          child: Stack(
            alignment: Alignment.bottomRight,
            children: [
              CircleAvatar(
                radius: 34,
                backgroundColor: theme.colorScheme.primaryContainer,
                backgroundImage:
                    hasAvatar ? FileImage(File(widget.avatarPath)) : null,
                child: hasAvatar
                    ? null
                    : Icon(
                        widget.forMe
                            ? Icons.person_outline
                            : Icons.sentiment_satisfied_alt,
                        size: 30,
                      ),
              ),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  shape: BoxShape.circle,
                  border: Border.all(color: theme.dividerColor),
                ),
                child: Icon(
                  Icons.photo_camera_outlined,
                  size: 14,
                  color: theme.colorScheme.primary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _ctrl,
          textAlign: TextAlign.center,
          decoration: InputDecoration(
            isDense: true,
            hintText: widget.forMe ? '我的名字' : '它的名字',
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          ),
          onChanged: (v) => ProfileStore.instance.setNames(
            myName: widget.forMe ? v : null,
            aiName: widget.forMe ? null : v,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          widget.forMe ? '点一下换头像' : '点一下换它头像',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
