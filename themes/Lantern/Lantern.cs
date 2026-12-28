using System;

namespace CodexWeekly
{
    internal sealed class LanternFace : SceneFace
    {
        internal static OrbTheme Define(string id, string title)
        {
            return new OrbTheme(id, title, 0xffe1a1, 0xff6044, 0xe83654, side => new LanternFace(side));
        }

        static readonly double[] Columns = { -24, -16, 0, 18, 25, -20 };

        LanternFace(int side) : base(side)
        {
            BuildDisc(39, 0xffb064, 0xc02f28, Night);
            Stroke(17, 9, 17, 13, .82, 0x1a0e21);
            Dot(17, 9, .48, 0xffb66f);
            for (int i = 0; i < 48; i++)
            {
                double r = 17 + i * 7 % 20, a = i * 2.4;
                Dot(r * Math.Cos(a), r * Math.Sin(a), i % 4 == 0 ? .59 : .31, 0xffe0a2, .58);
            }
        }

        int Night(double x, double y, double r)
        {
            int sky = y < 0 ? Grad(0x0b0c30, 0x29122f, 0x6c1a34, (y + 39) / 39)
                            : Grad(0x6c1a34, 0xec5c34, 0xffbb54, y / 23);
            sky = Blend(sky, 0x0c0c26, .9 * Sat((32 - r) / 14));
            sky = Blend(sky, 0xff6c32, .74 * Sat((y - 8) / 11));
            double distant = 20 + 3.3 * Math.Sin(x * .23) + 1.5 * Math.Cos(x * .66);
            sky = Blend(sky, 0x822035, Coverage(y - distant));
            sky = Roof(sky, x + 29, y - 14, 12, 0x49132a);
            sky = Roof(sky, x + 18, y - 13, 8, 0x25102a);
            sky = Roof(sky, x + 18, y - 18, 11, 0x25102a);
            sky = Roof(sky, x + 3, y - 22, 16, 0x190c23);
            sky = Roof(sky, x - 17, y - 10, 7, 0x210d22);
            sky = Roof(sky, x - 17, y - 15, 10, 0x210d22);
            sky = Roof(sky, x - 17, y - 20, 13, 0x210d22);
            return Blend(sky, 0x100a20, Coverage(y - 29 + .011 * x * x));
        }

        // Each roof curls upward at the outer corners, with a band of light
        // shining through the narrow window bays beneath the eaves.
        int Roof(int sky, double x, double y, double span, int ink)
        {
            double u = Math.Abs(x) / span;
            if (u > 1.1 || y < -1) return sky;
            double eave = 4 * (2 * u - u * u) - 2 * Sq(Sq(u));
            double roof = Math.Min(Math.Min(y - eave, 4.4 - y - 1.75 * Sq(Sq(u))), span - Math.Abs(x));
            double wall = Math.Min(span * .52 - Math.Abs(x), y - 3);
            int result = Blend(sky, ink, Coverage(Math.Max(roof, wall)));
            result = Blend(result, 0xffb961, .66 * Coverage(.28 - Math.Abs(y - eave)) * Coverage(span - Math.Abs(x)));
            double pane = Math.Min(.51 - Math.Abs(x - 2 * Math.Round(x / 2)), .86 - Math.Abs(y - 5.2));
            return Blend(result, 0xff9c47, Coverage(pane) * Coverage(wall - .6));
        }

        void Paper(double x, double y, double scale, double tilt, double opacity)
        {
            Spark(x, y + scale, 0, 0xff6522, opacity * .64, 10 * scale);
            double cos = Math.Cos(tilt), sin = Math.Sin(tilt);
            double reach = scale * 7 + 1;
            int left = First(x - reach), right = Last(x + reach);
            for (int row = First(y - reach), end = Last(y + reach); row <= end; row++)
            for (int col = left; col <= right; col++)
            {
                double dx = (axis[col] - x) / scale, dy = (axis[row] - y) / scale;
                double u = Math.Abs(dx * cos + dy * sin), v = dy * cos - dx * sin;
                double width = 3.7 - .045 * Sq(v + 1.8);
                double baseLine = 4.6 - .15 * u;
                double shape = Math.Min(width - u, Math.Min(v + 4.8 - .076 * u * u, baseLine - v));
                int color = Grad(0xdb2041, 0xff4825, 0xffcd49, (v + 4) / 8);
                color = Blend(color, 0xfbe6a8, .3 * Coverage((.3 - Math.Abs(u - 1.4 + .064 * v)) * scale));
                color = Blend(color, 0xfffdd0, Sat(1 - (Sq(u) + Sq(v - 3.65)) / 7));
                color = Blend(color, 0xa42115, .8 * Coverage((.42 - Math.Abs(v - 4.2)) * scale));
                Tint(row * Side + col, color, (int)(256 * opacity * Coverage(shape * scale)));
            }
        }

        protected override void Animate(OrbMotion motion, double amount)
        {
            double t = motion.Phase;
            for (int i = 0; i < Columns.Length; i++)
            {
                double f = (t / (9 + i % 4) + i * .618 + .53) % 1;
                double phase = Tau * f + i;
                double x = Columns[i] + 2.3 * Math.Sin(phase), y = 14 - 51 * f;
                double opacity = Sat(f * 6) * Sat((34 - Math.Sqrt(x * x + y * y)) / 6);
                opacity *= Sat(Math.Max((Math.Abs(x) - 16) / 8, (-y - 8) / 8));
                if (opacity <= 0) continue;
                Paper(x, y, i % 3 == 0 ? .81 : .58, .21 * Math.Sin(phase * 2), opacity);
            }
            // Offset the nearest pair by half a cycle, leaving a bright
            // lantern above the digits while its partner drifts out of sight.
            for (int i = 0; i < 2; i++)
            {
                double f = (t / 7 + i * .5 + .45) % 1;
                double x = (i == 0 ? -9 : 9) + 1.6 * Math.Sin(f * Tau);
                double y = -12 - f * 16, opacity = Sat(f * 4) * Sat((1 - f) * 4);
                Paper(x, y, 1.06, .19 * Math.Cos(f * Tau), opacity);
            }
            for (int i = 0; i < 17; i++)
            {
                double f = (t / (4 + i % 3) + i * .381) % 1, x = 26 * Math.Sin(i * 3.89 + f * .24);
                double y = 20 - 44 * f;
                double fade = Sq(Math.Sin(Pi * f)) * Sat((Math.Abs(y) + Math.Abs(x) - 18) / 10);
                Spark(x, y, .42, 0xff9934, fade, 1.9);
            }
        }
    }
}
