using System;

namespace CodexWeekly
{
    internal sealed class WarpFace : SceneFace
    {
        internal static OrbTheme Define(string id, string title)
        {
            return new OrbTheme(id, title, 0xf1fbff, 0x48c5ff, 0x4464ff, side => new WarpFace(side));
        }

        struct Star
        {
            internal double X, Y, Phase, Speed;
        }
        readonly Star[] stars = new Star[64];

        WarpFace(int side) : base(side)
        {
            BuildDisc(38, 0x66cdff, 0x2763f5, Space);
            for (int i = 0; i < stars.Length; i++)
            {
                double a = i * 2.39996 + .15 * Math.Cos(i * 3.7);
                stars[i] = new Star { X = Math.Cos(a), Y = Math.Sin(a), Phase = i * .137, Speed = .39 + .08 * (i % 7) };
                double r = 21 + 7 * Math.Sin(i * 1.71);
                Dot(r * Math.Cos(a), r * Math.Sin(a), .44, 0xb0eeff, .57);
            }
        }

        static int Space(double x, double y, double r)
        {
            double ray = Math.Cos(9 * Math.Atan2(y, x) + .015 * r);
            int face = Grad(0x02041a, 0x0a1542, 0x102b77, (r - 8) / 30);
            return Blend(face, 0x36adff, .16 * Sat((r - 16) / 20) * (.5 + .5 * ray));
        }

        // Project each small sample into the shuttle's local space. The hull,
        // swept wings and window remain rigid as the exhaust flutters.
        void Shuttle(double t)
        {
            const double cos = .75471, sin = .65606;
            const double x = 27;
            double y = -31 + 2 * Math.Sin(t * Tau / 3.2);
            double flame = 19 + 1.45 * Math.Sin(t * 7) + .6 * Math.Sin(t * 15);
            Spark(x - 12 * sin, y + 12 * cos, 0, 0xff7827, .85, 8);
            for (int row = First(y - 12), end = Last(y + 18); row <= end; row++)
            for (int col = First(x - 16), right = Last(x + 11); col <= right; col++)
            {
                double u = cos * (axis[col] - x) + sin * (axis[row] - y);
                double v = cos * (axis[row] - y) - sin * (axis[col] - x);
                double w = Math.Abs(u);
                int index = row * Side + col;
                if (v > 6)
                {
                    double width = (flame - v) * .19;
                    Tint(index, 0xff7127, (int)(256 * Coverage(width - w)));
                    Tint(index, 0xffef9b, (int)(256 * Coverage((width - .7) * .68 - w)));
                }
                double wing = Math.Min(7 - w, Math.Min(v + 3 - w, 6 + w * .57 - v));
                Tint(index, 0xf45a25, (int)(256 * Coverage(wing)));
                double body = Math.Min(7 - v, Math.Min((v + 12) * .65, 4 - Sq(v + 1) * .023) - w);
                int coat = Blend(0xffffff, 0x9ec3f5, (u + 3) / 7);
                Tint(index, coat, (int)(256 * Coverage(body)));
                double window = Math.Sqrt(u * u + Sq(v + 3));
                Tint(index, 0x153b87, (int)(256 * Coverage(2.45 - window)));
                double glass = Math.Sqrt(Sq(u + .5) + Sq(v + 3.5));
                Tint(index, 0x38c7ff, (int)(256 * Coverage(1.43 - glass)));
            }
        }

        protected override void Animate(OrbMotion motion, double amount)
        {
            int i = 0;
            foreach (var star in stars)
            {
                double age = (motion.Phase * star.Speed + star.Phase) % 1;
                double r = 13 + 37 * age * age;
                double length = (.16 + age * age) * (5 + i % 9);
                double opacity = Sat(age * 3) * Sat((1 - age) * 4);
                double tail = r - length;
                double readout = 1 - .91 * Sat((14 - Math.Abs(tail * star.Y)) / 5) * Sat((26 - Math.Abs(tail * star.X)) / 6);
                int color = i % 3 == 0 ? 0x7bf3ff : i % 3 == 1 ? 0x4688ff : 0xffffff;
                Stroke(Pixels, star.X * tail, star.Y * tail, star.X * r, star.Y * r,
                       .39 + age * .68, color, readout * opacity);
                i++;
            }
            Shuttle(motion.Phase);
        }
    }
}
