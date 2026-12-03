# Android 独立试玩包

包名 `io.github.rinkokawa.shouwang`，桌面名称「守·望」。运行时、美术和 Lua 文件都在包内；可与官方 LÖVE 播放器共存。当前是用于侧载的 ARM 预览 APK，不是 Google Play 的 AAB。

## 构建

准备 JDK 17（`java`、`keytool` 在 PATH 上）、Python 3 + Pillow、Android SDK Build Tools 34.0.0，以及下列两个官方发布文件：

- [LÖVE 11.5 embed-norecording APK](https://github.com/love2d/love-android/releases/download/11.5/love-11.5-android-embed-norecording.apk)
- [Apktool 2.11.1 JAR](https://github.com/iBotPeaches/Apktool/releases/download/v2.11.1/apktool_2.11.1.jar)

在仓库根目录运行。把示例路径替换为本机路径；通过安全提示或本机凭据管理器设置环境变量 `SHOUWANG_KEYSTORE_PASS`。脚本会校验两个下载的 SHA-256，从源码构建（不读取旧 `watchpost.love`），对齐、签名并校验 APK。

```powershell
python tools/build_android.py `
  --template C:\tools\love-11.5-android-embed-norecording.apk `
  --apktool C:\tools\apktool_2.11.1.jar `
  --build-tools "$env:ANDROID_SDK_ROOT\build-tools\34.0.0" `
  --keystore C:\private\shouwang-release.p12
```

默认 alias 为 `shouwang`，可用 `--alias` 修改。`dist/` 下生成 APK 和同名 `.sha256`。发布更新时提高 `--code` 并设置 `--version`。**覆盖安装必须沿用同一签名密钥**。保管并安全备份密钥与密码，不要加入 Git 或上传到 Release。自行构建的开发包可用自己的密钥，但不能直接覆盖已发布的签名版本。

## 设备验证与下载校验

```powershell
adb -d install -r dist/shou-wang-0.1.0-preview.2.apk
adb -d shell am start -W -n io.github.rinkokawa.shouwang/org.love2d.android.GameActivity
Get-FileHash dist/shou-wang-0.1.0-preview.2.apk -Algorithm SHA256
```

将输出与该版本 Release 附带的 `.apk.sha256` 比对。首个预览版已在 KTR2（Android 14，1620×1080）冷启动并进入首关部署画面。
