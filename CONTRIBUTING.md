# 参与开发

先阅读[项目结构](docs/architecture.md)和[开发规范](docs/coding-standards.md)。增加主题时可直接参考[双端示例](docs/theme-development.md)。

## 本地检查

在仓库根目录执行与当前平台对应的命令。离线测试使用模拟数据，无需登录 Codex。

| 范围 | 命令 |
| --- | --- |
| 仓库结构和主题清单 | `python3 scripts/check.py` |
| macOS 本机 | `sh start.command --test` |
| macOS 通用包 | `sh start.command --test --universal --package` |
| macOS 绘制开销 | `sh tests/Performance/check.sh` |
| Windows 主程序、离线测试和源码包 | `.\build.ps1 -Test -Package` |

涉及注册清单时同时检查打包后的菜单预览。涉及窗口行为时验证卡片与球体切换、金色刻度、菜单栏或托盘、四边收起与恢复、重启后位置和偏好。性能变化请记录设备和测量方式，参见[性能检查](docs/performance.md)。

## 提交说明

说明改动影响的平台和用户行为，列出已运行的检查和未覆盖的环境。界面变化附同一数据状态的对比图。不要提交本地配置、真实会话、构建缓存或带个人额度的截图。

[桌面构建工作流](.github/workflows/desktop.yml) 在推送和拉取请求时运行，也支持手动触发。它使用两套原生构建环境，产物保留 7 天。
