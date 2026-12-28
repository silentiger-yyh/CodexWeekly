using System;

namespace CodexWeekly
{
    internal sealed class RainFace : SceneFace
    {
        internal static OrbTheme Define(string id, string title)
        {
            return new OrbTheme(id, title, 0xe9ffb2, 0x91f5b4, 0x1ac5af, side => new RainFace(side));
        }

        RainFace(int side) : base(side)
        {
            BuildDisc(39.5, 0x76d8aa, 0x168577, Pond);
            Pad(9, -24, 7, .9);
            Pad(-21, -13, 6, 2.6);
            Pad(-10, -18, 11, .36);
            Pad(18, -14, 6, -.75);
            // The pink water lily has two rows of tapering petals.
            for (int row = 0; row < 2; row++)
            for (int i = -2; i <= 2; i++)
            {
                double x = -9 + i * (row == 0 ? 3.45 : 2.65);
                double y = -28 + Math.Abs(i) * 2.7 + 3.1 * row;
                Petal(-9, -17, x, y, row == 0 ? 0xf7809e : 0xffb4be);
            }
            Dot(-9, -18.2, 1.4, 0xffec90);
        }

        static int Pond(double x, double y, double r)
        {
            int ink = Grad(0x03151b, 0x0d4742, 0x032023, (r - 9) / 30);
            double water = .5 + .5 * Math.Sin(y * 2.4 + .9 * Math.Sin(x * .45) + Math.Cos(x * .18));
            return Blend(ink, 0x75fbbb, .11 * water * Sat((Math.Abs(y) - 10) / 8));
        }

        void Pad(double x, double y, double radius, double angle)
        {
            for (int row = First(y - radius), last = Last(y + radius); row <= last; row++)
            for (int col = First(x - radius - 1), end = Last(x + radius + 1); col <= end; col++)
            {
                double dx = axis[col] - x, dy = (axis[row] - y) * 1.93;
                double r = Math.Sqrt(dx * dx + dy * dy);
                double a = Math.Atan2(dy, dx) - angle;
                if (r > radius + 1 || Math.Cos(a) > .963) continue;
                int green = Blend(0x16705e, 0x94cd55, Sat((1 - dy / radius) * .48));
                double vein = Coverage(.22 - Math.Abs(Math.Sin(a * 5)) * r / 5);
                green = Blend(green, 0xdcfd83, .65 * Math.Max(vein, Coverage(r - radius + .65)));
                int i = row * Side + col;
                dial[i] = Paint(dial[i], green, (int)(256 * Coverage(radius - r)));
            }
        }

        void Petal(double startX, double startY, double tipX, double tipY, int color)
        {
            for (int i = 0; i < 12; i++)
            {
                double t = (i + .5) / 12;
                double width = 1.74 * Math.Sin(Pi * t);
                Dot(startX + t * (tipX - startX), startY + t * (tipY - startY), width,
                    Blend(color, 0xfff2da, t));
            }
        }

        void Ripple(double x, double y, double t, int color)
        {
            if (t < 0 || t >= 1) return;
            double radius = .7 + 13 * t;
            double opacity = Sat((1 - t) * 1.5);
            double previousX = x + radius, previousY = y;
            for (int j = 1; j <= 28; j++)
            {
                double xx = x + radius * Math.Cos(Tau * j / 28);
                double yy = y + radius * .3 * Math.Sin(Tau * j / 28);
                Stroke(Pixels, previousX, previousY, xx, yy, .75, color, opacity);
                previousX = xx;
                previousY = yy;
            }
        }

        protected override void Animate(OrbMotion motion, double amount)
        {
            for (int i = 0; i < 4; i++)
            {
                double x = i == 0 ? -12 : i == 1 ? 9 : i == 2 ? 4 : -6;
                double y = i == 0 ? 16 : i == 1 ? 21 : i == 2 ? 14 : 24;
                double t = (motion.Phase / (2.2 + .26 * i) + i * .37 + .56) % 1;
                Ripple(x, y, t, 0xa3ffca);
                Ripple(x, y, t - .17, 0x48cdb6);
                Spark(x, y, 1.15, 0xa4ffdf, Sat(1 - t * 5), 3.4);
            }
            for (int i = 0; i < 7; i++)
            {
                double t = (motion.Phase / (1.2 + .16 * i) + i * .37) % 1;
                double x = (i % 2 == 0 ? -1 : 1) * (24 + i % 4) - 3 * t;
                double y = -19 + 36 * t;
                Stroke(Pixels, x, y, x + .4, y - 4.8, .75, 0xb4fdf5, .65 * Math.Sin(Pi * t));
            }
        }
    }
}
