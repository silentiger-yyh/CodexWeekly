using System;
using System.Diagnostics;
using CodexWeekly;

internal static partial class Tests
{
    static void CheckFrameReuse()
    {
        const int frames = 60;
        foreach (var theme in OrbThemes.All)
        {
            var art = new OrbArt(224, theme);
            var motion = new OrbMotion();
            art.SetDial(41, 50);
            art.Render(motion);
            int[] pixels = art.Pixels;
            var clock = Stopwatch.StartNew();
            long start = GC.GetAllocatedBytesForCurrentThread();
            for (int i = 0; i < frames; i++)
            {
                motion.Step(1.0 / 60);
                art.Render(motion);
                if (!Object.ReferenceEquals(pixels, art.Pixels))
                    throw new Exception("Replaced the frame buffer for " + theme.Id);
            }
            long allocated = GC.GetAllocatedBytesForCurrentThread() - start;
            clock.Stop();
            Console.WriteLine("{0} at 2x, {1:F3} ms/frame, {2} bytes over {3} frames", theme.Id,
                              clock.Elapsed.TotalMilliseconds / frames, allocated, frames);
            Check(allocated < 64 * 1024, theme.Id + " no large per-frame allocations");
            Check(pixels.Length == 224 * 224, theme.Id + " reuses the display surface");
        }
    }
}
