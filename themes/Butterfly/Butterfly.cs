using System;

namespace CodexWeekly
{
    internal sealed class ButterflyFace : SceneFace
    {
        internal static OrbTheme Define(string id, string title)
        {
            return new OrbTheme(id, title, 0x9dfcff, 0x399cff, 0xac82ff, side => new ButterflyFace(side));
        }

        ButterflyFace(int side) : base(side)
        {
            BuildDisc(39, 0x929eff, 0x4e4ce3, Sky);
            for (int i = 0; i < 47; i++)
            {
                double a = i * 2.4, r = 22 + i * 11 % 16;
                Dot(r * Math.Cos(a), r * Math.Sin(a), i % 6 == 0 ? .62 : .31, 0xd8ebff, .68);
            }
        }

        int Sky(double x, double y, double r)
        {
            int color = Grad(0x080b29, 0x12174b, 0x31226f, (r - 12) / 27);
            double glow = Sq(Sat(1 - (x * x + Sq(y + 22)) / 400));
            color = Blend(color, 0x005dd1, .71 * glow);
            return Blend(color, 0xd024ba, .64 * Sq(Sat(1 - (x * x + Sq(y - 30)) / 836)));
        }

        // Draw both wings in hinge space. Flapping changes their projected
        // span, with the tips sweeping upward as the wings come together.
        void Wings(double x, double y, double size, double beat, double bank, int edge)
        {
            double span = .78 + .22 * Math.Cos(beat);
            double cos = Math.Cos(bank), sin = Math.Sin(bank);
            double reach = 18 * size + 1;
            int left = First(x - reach), right = Last(x + reach);
            int top = First(y - reach), bottom = Last(y + reach);
            for (int row = top; row <= bottom; row++)
            for (int col = left; col <= right; col++)
            {
                double dx = (axis[col] - x) / size, dy = (axis[row] - y) / size;
                double u = Math.Abs(dx * cos + dy * sin) / span;
                if (u > 15.5) continue;
                double v = dy * cos - dx * sin + .33 * (1 - span) * u;
                double upper = 1 - Sq((u - 7.3) / 7.2) - Sq((v + .57 * u - .5) / 4.3);
                double lower = 1 - Sq((u - 5.7) / 5.85) - Sq((v - .35 * u - 1.25) / 4.1);
                double s = 1.8 * Math.Max(upper, lower);
                if (s * size < -1) continue;
                int tint = Grad(0x6443fb, 0x117bff, edge, (u - .5) / 11);
                if (lower > upper) tint = Blend(tint, 0x933aff, .38);
                if (size > .6)
                {
                    double near = Math.Abs(v + .21 * u), far = Math.Abs(v + .74 * u);
                    double vein = Math.Min(Math.Min(near, far), Math.Abs(v - .52 * u));
                    tint = Blend(tint, 0x071346, .84 * Coverage(.31 - vein));
                    tint = Blend(0x06143f, tint, Coverage(s - .63));
                    double spot = Math.Min(Sq(u - 11.35) + Sq(v + 6.4), Sq(u - 7.3) + Sq(v - 5.2));
                    tint = Blend(tint, 0xf0ffff, Coverage(.73 - Math.Sqrt(spot)));
                }
                Tint(row * Side + col, tint, (int)(256 * Coverage(size * s)));
            }
            if (size > .6)
            {
                for (int k = -1; k <= 1; k += 2)
                    Stroke(Pixels, x + 2 * sin, y - 2 * cos, x + 2.6 * k + 5 * sin, y - 5, .46, 0xc0efff);
                Stroke(Pixels, x + 2 * sin, y - 2 * cos, x - 4 * sin, y + 4 * cos, 1.42, 0x10193b);
                Stroke(Pixels, x + 2 * sin, y - 2 * cos, x - 3 * sin, y + 3 * cos, .54, 0x77eeff);
            }
        }

        protected override void Animate(OrbMotion motion, double amount)
        {
            double t = motion.Phase;
            Wings(2.8 * Math.Sin(t * .87), -20 + 1.5 * Math.Sin(t * 1.62), .95,
                  t * Tau / 1.7, .12 * Math.Sin(t * 1.38), 0x85ffff);
            for (int k = -1; k <= 1; k += 2)
            {
                double a = t * (1.2 + .2 * k) + k;
                double x = 12 * k + 4 * Math.Cos(a), y = 20 + 3 * Math.Sin(a);
                int color = k < 0 ? 0xb5fbff : 0xffbefe;
                Spark(x, y, 0, color, .54, 7);
                Wings(x, y, .37, 6 * t + k, .34 * k, color);
            }
            for (int i = 0; i < 15; i++)
            {
                double a = i * 2.4 + .13 * Math.Sin(t + i), r = 24 + 5 * Math.Sin(i + .8 * t);
                double flicker = .58 + .42 * Math.Sin(i + 2.4 * t);
                Spark(r * Math.Cos(a), r * Math.Sin(a), .52, 0x62caff, flicker, 2.6, 1.8);
            }
        }
    }
}
