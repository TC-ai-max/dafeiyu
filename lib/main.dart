import 'package:flutter/material.dart';

import 'core/app_theme.dart';
import 'data/profile_store.dart';
import 'data/settings_store.dart';
import 'pages/chat_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const DaFeiYuApp());
}

class DaFeiYuApp extends StatefulWidget {
  const DaFeiYuApp({super.key});

  @override
  State<DaFeiYuApp> createState() => _DaFeiYuAppState();
}

class _DaFeiYuAppState extends State<DaFeiYuApp> {
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    await SettingsStore.instance.load();
    await ProfileStore.instance.load();
    if (mounted) setState(() => _ready = true);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '大肥鱼',
      debugShowCheckedModeBanner: false,
      theme: buildLightTheme(),
      darkTheme: buildDarkTheme(),
      themeMode: ThemeMode.system,
      locale: const Locale('zh', 'CN'),
      home: _ready
          ? const ChatPage()
          : const Scaffold(body: Center(child: CircularProgressIndicator())),
    );
  }
}
