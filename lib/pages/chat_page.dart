import 'dart:async';

import 'package:flutter/material.dart';

import '../data/chat_repository.dart';
import '../data/profile_store.dart';
import '../data/settings_store.dart';
import '../services/llm_client.dart';
import 'settings_page.dart';

class ChatPage extends StatefulWidget {
  const ChatPage({super.key});

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final ChatRepository _repo = ChatRepository();
  final TextEditingController _input = TextEditingController();
  final ScrollController _scroll = ScrollController();
  final SettingsStore _settings = SettingsStore.instance;
  final ProfileStore _profile = ProfileStore.instance;

  List<Conversation> _conversations = <Conversation>[];
  int? _conversationId;
  List<ChatMessage> _messages = <ChatMessage>[];

  bool _sending = false;
  String _streaming = '';
  int? _streamingId;
  StreamSubscription<String>? _subscription;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _boot() async {
    final list = await _repo.conversations();
    if (!mounted) return;
    if (list.isEmpty) {
      final id = await _repo.createConversation('新的对话');
      final again = await _repo.conversations();
      if (!mounted) return;
      setState(() {
        _conversations = again;
        _conversationId = id;
      });
      await _loadMessages(id);
    } else {
      setState(() {
        _conversations = list;
        _conversationId = list.first.id;
      });
      await _loadMessages(list.first.id);
    }
  }

