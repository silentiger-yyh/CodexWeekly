# Codex 周额度

在 Windows 或 macOS 桌面用悬浮球、悬浮窗或卡片查看 Codex 的每周剩余额度。每 30 秒自动刷新，使用本机已登录的 Codex，无需另填 API Key。

## 快速启动

在仓库根目录运行同一条命令。Mac 使用系统终端，Windows 可以使用 Git Bash。

~~~sh
sh start.command
~~~

脚本自动识别操作系统，首次运行时编译对应的原生程序，之后复用已有构建。运行 `sh start.command --platform` 可仅查看识别结果。Linux 不在支持范围内。

| 系统 | 首次编译需要 | 启动方式 | 生成文件 |
| --- | --- | --- | --- |
| Windows 64 位 | .NET Framework 4.8 或更新版本 | 双击 `start.cmd`，无需安装 Git Bash | `bin\CodexWeekly.exe` |
| macOS 13 及以上 | Apple Command Line Tools，包含 Swift 5.9、Clang++ 和 macOS 14 或更新版 SDK | 在终端运行 `sh start.command` | `bin/CodexWeekly.app` |

Mac 初次使用如果缺少编译工具，运行 `xcode-select --install` 完成安装。脚本默认编译当前处理器架构。要同时支持 Apple 芯片与 Intel，运行 `sh start.command --universal --test --package`。该命令检查两个架构并生成 `bin/CodexWeekly-macOS.zip`。本地编译采用临时签名，未经过 Apple 开发者签名与公证。建议在目标 Mac 上从源码编译。

将 Mac 应用拷贝到“应用程序”后即可直接双击使用。菜单栏图标提供显示、隐藏、切换模式、置顶和登录时启动等选项。是否启用登录项由使用者选择，系统可能要求在“系统设置”中批准。

## 如何读数

- 绿色弧线或进度条表示实际剩余，白点表示进度末端，黄点表示匀速消耗时的参考值。实际进度超过黄点，表示当前消耗较慢。
- 黄点位置按距离重置的分钟数除以 10,080 计算。时间差按 UTC 计算，重置时刻按本地时区显示。
- 球体直径 82 个逻辑像素，进度环宽 4.5，从 12 点顺时针延伸。中心只显示剩余百分比。鼠标悬停可看匀速参考值与重置时间。
- 悬浮窗显示简洁标题、进度条和黄点下的参考值。卡片还显示剩余百分比、重置倒计时和日期。

## 操作

双击球体或小窗空白处按“卡片 → 悬浮窗 → 悬浮球 → 卡片”的顺序切换。也可以右键打开菜单，直接选择显示模式、控制动效、切换置顶或立即同步。上次使用的模式和位置会保留。

把控件拖至屏幕工作区四边之一松开，鼠标离开约 0.7 秒后会收起。鼠标移到把手上即可展开。展开后拖离边缘可取消停靠，右键也能关闭贴边自动隐藏。收起或隐藏期间暂停球体动画，额度继续刷新，重新显示时使用最新读数。可以从系统托盘或菜单栏唤回窗口。

Windows 使用 WinForms、WPF 和原生分层窗口。悬浮球静置时使用较低绘制频率，鼠标移入或移动时提速，停住 1.2 秒后恢复。F5 立即同步，Esc 隐藏到托盘。设置保存在 `%LOCALAPPDATA%\CodexWeekly\window.txt`。

macOS 使用 AppKit、Core Animation 和系统菜单栏。悬浮球使用从 Windows 版移植的逐像素绘制算法。光带在读数两侧向外收拢，数字使用系统字体。设置保存在当前用户的应用偏好中。

## 额度来源与隐私

本机 Codex 命令行通过标准输入输出提供只读的 `account/rateLimits/read` 查询。程序识别主窗口或次窗口中的七天额度，不将短周期额度当作周额度。网络请求不会重叠，手动同步后从本次查询重新计时。

Windows 启动或同步失败时、macOS 同步失败时，会按需读取近期本地会话文件末尾的额度事件。程序只使用额度和时间信息，不保存或上传会话内容，不直接读取 `auth.json`。无法联网时可能显示缓存，超过重置时间会清空旧值。切换账号后请立即同步。

Mac 版查找 Codex.app 内置的命令行、Homebrew 安装位置、用户目录和 PATH。若命令行安装到了其他位置，可在启动前指定绝对路径 `CODEX_CLI`。使用自定义 Codex 数据目录时设置 `CODEX_HOME`。

## 构建和验证

~~~sh
sh start.command --build
sh start.command --test
~~~

`--build` 只编译，`--test` 编译并运行离线测试，`--force` 忽略缓存。PowerShell 用户可以在两种系统上运行 `./build.ps1 -Test` 或 `./build.ps1 -Run`。仓库的手动工作流 **Check desktop builds** 在 macOS 和 Windows 上分别构建并执行离线检查，不依赖个人登录状态。

Windows 本地更新和附加检查可在 PowerShell 中执行。更新脚本只会在程序有变化且通过检查后替换目标目录中的文件。正在运行的程序会自动重启，关闭的程序会保持关闭。

~~~powershell
.\build.ps1 -Test -Package
.\publish.ps1 -Destination 'D:\CodexWeekly'
.\obj\Tests.exe --ball
.\obj\Tests.exe --edges
~~~

Windows 上额外提供 `--live` 和 `--interval` 两项可选检查。前者读取本机已登录的 Codex 额度，后者实测两次查询的启动间隔。
