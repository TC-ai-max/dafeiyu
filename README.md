# 大肥鱼 · DaFeiYu

专属于一个人的 AI 聊天客户端。Flutter + Android，直连 OpenAI 兼容接口，不需要后端。

## 目录

```
lib/
  main.dart              入口，加载设置后进聊天页
  core/app_theme.dart    Material 3 主题
  data/settings_store.dart  Base URL / Key / 模型 / 人设，Key 存系统密钥库
  pages/chat_page.dart   聊天页（第 ① 步为外壳）
  pages/settings_page.dart 设置页
.github/workflows/build-apk.yml  云端打包 APK
```

仓库里只放 Dart 代码和编排文件，`android/` 由 CI 用 `flutter create` 现场生成，不必手写 gradle。

## 本地开发

```bash
flutter pub get
flutter run
```

本机（aarch64 proot）没有 Android SDK，`flutter build apk` 跑不通，打包一律走 GitHub Actions。

## 打包

推到 `main` 分支自动触发，或手动 Run workflow。跑完在 Actions → Artifacts 里下载 `dafeiyu-apk`。

## 进度

- [x] ① 工程骨架 + 设置页
- [ ] ② drift 数据库 + 聊天界面
- [ ] ③ 流式输出
- [ ] ④ 人设注入与上下文裁剪
