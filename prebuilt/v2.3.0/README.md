# v2.3.0 编译补丁包

发布日期：2026-11-03。包含本机已安装、经过验证的五个原创 universal 动态库（arm64 + x86_64）：

- ndm_categories.dylib：侧栏五类中文标签，只改显示，不改内部分类键。
- ndm_routing.dylib：按最终文件后缀选择中文保存目录。
- ndm_theme.dylib：现有蓝色主题。
- ndm_confirm.dylib：现有浏览器下载确认与改名。
- ndm_statusicon.dylib：现有状态栏图标。

[下载 ZIP](../ndm2-bluemod-v2.3.0-universal.zip) · [SHA-256](SHA256SUMS)

## 适用范围

仅适用于当前修改版 NeatDownloadManager 1.4 build 24，安装前脚本会检查两种架构的代码段 SHA-256。其他版本会停止，不应跳过检查。此包不包含第三方主程序、数据库、用户文件或证书私钥。

本机 arm64 已实测：exe/pkg/dmg、zip/rar/7z、未知/无后缀、中文文件名与大写后缀、重名、暂停续传，以及浏览器扩展协议入口中改名后分类。成功测试文件 SHA-256 均一致。x86_64 已编译、静态检查，未实际运行；不代表全部网站和协议都已验证。

## 安装

先完全退出 NDM，备份应用，复制一份作为 staging。解压后在包目录运行：

```sh
bash scripts/install_prebuilt.sh /absolute/path/to/staging/NeatDownloadManager.app "$PWD"
```

验签通过后，将 staging 应用覆盖原来固定的 `/Applications/NeatDownloadManager.app` 路径。设置 → 常规 → 启用“创建分类文件夹”。

默认分类：安装包 → 下载目录/应用程序，压缩包 → 下载目录/压缩文件，其他已识别类型进入相应目录，未知/无后缀 → 下载目录/杂项。不会搬迁已有文件。

自定义规则可放在 `~/Library/Application Support/com.NeatDownloadManager/folder-rules.json`；未提供时读取 App 内默认规则。编辑外部规则无需重签。完整说明见包内 `docs/AUTO_FOLDERS.md`。

## 固定签名

本包及正式安装脚本使用既有本地身份 `TutorialQuickSend Local Signing`，SHA-1 `1DDCB3B175991894FC207A24F0B13D5C41F502B6`。身份缺失时停止，绝不退回临时签名。私钥不随包分发。

其他用户必须使用自己的长期签名身份并相应调整本地构建流程，不能借此获得原作者的身份。本地证书签名不等于 Apple 公证。此次在本机代码与资源更新前后，主应用 designated requirement 一致；未据此保证系统隐私权限永久保留。旧临时签名迁移可能需重新授权一次。
