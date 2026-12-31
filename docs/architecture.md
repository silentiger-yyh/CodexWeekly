# 项目结构

CodexWeekly 有 macOS 和 Windows 两套原生实现。两端共享主题清单、材质与动效源码、额度样例，各自使用原有的窗口、绘图、进程和设置接口。这里的分层是源码职责划分，编译后每个平台仍然只有一个应用。

## 代码放在哪里

| 目录 | macOS | Windows |
| --- | --- | --- |
| App | [MacMain](../src/macOS/App/MacMain.swift) 处理入口和命令行，[MacWidget](../src/macOS/App/MacWidget.swift) 协调视图 | [Program](../src/Windows/App/Program.cs) 管理单实例，[Widget](../src/Windows/App/Widget.cs) 协调托盘和窗口 |
| Core | [WeeklyQuota](../src/macOS/Core/WeeklyQuota.swift) 和 [QuotaState](../src/macOS/Core/QuotaState.swift) 解析与维护读数 | [Quota](../src/Windows/Core/Quota.cs) 和 [Json](../src/Windows/Core/Json.cs) 解析读数、计算匀速值 |
| Services | [QuotaMonitor](../src/macOS/Services/QuotaMonitor.swift) 调度刷新，[MacSource](../src/macOS/Services/MacSource.swift) 查询和读取缓存 | [UsageMonitor](../src/Windows/Services/UsageMonitor.cs) 调度 [CodexClient](../src/Windows/Services/CodexClient.cs) 和 [Sessions](../src/Windows/Services/Sessions.cs) |
| Settings | [WidgetSettings](../src/macOS/Settings/WidgetSettings.swift) 封装 UserDefaults | [WidgetSettings](../src/Windows/Settings/WidgetSettings.cs) 读写 window.txt |
| Windows | [Edge](../src/macOS/Windows/Edge.swift) 处理几何，[WidgetView](../src/macOS/Windows/WidgetView.swift) 控制输入和滑动 | [IDesktopView](../src/Windows/Windows/IDesktopView.cs) 约定窗口接口，[DockGeometry](../src/Windows/Windows/DockGeometry.cs) 和 [EdgeSlide](../src/Windows/Windows/EdgeSlide.cs) 处理贴边 |
| Views | [卡片](../src/macOS/Views/MacCard.swift)、[菜单栏](../src/macOS/Views/StatusItem.swift)、[右键菜单](../src/macOS/Views/WidgetMenu.swift) | [卡片](../src/Windows/Views/Card.xaml)、[托盘菜单](../src/Windows/Views/Widget.Menu.cs)、[主题选择](../src/Windows/Views/ThemeMenu.cs) |
| Rendering | [MacOrb](../src/macOS/Rendering/MacOrb.swift) 组合原生读数和 [Metal 画面](../src/macOS/Rendering/MaterialFace.swift) | [OrbArt](../src/Windows/Rendering/OrbArt.cs) 合成读数和 [Direct3D 画面](../src/Windows/Rendering/MaterialRenderer.cs)，[FramePacer](../src/Windows/Rendering/FramePacer.cs) 控制绘制频率 |

## 从额度到画面

1. 启动入口恢复偏好和显示位置。macOS 使用当前用户的命名消息端口，Windows 使用会话内的命名事件。重复打开时唤回已有窗口，避免重复创建悬浮球和同步服务。自检和预览命令独立运行。
2. 服务在后台调用本机 Codex。只接受有效期内的 10,080 分钟窗口，剩余额度和根据重置时间推算的金色刻度分别计算。
3. 自动同步间隔为 30 秒。手动同步会重新计时。已有请求未结束时跳过重复请求。Windows 启动时并行读取近期会话，两端在查询失败时都可回退到有效缓存。明确没有周额度后，等待新的在线结果。
4. 服务把状态送回主线程，窗口协调器更新当前可见界面。拖动和贴边使用当前显示器的可用区域。收起后停止常规悬浮球绘制，展开时依据最新额度恢复。
5. 主题只绘制球内内容和装饰。公共渲染层管理进度、文字、刻度和动画暂停。普通主题复用 [Shared](../themes/Shared) 中的场景工具。
6. 悬浮球以 112 个逻辑像素的正方形画布为基准。滑杆按拖动开始时的球心和停靠边计算窗口位置。macOS 预览时变换已有图层，结束时更新绘制精度。Windows 合并连续拖动事件后调整像素画布。卡片和屏幕坐标沿用系统缩放。

## 悬浮球渲染

