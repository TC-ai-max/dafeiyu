import 'db.dart';

/// 一条会话。
class Conversation {
  final int id;
  final String title;
  final int updatedAt;

  const Conversation({
    required this.id,
    required this.title,
    required this.updatedAt,
  });

  factory Conversation.fromMap(Map<String, Object?> m) => Conversation(
        id: m['id'] as int,
        title: m['title'] as String,
        updatedAt: m['updated_at'] as int,
      );
}

/// 一条消息。
class ChatMessage {
  final int id;
  final int convId;
  final String role; // user / assistant
  final String text;
  final int createdAt;

  const ChatMessage({
    required this.id,
    required this.convId,
    required this.role,
    required this.text,
    required this.createdAt,
  });

  factory ChatMessage.fromMap(Map<String, Object?> m) => ChatMessage(
        id: m['id'] as int,
        convId: m['conv_id'] as int,
        role: m['role'] as String,
        text: m['text'] as String,
        createdAt: m['created_at'] as int,
      );
}

class ChatRepository {
  Future<int> createConversation(String title) async {
    final db = await AppDatabase.instance.database;
    return db.insert('conversations', {
      'title': title,
      'updated_at': DateTime.now().millisecondsSinceEpoch,
    });
  }

  Future<List<Conversation>> conversations() async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query('conversations', orderBy: 'updated_at DESC');
    return rows.map(Conversation.fromMap).toList();
  }

  Future<void> deleteConversation(int id) async {
    final db = await AppDatabase.instance.database;
    await db.delete('messages', where: 'conv_id = ?', whereArgs: [id]);
    await db.delete('conversations', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> touchConversation(int id, {String? title}) async {
    final db = await AppDatabase.instance.database;
    final values = <String, Object?>{
      'updated_at': DateTime.now().millisecondsSinceEpoch,
    };
    if (title != null) values['title'] = title;
    await db.update('conversations', values, where: 'id = ?', whereArgs: [id]);
  }

  Future<List<ChatMessage>> messages(int convId) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query(
      'messages',
      where: 'conv_id = ?',
      whereArgs: [convId],
      orderBy: 'id ASC',
    );
    return rows.map(ChatMessage.fromMap).toList();
  }

  Future<int> addMessage(int convId, String role, String text) async {
    final db = await AppDatabase.instance.database;
    return db.insert('messages', {
      'conv_id': convId,
      'role': role,
      'text': text,
      'created_at': DateTime.now().millisecondsSinceEpoch,
    });
  }

  Future<void> updateMessage(int id, String text) async {
    final db = await AppDatabase.instance.database;
    await db.update('messages', {'text': text}, where: 'id = ?', whereArgs: [id]);
  }
}
