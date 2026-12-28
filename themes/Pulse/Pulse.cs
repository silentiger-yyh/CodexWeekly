using System;

namespace CodexWeekly
{
    // Silent equalizer. Independent harmonics keep the columns moving without
    // audio input, timers, or a random-number generator in the rendering path.
    internal sealed class PulseFace : SceneFace
    {
        const int Cyan = 0x7cfff9, Blue = 0x6688ff, Pink = 0xfa48dc;

        internal static OrbTheme Define(string id, string title)
        {
            return new OrbTheme(id, title, Cyan, Blue, Pink, side => new PulseFace(side));
        }

        PulseFace(int side) : base(side)
        {
            BuildDisc(39, 0x8279ff, 0x9055ff, Face);
            for (int i = 0; i < 19; i++)
            {
                double a = i * 2.4, r = 25 + 4 * Math.Cos(i * 1.37);
                Dot(r * Math.Cos(a), r * Math.Sin(a), .36 + .19 * (i % 3), 0xcebfff, .58);
            }
            Stroke(-24, 19, 24, 19, .65, 0xe2ccff, .42);
        }

        static int Ink(double x)
        {
            return Grad(0x60fff9, 0x7786ff, 0xff54de, (x + 24) / 48);
        }

        static int Face(double x, double y, double r)
        {
            int body = Grad(0x0b0925, 0x21134c, 0x110e2a, (r - 8) / 30);
            double halo = Sat(1 - Math.Abs(Math.Abs(y) - 19) / 10) * Sat((32 - r) / 6);
            return Blend(body, Ink(x), .29 * halo * halo);
        }

        protected override void Animate(OrbMotion motion, double amount)
        {
            double t = motion.Phase;
            for (int i = -9; i <= 9; i++)
            {
                double x = i * 2.55;
                double level = .5 + .28 * Math.Sin(4.2 * t - i * .85) + .22 * Math.Cos(i * 2.47 + t * (4.9 + .22 * i));
                double height = 1.2 + level * 7.9;
                int color = Ink(x);
                Stroke(Pixels, x, 17.9, x, 18.9 - height, 1.75, color);
                Stroke(Pixels, x, 20.5, x, 19.5 + .91 * height, 1.65, color, .35);
                Spark(x, 18.9 - height, .55, 0xffffff, .74);
            }

            for (int layer = 0; layer < 3; layer++)
            {
                double last = 0;
                int ink = layer == 0 ? Cyan : layer == 1 ? Blue : Pink;
                for (int i = -44; i <= 44; i++)
                {
                    double x = i / 2.0;
                    double a = x * Pi / 16 + layer * .9 + t * Tau / 2.6;
                    double y = -20 + (5 - layer) * Math.Sin(a) * Math.Cos(2 * a);
                    double fade = Sat((22 - Math.Abs(x)) / 7);
                    if (i > -44)
                    {
                        Stroke(Pixels, x - .5, last, x, y, 2.7, ink, .055 * fade);
                        Stroke(Pixels, x - .5, last, x, y, .82, ink, .82 * fade);
                    }
                    last = y;
                }
            }
        }
    }
}
