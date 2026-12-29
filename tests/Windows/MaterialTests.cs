using System;
using System.Linq;
using CodexWeekly;

internal static partial class Tests
{
    // A GPU is not guaranteed on a Windows build runner. Run the same compiled
    // compute programs through D3D11 WARP with mock values.
    static void CheckMaterials()
    {
        const int side = 72;
        int[] pixels = new int[side * side];
        int middle = side * (side / 2) + side / 2;
        foreach (OrbTheme theme in OrbThemes.All)
        {
            using (var renderer = new MaterialRenderer(side, theme, true))
            {
                var motion = new OrbMotion();
                Check(renderer.Render(pixels, motion, 41, 68), theme.Id + " material dispatch");
                Check(pixels[0] == 0 && (uint)pixels[middle] >> 24 == 255, theme.Id + " alpha mask");
                Check(pixels.All(pixel => RimLight(pixel) <= (int)((uint)pixel >> 24)),
                      theme.Id + " premultiplied color");
                var still = (int[])pixels.Clone();
                motion.Phase = 1;
                renderer.Render(pixels, motion, 41, 68);
                Check(!pixels.SequenceEqual(still), theme.Id + " material moves");
                motion.Phase = 12;
                renderer.Render(pixels, motion, 41, 68);
                Check(pixels.SequenceEqual(still), theme.Id + " lap length");
                renderer.Render(pixels, motion, 0, 50);
                var empty = (int[])pixels.Clone();
                renderer.Render(pixels, motion, 100, 50);
                Check(!pixels.SequenceEqual(empty), theme.Id + " live quota");
                renderer.Render(pixels, motion, -1, -1);
                Check(!pixels.SequenceEqual(empty), theme.Id + " unknown quota clears pace");
                const int resized = 99;
                var scaled = new int[resized * resized];
                renderer.Resize(resized);
                Check(renderer.Render(scaled, motion, 41, 68) && scaled[0] == 0 &&
                          (uint)scaled[scaled.Length / 2] >> 24 == 255,
                      theme.Id + " resized material");
                renderer.Resize(side);
                renderer.Render(pixels, motion, 41, 68);
                Check(pixels.SequenceEqual(still), theme.Id + " restores original material after resize");
            }
        }
    }
}
