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
            settings.Save(new Rectangle(-1800, 360, 168, 168), 1.5);
            Check(String.Join("|", File.ReadAllLines(path)) == "-1200|240|1|2|1|Right|0|Pulse",
                  "preserve window.txt field order and logical position at 150% DPI");
        }
        finally
        {
            File.Delete(path);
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
