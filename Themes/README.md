# 添加悬浮球主题

每款主题在 `Themes/<Name>/` 下有独立的 Swift 与 C# 实现。两个构建脚本自动收集 `Themes/*/*.swift` 和 `Themes/*/*.cs`，源码包也沿用相同目录。每个平台只需添加实现文件，并在对应分组里注册一行。菜单顺序、选中状态、配置恢复、预览和通用测试都从注册表读取。

| 责任 | macOS | Windows |
| --- | --- | --- |
| 分组、顺序、稳定 ID | [MacThemes.swift](../MacThemes.swift) 的 `OrbTheme.sections` | [OrbThemes.cs](../OrbThemes.cs) 的 `OrbThemes.Sections` 和各主题的 `Definition` |
| 通用绘图和动效 | [OrbArtwork](Shared/OrbArtwork.swift)、[OrbStage](Shared/OrbStage.swift) | [SceneFace](Shared/SceneFace.cs)、[OrbFace](Shared/OrbFace.cs) |
| 刻度、进度环、读数 | [OrbScene](Shared/OrbScene.swift)、[MacOrb](../MacOrb.swift) | [OrbArt](../OrbArt.cs) |
| 特殊渲染器 | [NeonFace](Neon/Neon.swift) 调用根目录的 C++ 水球渲染器 | [NeonFace](Neon/Neon.cs) 复用像素缓冲区 |

## 示例 · 萤火

下面的示例会在球心上方添加一颗呼吸的光点。两个平台使用同一个英文 ID，保存时沿用各自的大小写习惯。发布后请保持 ID 稳定，重命名只改显示文字。找不到旧 ID 时回到霓虹水球。

### macOS

创建 `Themes/Firefly/Firefly.swift`。

```swift
import SwiftUI

struct Firefly: OrbArtwork {
    var palette: [Color] { [0xeaffb3, 0x87e782, 0x27a989, 0xeaffb3].map(color) }

    func drawShell(in context: inout GraphicsContext) {
        shell(in: &context, colors: [0x071611, 0x123e2d, 0x0a211a], rim: 0x87e782)
    }

    @MainActor
    func install(in stage: OrbStage) {
        let light = stage.texture(in: CGRect(x: 46, y: 24, width: 20, height: 20)) { c in
            glow(in: &c, at: CGPoint(x: 56, y: 34), radius: 9, color: color(0xbaff83))
        }
        stage.pulse(light, from: 0.2, to: 1, seconds: 1.7)
    }
}
```

在 `OrbTheme.sections` 选定分组的 `themes` 数组中插入 `OrbTheme("firefly", "萤火", Firefly()),`。

- SwiftUI 画布为 112 × 112 点，左上角为原点。裁剪纹理时仍使用全局坐标。`stage.texture` 将裁剪区域换算到 AppKit 坐标，手动设置图层位置时注意 Y 轴向上。
- 在 `install` 中一次性创建图层。将动画挂到 `stage.motion` 下，让系统统一处理暂停与恢复。可用 `pulse`、`loop`、`spin` 或 Core Animation。请为关闭动效时的静态画面设置合理的初始属性。
- 尽量用 `stage.texture(in:)` 限定纹理范围。公共绘制代码按区域分配 3 倍采样的位图。构建脚本会从注册表自动生成 64 × 64 像素的菜单预览，使用模拟额度，无需提交单独的缩略图。
- [Rain](Rain/Rain.swift) 展示了如何同步落点和水纹，[Butterfly](Butterfly/Butterfly.swift) 展示了带转轴的分层运动。

### Windows

创建 `Themes/Firefly/Firefly.cs`。

```csharp
using System;

namespace CodexWeekly
{
    internal sealed class FireflyFace : SceneFace
    {
        internal static readonly OrbTheme Definition = new OrbTheme(
            "Firefly", "萤火", 0xeaffb3, 0x87e782, 0x27a989, side => new FireflyFace(side));

        FireflyFace(int side) : base(side)
        {
            BuildDisc(40, 0x87e782, 0x87e782,
                (x, y, r) => Blend(0x071611, 0x123e2d, r / 40));
        }

        protected override void Animate(OrbMotion motion, double amount)
        {
            double light = 0.6 - 0.4 * Math.Cos(motion.Phase * Math.PI / 1.7);
            Spark(0, -22, 1.8, 0xbaff83, light, 9);
        }
    }
}
```

在 `OrbThemes.Sections` 对应的分组中插入 `FireflyFace.Definition,`。保持 C# 5 和 .NET Framework 4.8 兼容。

- `SceneFace` 以球心为原点，Y 轴向下，单位为 DIP。构造时缓存底图，每帧渲染前会将底图复制到已有缓冲区。
- `motion.Phase` 是动画时间，单位为秒。`amount` 是剩余额度的比例。帧循环中复用像素缓冲区，避免分配对象。可参考 [Sonar](Sonar/Sonar.cs) 的局部扫描。
- 主题代码只负责画面。沿用公共的进度环、金色刻度、读数和可见性控制，保持中心约 48 × 24 的区域有足够对比度。

## 验证

在仓库根目录运行 `sh start.command --test`，Windows PowerShell 使用 `./build.ps1 -Test -Package`。在 Mac 上可直接用模拟数据生成预览图。

```sh
bin/CodexWeekly.app/Contents/MacOS/CodexWeekly --preview-themes themes.png
```

检查两端的 ID、名称和分组顺序，查看 0%、低额度、小数、100% 和无数据状态。手动切换主题后再测试重启恢复、金点提示、关闭动效、贴边收起与展开。示例仅用于接入演练，不在默认主题列表中。
