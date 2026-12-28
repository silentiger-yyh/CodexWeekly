# CodexWeekly 开发提示

- 先按 [架构说明](docs/architecture.md) 定位对应平台和模块，遵循[开发规范](docs/coding-standards.md)。保留用户已有改动、应用标识、旧版配置及根目录启动参数。
- 新主题使用独立的 `themes/名称` 目录和 [catalog.json](themes/catalog.json)。按[接入示例](docs/theme-development.md)添加两端实现。生成的注册代码仅供构建使用。
- 修改额度解析时补充 [共享样例](tests/Fixtures/quota.json)。测试用临时配置和模拟 CLI，避免改写个人偏好。不要将登录数据或真实会话加入仓库。
- 先运行 `python3 scripts/check.py`。在 macOS 运行 `sh start.command --test`，在 Windows 运行 `.\build.ps1 -Test`。改动渲染或动画时同时核对[性能和交互](docs/performance.md)。
- 报告验证所用的平台，区分本机运行、交叉编译和待 CI 验证的部分。
