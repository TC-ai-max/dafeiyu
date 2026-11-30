import 'dart:io';

import 'package:flutter/material.dart';

import '../data/profile_store.dart';
import '../data/settings_store.dart';
import 'settings_page.dart';

/// 第 ① 步：只有一个能跑的外壳。
/// 第 ② 步会接入 drift 数据库、消息气泡与真实发送。
class ChatPage extends StatefulWidget {
  const ChatPage({super.key});

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final TextEditingController _inputCtrl = TextEditingController();

  @override
  void dispose() {
    _inputCtrl.dispose();
    super.dispose();
  }

  Future<void> _openSettings() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const SettingsPage()),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: ListenableBuilder(
          listenable: ProfileStore.instance,
          builder: (context, _) {
            final store = ProfileStore.instance;
            final avatar = store.profile.aiAvatar;
            final hasAvatar = avatar.isNotEmpty && File(avatar).existsSync();
            return Row(
              children: [
                CircleAvatar(
                  radius: 15,
                  backgroundColor: scheme.primaryContainer,
                  backgroundImage: hasAvatar ? FileImage(File(avatar)) : null,
                  child: hasAvatar
                      ? null
                      : Text(
                          store.aiName.isEmpty
                              ? '鱼'
                              : store.aiName.substring(0, 1),
                          style: TextStyle(
                            fontSize: 13,
                            color: scheme.onPrimaryContainer,
                          ),
                        ),
                ),
                const SizedBox(width: 10),
                Text(store.aiName, style: const TextStyle(fontSize: 17)),
              ],
            );
          },
        ),
        actions: [
          IconButton(
            tooltip: '设置',
            icon: const Icon(Icons.settings_outlined),
            onPressed: _openSettings,
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: SettingsStore.instance,
        builder: (context, _) {
          final configured = SettingsStore.instance.settings.isConfigured;
          if (!configured) return _buildNotConfigured(scheme);
          return _buildPlaceholder(scheme);
        },
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  controller: _inputCtrl,
                  minLines: 1,
                  maxLines: 5,
                  textInputAction: TextInputAction.newline,
                  decoration: InputDecoration(
                    hintText: '跟${ProfileStore.instance.aiName}说点什么…',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('聊天还没接通，下一步做')),
                  );
                },
                icon: const Icon(Icons.arrow_upward),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNotConfigured(ColorScheme scheme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.key_outlined, size: 44, color: scheme.outline),
            const SizedBox(height: 16),
            const Text(
              '还没填密钥',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Text(
              '去设置里填好密钥，挑一个模型，就可以聊了。',
              textAlign: TextAlign.center,
              style: TextStyle(color: scheme.outline, height: 1.5),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _openSettings,
              child: const Text('去设置'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlaceholder(ColorScheme scheme) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.forum_outlined, size: 40, color: scheme.outline),
          const SizedBox(height: 12),
          Text(
            '设置好了，聊天功能下一步接通',
            style: TextStyle(color: scheme.outline),
          ),
        ],
      ),
    );
  }
}
