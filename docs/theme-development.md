# 添加悬浮球主题

以“萤火”为例，在 `themes/Firefly/` 中创建两端共享的 `Firefly.inc` 和兼容绘图实现 `Firefly.swift`、`Firefly.cs`，然后在 [catalog.json](../themes/catalog.json) 的目标分组 `themes` 数组里加入一个对象。

```json
{ "id": "Firefly", "title": "萤火" }
```

目录、文件名和代码类型都沿用大写字母开头的英文 ID。标题、分组和顺序以清单为准。`rounded` 是早期的字体选项，新主题使用统一读数。`customFace` 用于霓虹水球等自行实现 OrbFace 的兼容主题，普通主题省略这两项。

构建时，两个[生成脚本](../scripts/generate)分别为 Swift 和 C# 写入注册代码。菜单、偏好恢复、预览和通用测试读取同一组主题。具体绘制代码可以参考下表。

| 责任 | macOS | Windows |
| --- | --- | --- |
| 主题定义与恢复 | [OrbTheme](../src/macOS/Rendering/MacThemes.swift) | [OrbThemes](../src/Windows/Rendering/OrbThemes.cs) |
| 硬件渲染 | [Metal](../src/macOS/Rendering/MaterialRenderer.swift) | [Direct3D 11](../src/Windows/Rendering/MaterialRenderer.cs) |
| 兼容绘图和动效 | [OrbArtwork](../themes/Shared/OrbArtwork.swift)、[OrbStage](../themes/Shared/OrbStage.swift) | [SceneFace](../themes/Shared/SceneFace.cs)、[OrbFace](../themes/Shared/OrbFace.cs) |
| 刻度、进度环、读数 | [Lens](../themes/Shared/Lens.inc)、[OrbReadout](../src/macOS/Rendering/OrbReadout.swift) | [Lens](../themes/Shared/Lens.inc)、[OrbArt](../src/Windows/Rendering/OrbArt.cs) |
| 特殊渲染器 | [NeonFace](../themes/Neon/Neon.swift) 调用 [C++ 渲染器](../src/macOS/Rendering/OrbRenderer.cpp) | [NeonFace](../themes/Neon/Neon.cs) 复用像素缓冲区 |

## 示例 · 萤火

下面的示例会在球心上方添加一颗呼吸的光点。两个平台使用同一个英文 ID，保存时沿用各自的大小写习惯。发布后请保持 ID 稳定，重命名只改显示文字。找不到旧 ID 时回到霓虹水球。

### 共享材质

在 `themes/Firefly/Firefly.inc` 中定义颜色和主函数。坐标原点在球心，半径为 1，Y 轴向上。`w.t` 是 12 秒周期内的进度，`w.a` 是相应弧度。`w.amount` 和 `w.pace` 为 0 到 1 的比例，负数表示暂无数据。颜色、读数对比度、反射、刻度与透明度由 [Lens.inc](../themes/Shared/Lens.inc) 合成。

```cpp
#define HUE_A float3(.90, 1., .70)
#define HUE_B float3(.16, .66, .54)
#define EDGE float3(.53, .91, .51)

float3 art(Scene w, float2 p) {
    float3 c = mix(float3(.03, .09, .07), float3(.08, .25, .15), saturate(length(p)));
    float d = length(p - float2(0., .54));
    float glow = .6 - .4 * cos(7. * w.a);
    return c + HUE_A * glow * (bell(d, .043) + .3 * bell(d, .18));
}
```

- 两端共享 [Material.inc](../themes/Shared/Material.inc) 的数学与采样函数。每个主题独立编译，使用 Metal 和 HLSL 都支持的语法。无需在主题内写 `#include`。
- 默认只上传噪声场的红通道。需要第二通道时，`#define SECOND_CHANNEL 1` 选择原始绿色，`2` 选择原始蓝色。第二通道均通过 `.y` 读取。
- 静态场景可以定义 `#define BAKE` 和 `float4 back(Noise f, float2 p)`，在 `art` 中用 `backgroundAt(w, p)` 读取。参考[极夜雪峰](../themes/Alpine/Alpine.inc)。
- 需要拖尾时添加 `#define HAS_TRAIL` 和 `float3 flight(Scene w, float2 p, float3 c, float r, float theta)`，使用 [Trail.inc](../themes/Shared/Trail.inc) 中的函数按相位计算。参考[霓虹水球](../themes/Neon/Neon.inc)。新增带拖尾的主题时，同步更新 [MaterialChecks](../tests/macOS/MaterialChecks.swift) 中的预期列表。

### macOS 兼容绘图

创建 `themes/Firefly/Firefly.swift`。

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

- SwiftUI 画布为 112 × 112 点，左上角为原点。裁剪纹理时仍使用全局坐标。`stage.texture` 将裁剪区域换算到 AppKit 坐标，手动设置图层位置时注意 Y 轴向上。
- 在 `install` 中一次性创建图层。将动画挂到 `stage.motion` 下，让系统统一处理暂停与恢复。可用 `pulse`、`loop`、`spin` 或 Core Animation。请为关闭动效时的静态画面设置合理的初始属性。
- 尽量用 `stage.texture(in:)` 限定纹理范围。公共绘制代码按区域分配 3 倍采样的位图。未能使用 Metal 时，菜单预览也会使用兼容绘图。
- [Rain](../themes/Rain/Rain.swift) 展示了如何同步落点和水纹，[Butterfly](../themes/Butterfly/Butterfly.swift) 展示了带转轴的分层运动。

### Windows 兼容绘图

创建 `themes/Firefly/Firefly.cs`。

```csharp
using System;

namespace CodexWeekly
{
    internal sealed class FireflyFace : SceneFace
    {
        internal static OrbTheme Define(string id, string title)
        {
            return new OrbTheme(id, title, 0xeaffb3, 0x87e782, 0x27a989, side => new FireflyFace(side));
        }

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

保持 C# 5 和 .NET Framework 4.8 兼容。

- `SceneFace` 以球心为原点，Y 轴向下，单位为 DIP。构造时缓存底图，每帧渲染前会将底图复制到已有缓冲区。
- `motion.Phase` 是动画时间，单位为秒。`amount` 是剩余额度的比例。帧循环中复用像素缓冲区，避免分配对象。可参考 [Sonar](../themes/Sonar/Sonar.cs) 的局部扫描。
- 主题代码只负责画面。沿用公共的进度环、金色刻度、读数和可见性控制，保持中心约 48 × 24 的区域有足够对比度。

## 验证

先运行 `python3 scripts/check.py` 检查主题 ID 和目录是否匹配。然后在仓库根目录运行 `sh start.command --test`，Windows PowerShell 使用 `./build.ps1 -Test -Package`。在支持 Metal 的 Mac 上用模拟数据生成预览图与 112 × 112 像素的菜单缩略图。macOS 构建会生成自己的缩略图，Windows 构建嵌入下列命令导出的 PNG。请随材质一起提交对应图片。

```sh
bin/CodexWeekly.app/Contents/MacOS/CodexWeekly --preview-themes assets/previews/themes.png
bin/CodexWeekly.app/Contents/MacOS/CodexWeekly --build-theme-icons assets/previews/ThemeIcons
```

检查两端的 ID、名称和分组顺序，查看 0%、低额度、小数、100% 和无数据状态。手动切换主题后再测试重启恢复、金点提示、关闭动效、贴边收起与展开。示例仅用于接入演练，不在默认主题列表中。
