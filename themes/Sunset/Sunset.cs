using System;
using System.Collections.Generic;

namespace CodexWeekly
{
    internal sealed class SunsetFace : SceneFace
    {
        internal static OrbTheme Define(string id, string title)
        {
            return new OrbTheme(id, title, 0xffe784, 0xff8760, 0xff4596, side => new SunsetFace(side));
        }

        static readonly int[] Heights = { 8, 20, 12, 24, 16, 8, 13, 9, 6, 11, 7, 10, 14, 22, 10, 18, 26, 11, 9 };
        static readonly int[] Highlights = { 0xff8cdb, 0x84eaff, 0xffb556 };
        readonly int[][] windows = new int[3][];

        SunsetFace(int side) : base(side)
        {
            BuildDisc(40, 0xe174ff, 0xe933c2, Skyline);
            for (int group = 0; group < windows.Length; group++)
            {
                var lit = new List<int>();
                for (int y = 0; y < Side; y++)
                for (int x = 0; x < Side; x++)
                {
                    if (Sq(axis[x]) + Sq(axis[y]) > 39 * 39) continue;
                    int u = (int)Math.Floor(axis[x] + 38), v = (int)Math.Floor(axis[y]);
                    if (u < 0 || u >= 76 || u % 4 == 0 || u % 4 == 3) continue;
                    int tower = u / 4;
                    if (tower >= 5 && tower <= 13) continue;
                    int row = v - 8 + Heights[tower];
                    if (row >= 0 && row % 3 == 0 && row / 3 < Heights[tower] / 3 &&
                        (row / 3 + tower) % 3 == group)
                        lit.Add(y * Side + x);
                }
                windows[group] = lit.ToArray();
            }
        }

        int Skyline(double x, double y, double r)
        {
            if (y >= 13) return Grid(x, y);
            // Quantize the sky and skyline, but retain the smooth circular edge.
            int u = (int)Math.Floor(x), v = (int)Math.Floor(y);
            int sky = v < -12 ? Grad(0x190f42, 0x562785, 0xdf397d, (v + 38) / 26.0)
                              : Blend(0xdf397d, 0xff852a, (v + 12) / 14.0);
            if ((u * 7 + v * 13 + 567) % 83 == 0 && v < -16) sky = 0xe6deff;
            double d = Math.Sqrt(Sq(u + .5) + Sq(v + 16));
            sky = Blend(sky, 0xff8a2f, Sq(Sat(1 - d / 24)));
            if (d <= 13 && (v < -23 || (v >= -22 && v < -19) || v == -18 || v == -17 ||
                            v == -14 || v == -13 || v == -10))
                sky = Blend(0xfff8a0, 0xff7352, (v + 29) / 20.0);
            if (v >= -5) sky = 0x110c32;
            if (u >= -38 && u < 38 && v < 6)
            {
                int h = Heights[(u + 38) / 4];
                if (v >= 6 - h) sky = 0x1c1043;
                else if (h >= 18 && (u + 38) % 4 == 1 && v >= 3 - h) sky = 0x241657;
            }
            return Blend(sky, 0x08041d, Sat((13 - Math.Abs(y)) / 5) * Sat((27 - Math.Abs(x)) / 8));
        }

        int Grid(double x, double y)
        {
            int ink = Grad(0xff559e, 0x9c40f2, 0x534cff, (y - 13) / 27);
            double spacing = 3 + 14 * (y - 13) / 27;
            double line = Math.Round(x / spacing), dx = Math.Abs(x - line * spacing);
            double cut = Math.Abs(line) > 7 ? 0 : Coverage(.275 - dx / Math.Sqrt(1 + Sq(line * 14 / 27)));
            cut = Math.Max(cut, Coverage(.6 - Math.Abs(y - 13)));
            return Blend(0x110c32, ink, cut);
        }

        protected override void Animate(OrbMotion motion, double amount)
        {
            // A whole cycle maps each crossbar onto the next one. The
            // intervals expand geometrically towards the front of the scene.
            double start = 4 * Math.Pow(1.5, (motion.Phase / 1.35) % 1);
            for (double offset = start; offset < 31; offset *= 1.5)
            {
                double y = 9 + offset;
                double half = Math.Sqrt(40 * 40 - y * y);
                int ink = Grad(0xff559e, 0x9c40f2, 0x534cff, (y - 13) / 27);
                Stroke(Pixels, -half, y, half, y, .6, ink, Sat(y - 13) * Sat(40 - y));
            }
            for (int i = 0; i < windows.Length; i++)
            {
                double t = (motion.Phase + i) / (1.5 + .5 * i);
                double strength = .565 - .435 * Math.Cos(Pi * t);
                foreach (int index in windows[i])
                    Pixels[index] = Blend(dial[index], Highlights[i], strength);
            }
        }
    }
}
