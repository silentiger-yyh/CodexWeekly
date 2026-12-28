using System;

namespace CodexWeekly
{
    internal sealed class EmberFace : SceneFace
    {
        internal static OrbTheme Define(string id, string title)
        {
            return new OrbTheme(id, title, 0xffdf75, 0xff692d, 0xfc3220, side => new EmberFace(side));
        }

        EmberFace(int side) : base(side)
        {
            BuildDisc(39.5, 0xff8b59, 0xdd4816, Charcoal);
        }

        static int Charcoal(double x, double y, double r)
        {
            double grain = Math.Cos(x * 2.75 - y) + Math.Sin(x - 4 * y);
            int baseColor = Grad(0x130a0c, 0x2d0d12, 0x651b0c, (r - 12) / 29);
            return Blend(baseColor, 0xd34413, Sat((y + 9) / 34) * (.19 + .05 * grain));
        }

        void Fire(double t)
        {
            // The three flame contours share a low-frequency wind component.
            // Only the active strip is shaded. There is no per-pixel trig.
            double sway = 2 * Math.Cos(t * 1.7) + .85 * Math.Sin(t * 3.1);
            for (int col = First(-29), end = Last(29); col <= end; col++)
            {
                double x = axis[col], u = x + sway;
                double fuel = Sat(1 - Sq(x / 34));
                double red = 19 - fuel * (5 + 4 * Math.Sin(u * .41 - t * 3.1) + 3 * Math.Sin(u * .85 + t * 1.7));
                double orange = red + 3 + 2.1 * Math.Sin(x * .56 - t * 2.9);
                double yellow = orange + 4.2 + 2 * Math.Cos(u * .64 + t * 3.7);
                int bottom = Last(Math.Sqrt(31 * 31 - x * x));
                for (int row = First(Math.Max(7, red - 4)); row <= bottom; row++)
                {
                    double y = axis[row];
                    double d = Math.Sqrt(x * x + y * y);
                    double fade = Sat((31 - d) / 3) * Sat((y - 8) / 4);
                    int ink = Blend(0xf3290c, 0xff8113, Sat(.5 + .22 * (y - orange)));
                    ink = Blend(ink, 0xffdb5b, Sat(.5 + .2 * (y - yellow)));
                    ink = Blend(ink, 0xfffee5, Sat((y - yellow - 1.5) / 6));
                    int index = row * Side + col;
                    Pixels[index] = Blend(dial[index], ink, fade * Sat(.53 + .14 * (y - red)));
                }
            }
        }

        protected override void Animate(OrbMotion motion, double amount)
        {
            double t = motion.Phase;
            Fire(t);
            for (int i = 0; i < 34; i++)
            {
                double age = (t / (2.6 + .45 * (i % 7)) + .419 * i) % 1;
                double x = 24 * Math.Sin(i * 3.8) + 3 * Math.Sin(7 * age + i);
                double y = 23 - 55 * age;
                double intensity = Sat(1 - (x * x + y * y) / (39 * 39)) * Sat((1 - age) * 6);
                intensity *= 1 - .86 * Sat((12 - Math.Abs(y)) / 4) * Sat((23 - Math.Abs(x)) / 4);
                Spark(x, y, .39 + .21 * (i % 4), i % 2 == 0 ? 0xff7124 : 0xffba54, intensity, i % 3 == 0 ? 3 : 0);
            }
        }
    }
}
