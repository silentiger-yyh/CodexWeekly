using System;

namespace CodexWeekly
{
    internal sealed class SaturnFace : SceneFace
    {
        internal static OrbTheme Define(string id, string title)
        {
            return new OrbTheme(id, title, 0xdfc8ff, 0xa98aff, 0x89ceff, side => new SaturnFace(side));
        }

        const double Inclination = .46, Planet = 37.5;
        static readonly double Cos = Math.Cos(-.4), Sin = Math.Sin(-.4);
        static readonly int[] Belt = { 0x9b70ff, 0xf1ebff, 0xcda2ff, 0x7656ca, 0xffc4fe, 0xba9aff, 0xe8f4ff };

        SaturnFace(int side) : base(side)
        {
            BuildDisc(Planet, 0xe5ccff, 0x8252f4, ShadePlanet);
            for (int y = 0; y < Side; y++)
            for (int x = 0; x < Side; x++)
            {
                double u = Cos * axis[x] + Sin * axis[y];
                double v = (Cos * axis[y] - Sin * axis[x]) / Inclination;
                double distance = Math.Sqrt(u * u + v * v);
                if (distance < 38 || distance > 62) continue;
                double r = Math.Sqrt(Sq(axis[x]) + Sq(axis[y]));
                double opacity = v < 0 ? .69 * Coverage(r - Planet) : 1;
                if (opacity == 0) continue;
                // Normalize by the local gradient so the ellipses have a
                // consistent optical line weight around the two narrow ends.
                double unitWidth = distance / Math.Sqrt(Sq(u) + Sq(v / Inclination));
                double t = Sat((u + 51) / 102) * (Belt.Length - 1);
                int j = Math.Min((int)t, Belt.Length - 2);
                int ink = Blend(Belt[j], Belt[j + 1], t - j);
                int i = y * Side + x, p = dial[i];
                if (v > 0 && r < Planet)
                    p = Paint(p, 0x060123, (int)(102 * Coverage(2 - Math.Abs(distance - 56) * unitWidth)));
                double stroke = .13 * Coverage(4.5 - Math.Abs(distance - 46) * unitWidth)
                    + .5 * Coverage(1.75 - Math.Abs(distance - 46) * unitWidth)
                    + .55 * Coverage(.25 - Math.Abs(distance - 42) * unitWidth)
                    + .95 * Coverage(.325 - Math.Abs(distance - 44) * unitWidth)
                    + .87 * Coverage(.55 - Math.Abs(distance - 46) * unitWidth)
                    + Coverage(.325 - Math.Abs(distance - 48) * unitWidth)
                    + .94 * Coverage(.45 - Math.Abs(distance - 50.5) * unitWidth)
                    + .74 * Coverage(.2 - Math.Abs(distance - 54) * unitWidth);
                dial[i] = Paint(p, ink, (int)(256 * opacity * Sat(stroke)));
            }
        }

        int ShadePlanet(double x, double y, double r)
        {
            double h = Math.Sqrt(Sq(x + 17) + Sq(y + 26)) / 51;
            int color = h < .5 ? Grad(0xb58cf4, 0x60449e, 0x291c57, h * 2)
                               : Grad(0x291c57, 0x100e30, 0x090921, h * 2 - 1);
            double t = (Cos * x + Sin * y + 38) / 76;
            double v = Cos * y - Sin * x;
            for (int j = 0; j < 16; j++)
            {
                double row = -34 + 2.5 * j;
                double d = row + 2 * t * (1 - t) * (12 + 1.3 * Math.Sin(row)) - t * t - v;
                double strength = Coverage(.5 + .325 * Math.Cos(row) - Math.Abs(d));
                color = Blend(color, j % 3 == 0 ? 0x19103f : 0xffd7ff, strength * (j < 9 ? .14 : .035));
            }
            return Blend(color, r > 34 ? 0xc6a8ff : 0x6738e3, .61 * Sat((r - 28) / 9.5));
        }

        protected override void Animate(OrbMotion motion, double amount)
        {
            double shimmer = .4 * Math.Cos(motion.Phase * Tau / 4.8);
            Spark(44 * Math.Cos(-2.28), 44 * Math.Sin(-2.28), .7, 0x9261ff, .6 - shimmer, 5, 3.6);
            Spark(44 * Math.Cos(1.04), 44 * Math.Sin(1.04), .7, 0x9261ff, .6 + shimmer, 5, 3.6);
            double a = .2 + motion.Phase * Tau / 12;
            double u = 54 * Math.Cos(a), v = 54 * Inclination * Math.Sin(a);
            double x = Cos * u - Sin * v, y = Sin * u + Cos * v;
            double visibility = v > 0 ? 1 : Sat((Math.Sqrt(x * x + y * y) - Planet + 2) / 4);
            if (visibility <= 0) return;
            Spark(x, y, 0, 0xbdcbff, visibility, 6);
            for (int row = First(y - 3.5), end = Last(y + 3.5); row <= end; row++)
            for (int col = First(x - 3.5), last = Last(x + 3.5); col <= last; col++)
            {
                double dx = axis[col] - x, dy = axis[row] - y;
                double light = Math.Sqrt(Sq(dx + 1) + Sq(dy + 1.2)) / 4;
                int ink = Grad(0xffffff, 0xcac1ff, 0x453380, light);
                Tint(row * Side + col, ink, (int)(256 * visibility * Coverage(2.6 - Math.Sqrt(dx * dx + dy * dy))));
            }
        }
    }
}
