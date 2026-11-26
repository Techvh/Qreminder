# Qreminder

Qreminder 是一个原生 macOS 小工具，可以把选中的日期或时间描述保存到系统「提醒事项」。macOS 按需启动应用，关闭窗口后应用退出。

## 使用

1. 把 Qreminder.app 放进「应用程序」。
2. 在支持 macOS「服务」的应用中选中文字，右键选择「服务 → 用 Qreminder 创建提醒」。也可以打开 Qreminder 直接粘贴。
3. 确认时间，按需选择提前提醒、重复或紧急，然后保存。首次保存时需要允许 Qreminder 访问「提醒事项」。

例如，选中「明天下午 15:00 ~ 15:30」会预填明天 15:00。重复支持每天、每周、每月和每年。

「提前提醒」和「紧急」使用 Apple 的私有 ReminderKit 接口，取决于系统版本和所用列表。「紧急」需要 macOS 26.2 或更新版本，闹钟通过 iCloud 同步到「查找」中用于共享你位置的 iPhone 或 iPad。

## 构建

需要 macOS 14 或更新版本及兼容的 Xcode Command Line Tools。在仓库目录运行：

```sh
./build.sh
```

产物为 `build/Qreminder.app`，包含 Apple Silicon 和 Intel 两种架构。构建脚本使用临时签名，重新构建后 macOS 可能再次要求授权。
