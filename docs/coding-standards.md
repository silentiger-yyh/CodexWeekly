# 开发规范

## 代码组织

- 从 [项目结构](architecture.md) 找到改动所属的层。额度数学和解析留在 `Core`，文件与进程访问由 `Services` 承担。视图读取已有状态，菜单命令交给应用协调器。
- 每个主题一个目录，通用绘图放到 `themes/Shared`。主题之间不直接引用。对外名称、顺序、分组只在 `themes/catalog.json` 维护。
- 拆分文件时优先按职责划分。只用于一个类型的辅助结构可留在同一文件。C# 的部分类型以 `类型.职责.cs` 命名，便于定位同一窗口的输入和菜单逻辑。
- Swift 类型用 UpperCamelCase，属性和方法用 lowerCamelCase。C# 类型、方法和公开成员用 PascalCase，局部变量及私有字段用 camelCase。将时间、比例和坐标单位写进容易混淆的参数名或注释。

## 格式与兼容性

源文件采用 UTF-8、LF、空格缩进和末尾换行。普通代码缩进 4 格，JSON 与 YAML 缩进 2 格。Swift、C++ 和 C# 的目标行宽为 120。为兼容 Windows PowerShell 5.1，PowerShell 源码使用 ASCII，中文从 UTF-8 清单读取。

保留 macOS 13 部署目标和 Swift 5 语言模式。C++ 使用 C++17，跨 Swift 边界的接口集中在 `OrbRenderer.h`。Windows 继续兼容系统 C# 5 编译器和 .NET Framework 4.8。影响缓存的编译输入应纳入对应构建脚本。

[EditorConfig](../.editorconfig) 提供基础格式。Mac 本地安装的工具链含 `swift-format` 和 `clang-format` 时，可对正在修改的文件使用 [格式化脚本](../scripts/format.sh)。`--check` 只检查，`--write` 写回指定文件。

```sh
sh scripts/format.sh --check src/macOS/Core/QuotaState.swift src/Windows/Settings/WidgetSettings.cs
python3 scripts/check.py
```

仓库检查使用 Python 3 标准库，检查编码、空白、文档链接、Core 的界面依赖和主题清单。实际编译与运行无需 Python。对旧图稿和界面文件按需格式化，减少与本次修改无关的差异。

## 状态和性能

- UI 更新回到主线程或 Dispatcher。后台任务退出时释放进程、句柄和计时器，异步回调避免持有已经关闭的窗口。
- 动画按时间推进。提前生成静态纹理，复用像素缓冲区，读数或位置变化时只更新对应图层。关闭动效、隐藏和睡眠都要覆盖。
- 保留原有配置键、ID 和单位。改动存储格式时补充旧数据读取测试。测试使用模拟输入和临时配置，避免读取用户的登录信息或覆盖个人偏好。
- 先执行[贡献指南](../CONTRIBUTING.md)中的离线检查。改动视觉效果时还要比对相同时间、额度、缩放与动效状态下的画面。
