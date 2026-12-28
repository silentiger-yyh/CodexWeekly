using System;

namespace CodexWeekly
{
    internal sealed class KoiFace : SceneFace
    {
        internal static OrbTheme Define(string id, string title)
        {
            return new OrbTheme(id, title, 0xa9ffea, 0x29cfce, 0x80caff, side => new KoiFace(side));
        }

        KoiFace(int side) : base(side)
        {
            BuildDisc(39, 0xa1fff4, 0x00a994, Pond);
            for (int i = 0; i < 29; i++)
            {
                double a = i * 2.4, r = 20 + i * 7 % 17;
                Dot(r * Math.Cos(a), r * Math.Sin(a), i % 4 == 0 ? .65 : .34, 0xb4ffed, .6);
            }
        }

        int Pond(double x, double y, double r)
        {
            int water = Grad(0x011626, 0x032e44, 0x09626a, (r - 9) / 29);
            double ripple = r + 1.7 * Math.Cos(.21 * x + .07 * y) - 1.1 * Math.Sin(.33 * y);
            double line = Math.Abs(ripple - 4.8 * Math.Round(ripple / 4.8));
            double light = Sq(Math.Sin(.15 * x - .09 * y));
            return Blend(water, 0x66edd3, .28 * light * Coverage(.34 - line) * Sat((r - 12) / 13));
        }

        // View each fish from above. The spine bends toward the tail, so the
        // paired fins, pigment patches and forked caudal fin move together.
        void Fish(double x, double y, double angle, double beat, bool red)
        {
            double cos = Math.Cos(angle), sin = Math.Sin(angle);
            double wag = Math.Sin(beat), curl = Math.Cos(beat);
            int left = First(x - 15), right = Last(x + 15);
            int top = First(y - 10), bottom = Last(y + 10);
            for (int row = top; row <= bottom; row++)
            for (int col = left; col <= right; col++)
            {
                double dx = axis[col] - x, dy = axis[row] - y;
                double u = dx * cos + dy * sin;
                if (u < -14 || u > 10) continue;
                double tail = Sat((3 - u) / 15);
                double v = dy * cos - dx * sin - tail * tail * (3 * wag + 2 * tail * curl);
                double w = Math.Abs(v);
                if (w > 6) continue;
                int i = row * Side + col;
                double fin = 1 - Sq((u + .79 * (w - 4)) / 2.1) - Sq((w - 3.35) / 2.25);
                double fork = 1 - Sq((u + 8 + 1.34 * w) / 2.75) - Sq((w - 1.73) / 2.04);
                double shape = Coverage(Math.Max(fin, fork) * .93);
                int ink = Blend(0xff9b49, 0xffeed2, Sat(w / 4.2));
                Tint(i, ink, (int)(205 * shape));

                double belly = Sat((u + 8.5) / 10);
                double width = .64 + 2.65 * belly;
                double body = 1 - Sq((u - .25) / 8.4) - Sq(v / width);
                if (body < -1) continue;
                double spot = Math.Max(2.42 - Math.Sqrt(Sq(u - 5.4) + Sq(v + .6)),
                    Math.Max(2.1 - Math.Sqrt(Sq(u - 1.2) + Sq(v - 1)),
                             1.8 - Math.Sqrt(Sq(u + 3.15) + Sq(v + .78))));
                double orange = Coverage(spot + .24 * v);
                if (red) orange = 1 - orange;
                int scales = Blend(0xfff6e1, 0xff491c, orange);
                scales = Blend(scales, 0xffbd4e, .38 * Sat((3 - u) / 7));
                scales = Blend(scales, 0xffffff, .34 * Sat(1 - w));
                scales = Blend(scales, 0x240d20, Coverage(.55 - Math.Sqrt(Sq(u - 6.55) + Sq(w - 1.3))));
                Tint(i, scales, (int)(256 * Coverage(body * width * .59)));
            }
        }

        protected override void Animate(OrbMotion motion, double amount)
        {
            double t = motion.Phase;
            for (int i = 0; i < 2; i++)
            {
                double p = t * Tau / (i == 0 ? 7 : 8.5) + i * 1.1;
                double turn = i == 0 ? 1 : -1;
                Fish(turn * (1 + 9 * Math.Sin(p)), -turn * (21 + 2.8 * Math.Cos(p)),
                     i * Pi + .24 * Math.Sin(p + .7), t * Tau / 1.4 + i * Pi, i == 1);
            }
            for (int i = 0; i < 12; i++)
            {
                double k = (t / (5 + i % 4) + i * .37) % 1;
                double x = (i % 2 == 0 ? 1 : -1) * (25 + 3 * Math.Cos(k * Tau + i));
                double y = 22 - k * 44, opacity = Sat(5 * k) * Sat(5 * (1 - k));
                double r = i % 3 == 0 ? 1.85 : .9;
                Spark(x, y, r, 0x80fef2, opacity * .65);
                Spark(x, y, r - .48, 0x053845, opacity);
                Spark(x - r * .46, y - r * .45, .38, 0xffffff, opacity);
            }
        }
    }
}
