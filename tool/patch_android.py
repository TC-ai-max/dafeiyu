"""CI 里对 flutter create 生成的 android 工程做最小改动。

只做三件事：
1. minSdk 钉到 23；
2. 关闭 release 构建的 lint 检查（image_picker 的 Java 源码会让 lint 崩溃）；
3. 应用名改成中文「大肥鱼」。
"""
import os

ROOT = "android"

GRADLE_KTS = os.path.join(ROOT, "app", "build.gradle.kts")
GRADLE_GROOVY = os.path.join(ROOT, "app", "build.gradle")
MANIFEST = os.path.join(ROOT, "app", "src", "main", "AndroidManifest.xml")


def patch_kts(path):
    s = open(path).read()
    if "abortOnError" not in s:
        s = s.replace(
            "android {",
            "android {\n"
            "    lint {\n"
            "        checkReleaseBuilds = false\n"
            "        abortOnError = false\n"
            "    }",
            1,
        )
    s = s.replace("minSdk = flutter.minSdkVersion", "minSdk = 23")
    s = s.replace("minSdkVersion flutter.minSdkVersion", "minSdkVersion = 23")
    open(path, "w").write(s)
    print("patched", path)


def patch_groovy(path):
    s = open(path).read()
    if "abortOnError" not in s:
        s = s.replace(
            "android {",
            "android {\n"
            "    lintOptions {\n"
            "        checkReleaseBuilds false\n"
            "        abortOnError false\n"
            "    }",
            1,
        )
    s = s.replace("minSdkVersion flutter.minSdkVersion", "minSdkVersion 23")
    open(path, "w").write(s)
    print("patched", path)


def patch_manifest(path):
    s = open(path).read()
    s = s.replace('android:label="dafeiyu"', 'android:label="大肥鱼"')
    # flutter create 的主 manifest 不带联网权限，release 包会连不上网
    if "android.permission.INTERNET" not in s:
        s = s.replace(
            "<application",
            '<uses-permission android:name="android.permission.INTERNET" />\n    <application',
            1,
        )
    open(path, "w").write(s)
    print("patched", path)


if os.path.exists(GRADLE_KTS):
    patch_kts(GRADLE_KTS)
if os.path.exists(GRADLE_GROOVY):
    patch_groovy(GRADLE_GROOVY)
if os.path.exists(MANIFEST):
    patch_manifest(MANIFEST)

# 打印出来方便在日志里确认
for p in (GRADLE_KTS, GRADLE_GROOVY, MANIFEST):
    if os.path.exists(p):
        for i, line in enumerate(open(p), 1):
            if "minSdk" in line or "abortOnError" in line or "android:label" in line:
                print(f"{p}:{i}: {line.rstrip()}")