每款主题的 `.inc` 只描述自己的场景和可选拖尾。两端用相同的 [材质函数](../themes/Shared/Material.inc)、[拖尾工具](../themes/Shared/Trail.inc) 和 [镜片与刻度](../themes/Shared/Lens.inc)。时间以 12 秒为一周期，拖尾根据当前相位计算。静态山峰等背景只在创建材质时绘制一次。随帧更新的参数只有时间、额度、匀速值、采样数和指针状态。

- macOS 将源码打入应用。[MaterialRenderer](../src/macOS/Rendering/MaterialRenderer.swift) 在串行后台队列按需准备 Metal 管线，最多缓存三个程序。屏幕刷新回调提交到独立队列，动画最多有两帧在途。停播两秒后释放场景纹理，保留最后显示的画面。
- Windows 在构建时用 [MaterialCompiler](../scripts/build/MaterialCompiler.cs) 编译 Shader Model 5 程序并嵌入可执行文件。[ComputeDevice](../src/Windows/Rendering/ComputeDevice.cs) 复用 Direct3D 11 设备和缓冲区。原生分层窗口绘制时读取上一帧可用的像素，遇到额度更新或静态帧则立即同步。
- 硬件不可用时沿用各主题的 Swift 和 C# 绘图实现。菜单缩略图使用静态资源，打开菜单时不启动全部主题的动画。

## macOS 右键菜单

[WidgetMenu](../src/macOS/Views/WidgetMenu.swift) 协调系统菜单和面板菜单，共用悬停计时、临时预览和命令处理。面板打开时，[MenuPanel](../src/macOS/Windows/MenuPanel.swift) 根据点击的显示器和悬浮球位置布局，关闭时移除鼠标监听并释放视图。[主面板](../src/macOS/Views/PanelMenuView.swift) 与 [主题网格](../src/macOS/Views/ThemeGallery.swift) 共享当前读数和 [导航状态](../src/macOS/Views/PanelMenuModel.swift)。主题缩略图在构建时生成，只有当前悬停的主题需要动态预览。

## 持久化约定

macOS 保留应用标识和 `origin`、`mode`、`menuOnly`、`edge`、`motion`、`orbTheme`、`pin`、`autoHide`、`orbSizePercent`。旧 `compact` 模式映射到卡片。独立的 `menuStyle` 键记录右键菜单样式，`system` 表示系统菜单，`panel`、缺失或未知值使用面板菜单。

macOS 的 [WidgetPlacement](../src/macOS/Windows/WidgetPlacement.swift) 将显示器 UUID 和展开窗口的相对中心保存在本机的 `widgetDisplay` 中。卡片以标准高度计算中心，内容变高时保持顶边稳定。系统重排屏幕时，先按显示器标识选屏，再换算坐标并限制在可用区域内。收起后的小把手只用于显示。临时回退到主屏、调整置顶和刷新额度都不会覆盖原位置，主动拖动后才切换目标显示器。旧版 `origin` 仍会保留，首次找不到对应屏幕时等屏幕接入再迁移。

Windows 的 `window.txt` 依次保存逻辑横坐标、纵坐标、置顶、模式、自动隐藏、停靠边、动效、主题 ID 和悬浮球大小百分比。旧四行和八行文件仍可读取，模式 1 映射到卡片。两端均将大小限制在 50% 到 200% 之间，旧配置默认使用 100%。

[主题清单](../themes/catalog.json) 按菜单顺序保存分组、标题和稳定 ID。构建脚本分别生成 Swift 和 C# 的类型引用，运行时无需读取 JSON。macOS 保存小写 ID，Windows 保存原始大小写。两端读取均兼容大小写，未知值回退到清单指定的默认主题。

## 构建边界

[应用图标](../assets/icon/CodexWeekly.png) 独立于悬浮球主题。两端构建时读取同一张透明底原图。macOS 通过 [AppIcon.swift](../scripts/build/AppIcon.swift) 和系统工具生成多尺寸 ICNS，Windows 通过 [IconBuilder.cs](../scripts/build/IconBuilder.cs) 生成 ICO。更换图标时，两端都会重新构建相应资源。

根目录的四个启动和构建入口保持现有参数。`scripts/build` 负责选取源文件、增量构建和打包，`scripts/generate` 负责生成注册代码，`scripts/release` 负责 Windows 本地更新。`obj` 是构建中间目录，`bin` 存放可运行程序和压缩包。macOS 在构建时生成菜单缩略图。Windows 嵌入 `assets/previews/ThemeIcons` 下同源导出的缩略图。README 配图保存在 `assets/previews`。

[两端测试](../tests) 读取相同的 [额度样例](../tests/Fixtures/quota.json)。性能测量和功能回归分开说明，见[性能检查](performance.md)。
