import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 聊天双方的名字和头像。用户随时能换。
class UserProfile {
  const UserProfile({
    this.myName = '我',
    this.myAvatar = '',
    this.aiName = '大肥鱼',
    this.aiAvatar = '',
  });

  final String myName;
  final String myAvatar;
  final String aiName;
  final String aiAvatar;
}

class ProfileStore extends ChangeNotifier {
  ProfileStore._();

  static final ProfileStore instance = ProfileStore._();

  static const _kMyName = 'profile_my_name';
  static const _kMyAvatar = 'profile_my_avatar';
  static const _kAiName = 'profile_ai_name';
  static const _kAiAvatar = 'profile_ai_avatar';

  UserProfile _profile = const UserProfile();

  UserProfile get profile => _profile;

  String get myName =>
      _profile.myName.trim().isEmpty ? '我' : _profile.myName.trim();

  String get aiName =>
      _profile.aiName.trim().isEmpty ? '大肥鱼' : _profile.aiName.trim();

  /// 头像图片；没设置或文件不在就返回 null。
  ImageProvider<Object>? get myAvatarImage => _load(_profile.myAvatar);

  ImageProvider<Object>? get aiAvatarImage => _load(_profile.aiAvatar);

  bool get hasMyAvatar => myAvatarImage != null;

  bool get hasAiAvatar => aiAvatarImage != null;

  static ImageProvider<Object>? _load(String path) {
    if (path.isEmpty) return null;
    final file = File(path);
    if (!file.existsSync()) return null;
    return FileImage(file);
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _profile = UserProfile(
      myName: prefs.getString(_kMyName) ?? '我',
      myAvatar: prefs.getString(_kMyAvatar) ?? '',
      aiName: prefs.getString(_kAiName) ?? '大肥鱼',
      aiAvatar: prefs.getString(_kAiAvatar) ?? '',
    );
    notifyListeners();
  }

  Future<void> setNames({String? myName, String? aiName}) async {
    _profile = UserProfile(
      myName: myName ?? _profile.myName,
      myAvatar: _profile.myAvatar,
      aiName: aiName ?? _profile.aiName,
      aiAvatar: _profile.aiAvatar,
    );
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    if (myName != null) await prefs.setString(_kMyName, myName);
    if (aiName != null) await prefs.setString(_kAiName, aiName);
  }

  /// 从相册选一张，复制进 App 目录，返回是否成功。
  Future<bool> pickAvatar({required bool forMe}) async {
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 640,
        maxHeight: 640,
        imageQuality: 88,
      );
      if (picked == null) return false;

      final dir = await getApplicationDocumentsDirectory();
      final target = p.join(
        dir.path,
        forMe ? 'avatar_me.jpg' : 'avatar_ai.jpg',
      );
      await File(picked.path).copy(target);

      final old = forMe ? _profile.myAvatar : _profile.aiAvatar;
      if (old.isNotEmpty && old != target) {
        final f = File(old);
        if (await f.exists()) await f.delete();
      }

      _profile = UserProfile(
        myName: _profile.myName,
        myAvatar: forMe ? target : _profile.myAvatar,
        aiName: _profile.aiName,
        aiAvatar: forMe ? _profile.aiAvatar : target,
      );
      notifyListeners();

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(forMe ? _kMyAvatar : _kAiAvatar, target);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> clearAvatar({required bool forMe}) async {
    final old = forMe ? _profile.myAvatar : _profile.aiAvatar;
    if (old.isNotEmpty) {
      final f = File(old);
      if (await f.exists()) await f.delete();
    }
    _profile = UserProfile(
      myName: _profile.myName,
      myAvatar: forMe ? '' : _profile.myAvatar,
      aiName: _profile.aiName,
      aiAvatar: forMe ? _profile.aiAvatar : '',
    );
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(forMe ? _kMyAvatar : _kAiAvatar, '');
  }
}