  Future<void> _loadMessages(int convId) async {
    final msgs = await _repo.messages(convId);
    if (!mounted) return;
    setState(() => _messages = msgs);
    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _newConversation() async {
    final id = await _repo.createConversation('新的对话');
    final list = await _repo.conversations();
    if (!mounted) return;
    setState(() {
      _conversations = list;
      _conversationId = id;
      _messages = <ChatMessage>[];
      _streaming = '';
      _streamingId = null;
    });
    Navigator.of(context).pop();
  }

  Future<void> _openConversation(int id) async {
    setState(() {
      _conversationId = id;
      _streaming = '';
      _streamingId = null;
    });
    Navigator.of(context).pop();
    await _loadMessages(id);
  }

  Future<void> _deleteConversation(int id) async {
    await _repo.deleteConversation(id);
    final list = await _repo.conversations();
    if (!mounted) return;
    setState(() => _conversations = list);
    if (_conversationId == id) {
      if (list.isEmpty) {
        final newId = await _repo.createConversation('新的对话');
        final again = await _repo.conversations();
        if (!mounted) return;
        setState(() {
          _conversations = again;
          _conversationId = newId;
          _messages = <ChatMessage>[];
        });
      } else {
        setState(() {
          _conversationId = list.first.id;
          _messages = <ChatMessage>[];
        });
        await _loadMessages(list.first.id);
      }
    }
  }

  void _stop() {
    _subscription?.cancel();
    _subscription = null;
    _finishStreaming(interrupted: true);
  }

  Future<void> _finishStreaming({bool interrupted = false}) async {
    final id = _streamingId;
    final text = _streaming;
    if (id == null) return;
    final finalText = interrupted ? '$text\n（已停止）' : text;
    await _repo.updateMessage(id, finalText);
    final convId = _conversationId;
    if (convId != null) {
      await _repo.touchConversation(convId);
      final list = await _repo.conversations();
      final msgs = await _repo.messages(convId);
      if (!mounted) return;
      setState(() {
        _conversations = list;
        _messages = msgs;
        _streaming = '';
        _streamingId = null;
        _sending = false;
      });
    } else if (mounted) {
      setState(() {
        _streaming = '';
        _streamingId = null;
        _sending = false;
      });
    }
    _scrollToBottom();
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    final convId = _conversationId;
    if (text.isEmpty || _sending || convId == null) return;

    final cfg = _settings.settings;
    if (!cfg.isConfigured) {
      _toast('还没有填密钥，先去设置里填一下');
      return;
    }

    _input.clear();
    setState(() {
      _sending = true;
      _streaming = '';
    });

    await _repo.addMessage(convId, 'user', text);
    final aiId = await _repo.addMessage(convId, 'assistant', '');
    if (!mounted) return;

    final history = <Map<String, String>>[];
    if (cfg.systemPrompt.trim().isNotEmpty) {
      history.add({'role': 'system', 'content': cfg.systemPrompt.trim()});
    }
    for (final m in _messages) {
      if (m.text.trim().isEmpty) continue;
      history.add({'role': m.role, 'content': m.text});
    }
    history.add({'role': 'user', 'content': text});

    final preview = ChatMessage(
      id: aiId,
      convId: convId,
      role: 'assistant',
      text: '',
      createdAt: DateTime.now().millisecondsSinceEpoch,
    );
    setState(() {
      _messages = <ChatMessage>[..._messages, preview];
      _streamingId = aiId;
    });
    _scrollToBottom();

    try {
      final stream = await LlmClient.streamChat(
        baseUrl: cfg.baseUrl,
        apiKey: cfg.apiKey,
        model: cfg.model,
        messages: history,
        temperature: cfg.temperature,
      );
      final buffer = StringBuffer();
      _subscription = stream.listen(
        (chunk) {
          buffer.write(chunk);
          if (!mounted) return;
          setState(() => _streaming = buffer.toString());
          _scrollToBottom();
        },
        onError: (Object error) {
          if (!mounted) return;
          _streaming = '出错了：$error';
          setState(() {});
          _finishStreaming();
        },
        onDone: () {
          if (!mounted) return;
          _finishStreaming();
        },
        cancelOnError: true,
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _streaming = '连不上服务器：$error';
      });
      await _finishStreaming();
    }
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openSettings() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const SettingsPage()),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 4,
        title: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: theme.colorScheme.primaryContainer,
              backgroundImage: _profile.aiAvatarImage,
              child: _profile.aiAvatarImage == null
                  ? Text(
                      _profile.aiName.isEmpty
                          ? '鱼'
                          : _profile.aiName.substring(0, 1),
                      style: const TextStyle(fontSize: 16),
                    )
                  : null,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _profile.aiName.isEmpty ? '大肥鱼' : _profile.aiName,
                    style: const TextStyle(fontSize: 16),
                  ),
                  const Text(
                    '大肥鱼',
                    style: TextStyle(fontSize: 11, color: Colors.grey),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: '设置',
            icon: const Icon(Icons.settings_outlined),
            onPressed: _openSettings,
          ),
        ],
      ),
      drawer: Drawer(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: FilledButton.icon(
                  onPressed: _newConversation,
                  icon: const Icon(Icons.add),
                  label: const Text('新的对话'),
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: _conversations.isEmpty
                    ? const Center(child: Text('还没有对话'))
                    : ListView.builder(
                        itemCount: _conversations.length,
                        itemBuilder: (context, index) {
                          final c = _conversations[index];
                          final selected = c.id == _conversationId;
                          return ListTile(
                            selected: selected,
                            leading: const Icon(Icons.chat_bubble_outline,
                                size: 20),
                            title: Text(
                              c.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: IconButton(
                              icon: const Icon(Icons.delete_outline, size: 20),
                              onPressed: () => _deleteConversation(c.id),
                            ),
                            onTap: () => _openConversation(c.id),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(child: _buildMessages(theme)),
          _buildInput(theme),
        ],
      ),
    );
  }

  Widget _buildMessages(ThemeData theme) {
    if (_messages.isEmpty && !_sending) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.water,
                  size: 64, color: theme.colorScheme.primary.withOpacity(0.4)),
              const SizedBox(height: 16),
              Text(
                _profile.aiName.isEmpty ? '大肥鱼' : _profile.aiName,
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              const Text(
                '想聊什么，直接说',
                style: TextStyle(color: Colors.grey),
              ),
            ],
          ),
        ),
      );
    }

    final items = <Widget>[];
    for (final m in _messages) {
      final isStreamingBubble =
          _sending && m.id == _streamingId && _streaming.isNotEmpty;
      final text = isStreamingBubble ? _streaming : m.text;
      if (text.isEmpty) continue;
      items.add(_Bubble(
        isMine: m.role == 'user',
        text: text,
        avatar: m.role == 'user' ? _profile.myAvatarImage : _profile.aiAvatarImage,
        fallback: m.role == 'user'
            ? (_profile.myName.isEmpty ? '我' : _profile.myName.substring(0, 1))
            : (_profile.aiName.isEmpty ? '鱼' : _profile.aiName.substring(0, 1)),
        trailingCursor: isStreamingBubble,
      ));
    }

    if (_sending && _streaming.isEmpty) {
      items.add(const Padding(
        padding: EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        child: Row(
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 10),
            Text('正在想…', style: TextStyle(color: Colors.grey)),
          ],
        ),
      ));
    }

    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.symmetric(vertical: 12),
      itemCount: items.length,
      itemBuilder: (context, index) => items[index],
    );
  }

  Widget _buildInput(ThemeData theme) {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          border: Border(
            top: BorderSide(color: theme.dividerColor.withOpacity(0.4)),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: _input,
                minLines: 1,
                maxLines: 5,
                textInputAction: TextInputAction.newline,
                decoration: InputDecoration(
                  hintText: '跟大肥鱼说点什么…',
                  filled: true,
                  fillColor: theme.colorScheme.surfaceContainerHighest,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(20),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            _sending
                ? IconButton.filled(
                    tooltip: '停止',
                    onPressed: _stop,
                    icon: const Icon(Icons.stop),
                  )
                : IconButton.filled(
                    tooltip: '发送',
                    onPressed: _send,
                    icon: const Icon(Icons.arrow_upward),
                  ),
          ],
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.isMine,
    required this.text,
    required this.avatar,
    required this.fallback,
    required this.trailingCursor,
  });

  final bool isMine;
  final String text;
  final ImageProvider<Object>? avatar;
  final String fallback;
  final bool trailingCursor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bubbleColor =
        isMine ? theme.colorScheme.primary : theme.colorScheme.surfaceContainerHighest;
    final textColor =
        isMine ? theme.colorScheme.onPrimary : theme.colorScheme.onSurface;

    final bubble = Flexible(
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: bubbleColor,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(isMine ? 16 : 4),
            bottomRight: Radius.circular(isMine ? 4 : 16),
          ),
        ),
        child: Text(
          trailingCursor ? '$text▍' : text,
          style: TextStyle(color: textColor, fontSize: 15, height: 1.45),
        ),
      ),
    );

    final avatarWidget = CircleAvatar(
      radius: 16,
      backgroundColor: theme.colorScheme.secondaryContainer,
      backgroundImage: avatar,
      child: avatar == null
          ? Text(fallback, style: const TextStyle(fontSize: 13))
          : null,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: isMine ? MainAxisAlignment.end : MainAxisAlignment.start,
        children: isMine
            ? [bubble, const SizedBox(width: 8), avatarWidget]
            : [avatarWidget, const SizedBox(width: 8), bubble],
      ),
    );
  }
}
