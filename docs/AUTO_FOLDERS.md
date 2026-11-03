# 自动分类目录（2026-11-03）

已部署于 `/Applications/NeatDownloadManager.app`，适用于当前修改版 NDM 1.4 build 24。

启用：设置 → 常规 →「创建分类文件夹」。关闭此项恢复 NDM 的单一下载目录行为。修改默认下载目录后，分类子文件夹随之变化。

默认映射：

| 文件类型 | 下载目录下的子文件夹 |
|---|---|
| exe、pkg、dmg、msi、msix、appx、apk、deb、rpm、app | 应用程序 |
| zip、rar、7z、tar、gz、bz2、xz、tgz 等 | 压缩文件 |
| 常见视频 | 视频 |
| 常见音频 | 音频 |
| 常见文档 | 文档 |
| 常见图片 | 图片 |
| 未知后缀、无后缀 | 杂项 |

按最终文件名的后缀分类，大小写不敏感；不执行或打开下载内容。已有下载、已有文件及具有明确保存路径的续传任务不搬迁。

用户规则文件：`~/Library/Application Support/com.NeatDownloadManager/folder-rules.json`。`folders` 是“文件夹名 → 小写后缀数组”，`fallback` 是兜底文件夹。每次新任务选目录时读取，编辑规则无需修改 App、无需重签。`enabled:false` 关闭自定义映射（此时服从原生分类设置）。无效规则或无法安全读取文件名时回退原生行为。默认跟随 NDM 下载根目录；可选 `root` 字符串指定绝对路径或 `~/...`。

## 实现依据与边界

之前仅修改 NeatDownloadWindow init 的 finalOutputPath 参数不生效，是因为实际路径由 C++ SegmentManager 决定。

当前方案 hook `+[NeatNsUtils getSettingCategoryFolders]` 和 `+[NeatNsUtils getAppOutputPath]`，只在已确认的 SegmentManager 路径选择调用点生效。arm64 从 x19、x86_64 从 r15 读取 SegmentManager（通过轻量汇编 IMP 保留原始调用现场）。最终文件名是 SegmentManager +0x50 的 UTF-32 libc++ 字符串；仅经 mach_vm_read_overwrite 安全读取，不写 C++ 对象。具有固定输出目录的 engine +0x560 标记保持原行为。

两个调用点之间使用线程局部目录缓冲，避免并发任务串目录。仅对当前任务抑制原生英文分类后缀，让原引擎自己创建文件、处理重名、继续下载并写入数据库 folderpath。补丁不自行移动下载文件、不重写 SQL、不改分类键、不修改可执行内存。侧栏分类仍服从 NDM 原来的五类，目录分类可以更细。

此实现依赖当前二进制布局；`verify_routing_target.py` 固定检查两种架构的 __text SHA-256，未知版本停止构建，必须重新分析。运行时另有代码指纹检查。

## 构建与签名

先备份并准备停止使用的 staging 副本，再运行：

```sh
bash scripts/build_routing.sh /absolute/path/to/staging/NeatDownloadManager.app
```

最后由 `resign.sh` 使用已有 TutorialQuickSend Local Signing 证书，固定 Bundle ID 与 designated requirement，签完严格验证。已安装的版本应覆盖同一 `/Applications/NeatDownloadManager.app` 路径。证书缺失时停止，不生成新证书、不退回临时签名。签名完成后不得再修改 App 内文件。

## 实测

本机 arm64：exe/pkg/dmg、7z/rar/zip、未知后缀、无后缀短文件名均进入预期中文目录；服务器 Content-Disposition 返回中文文件名和大写 DMG 正常；重名自动生成 `(1)`；暂停后继续下载成功；各文件 SHA-256 与源数据一致。

使用已安装扩展相同的本机 WebSocket 协议触发浏览器下载入口，确认窗口中将 zip 改名为 pkg 后，正常下载到“应用程序”，文件校验一致。这验证了主程序的扩展请求入口，未覆盖浏览器扩展在各网站的捕获行为。

本轮前原有 15 条下载记录逐字段保持一致。x86_64 完成编译与静态调用点检查，未做实际运行测试；多连接和续传在本机 HTTP 服务验证，未覆盖所有外网/嗅探视频/FTP 场景。现有确认窗口的任意“保存到”覆盖功能仍是之前的已知限制，本补丁提供自动分类目录。
