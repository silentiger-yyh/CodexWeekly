using System;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using CodexWeekly;
using Map = System.Collections.Generic.Dictionary<string, object>;

internal static partial class Tests
{
    static void CheckQuotaFixtures()
    {
        string path = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "..", "tests", "Fixtures", "quota.json");
        var fixture = Json.Parse(File.ReadAllText(path));
        var now = DateTimeOffset.FromUnixTimeSeconds(Convert.ToInt64(Json.Get(fixture, "now")));
        var cases = (System.Collections.IList)Json.Get(fixture, "cases");
        Check(cases.Count > 0, "shared quota cases");
        foreach (Map item in cases)
        {
            var result = Json.FromApi(Json.Child(item, "result"), now);
            bool matches = result == null ? !item.ContainsKey("remaining")
                                          : item.ContainsKey("remaining") && item.ContainsKey("pace") &&
                                                Near(result.Remaining, Convert.ToDouble(item["remaining"])) &&
                                                Near(result.TargetAt(now), Convert.ToDouble(item["pace"]));
            Check(matches, (string)item["name"]);
        }
    }

    static void CheckSettings()
    {
        string path = Path.GetTempFileName();
        try
        {
            File.WriteAllLines(path, new[] { "-960", "240", "0", "1" });
            var settings = new WidgetSettings(path);
            settings.Load();
            Check(settings.Mode == WidgetMode.Card && !settings.Pinned && settings.AutoHide && settings.BallMotion &&
                      settings.Theme == OrbThemes.Default && settings.Left == -960 && settings.Top == 240,
                  "restore legacy four-line settings");

            File.WriteAllLines(path, new[] { "-960", "240", "1", "2", "1", "Right", "0", "pulse" });
            settings.Load();
            Check(settings.Mode == WidgetMode.Ball && settings.Pinned && settings.AutoHide &&
                      settings.Dock == DockSide.Right && !settings.BallMotion && settings.Theme.Id == "Pulse",
                  "restore full settings and case-insensitive theme");
            Check(settings.OrbSizePercent == 100, "legacy size defaults to the original artwork");
            settings.OrbSizePercent = 147;
            settings.Save(new Rectangle(-1800, 360, 168, 168), 1.5);
            Check(String.Join("|", File.ReadAllLines(path)) == "-1200|240|1|2|1|Right|0|Pulse|147",
                  "preserve window.txt field order and logical position at 150% DPI");
            var restored = new WidgetSettings(path);
            restored.Load();
            Check(restored.OrbSizePercent == 147, "restore orb size");
            File.WriteAllLines(path, new[] { "0", "0", "1", "2", "1", "Left", "1", "Pulse", "201" });
            restored.Load();
            Check(restored.OrbSizePercent == 200, "clamp oversized orb preferences");
        }
        finally
        {
            File.Delete(path);
        }
    }

    static void CheckOrbSizing()
    {
        var area = new Rectangle(-1920, -1080, 1920, 1080);
        var start = new Rectangle(-960, -540, 112, 112);
        Check(OrbSize.Pixels(-10, 1) == 56 && OrbSize.Pixels(500, 2) == 448, "clamp logical size before DPI");
        foreach (int percent in new[] { 50, 147, 200 })
        {
            int side = OrbSize.Pixels(percent, 1.5);
            var size = new Size(side, side);
            var free = OrbSize.AroundCenter(start, size, area, DockSide.None);
            Check(Math.Abs(free.Left + free.Right - start.Left - start.Right) <= 1 &&
                      Math.Abs(free.Top + free.Bottom - start.Top - start.Bottom) <= 1,
                  "resize around center");
            Check(OrbSize.AroundCenter(start, size, area, DockSide.Left).Left == area.Left &&
                      OrbSize.AroundCenter(start, size, area, DockSide.Right).Right == area.Right &&
                      OrbSize.AroundCenter(start, size, area, DockSide.Top).Top == area.Top &&
                      OrbSize.AroundCenter(start, size, area, DockSide.Bottom).Bottom == area.Bottom,
                  "keep dock on original screen");
        }
        foreach (var theme in OrbThemes.All)
            foreach (int side in new[] { 56, 165, 448 })
            {
                var art = new OrbArt(side, theme);
                art.SetDial(41, 50);
                art.Render(new OrbMotion());
                Check(art.Pixels.Length == side * side && art.Pixels[0] == 0 &&
                          (uint)art.Pixels[(side / 2) * side + side / 2] >> 24 > 200,
                      theme.Id + " scaled layout");
            }
    }

    static void CheckSlides()
    {
        const int size = 112;
        const long start = 1000;
        long mid = start + (long)(Stopwatch.Frequency * .0725);
        var pixels = new int[size * size];
        for (int i = 0; i < pixels.Length; i++)
            pixels[i] = -1;
        foreach (var edge in new[] { DockSide.Left, DockSide.Right, DockSide.Top, DockSide.Bottom })
        {
            var slide = new EdgeSlide();
            slide.Begin(edge, true, start);
            slide.Step(mid, true);
            var surface = slide.Compose(pixels, size, 1, true);
            Check(slide.Running && Array.FindAll(surface, p => p != 0).Length == size * 84,
                  edge + " halfway through slide occupies three quarters of the surface");
            var before = (int[])surface.Clone();
            slide.Begin(DockSide.None, true, mid);
            slide.Step(mid, false);
            var reversed = slide.Compose(pixels, size, 1, false);
            bool same = Object.ReferenceEquals(surface, reversed);
            for (int i = 0; i < before.Length; i++)
                if ((before[i] == 0) != (reversed[i] == 0))
                    same = false;
            Check(same, edge + " reversing keeps the position and reuses the same buffer");
            slide.Step(mid + Stopwatch.Frequency, false);
            Check(!slide.Running && Object.ReferenceEquals(pixels, slide.Compose(pixels, size, 1, false)),
                  edge + " reveal restores the original frame");
            slide.Begin(edge, false, start);
            var hidden = slide.Compose(pixels, size, 1, true);
            bool matches = Array.Exists(hidden, p => p != 0) && hidden[0] == 0;
            for (int i = 0; i < hidden.Length; i++)
                if ((hidden[i] != 0) != slide.HitHandle(i % size, i / size, size, 1))
                    matches = false;
            Check(matches, edge + " only the painted strip accepts input");
        }
    }
}
