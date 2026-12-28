using System;

namespace CodexWeekly
{
    internal sealed class DunesFace : SceneFace
    {
        internal static OrbTheme Define(string id, string title)
        {
            return new OrbTheme(id, title, 0xffedac, 0xffb044, 0xd66539, side => new DunesFace(side));
        }

        DunesFace(int side) : base(side)
        {
            BuildDisc(39, 0xffba54, 0xed6721, Desert);
            for (int i = 0; i < 19; i++)
            {
                double x = i * 13 % 54 - 27, y = -12 - i * 7 % 22;
                if (x * x + y * y < 30 * 30 && Sq(x - 8) + Sq(y + 21) > 125)
                    Dot(x, y, i % 5 == 0 ? .62 : .32, 0xffefc3, .92);
            }
        }

        int Desert(double x, double y, double r)
        {
            double d = Math.Sqrt(Sq(x - 8) + Sq(y + 21));
            int sky = Grad(0x19122d, 0x802530, 0xf47029, (y + 39) / 50);
            sky = Blend(sky, 0xff972f, Sq(Sat(1 - d / 28)));
            sky = Blend(sky, 0xffcd62, .3 * Coverage(.24 - Math.Abs(d - 9.5)));
            sky = Blend(sky, Blend(0xffffbd, 0xffaf40, (y + 27) / 13), Coverage(6 - d));
            double shade = Sat(1.65 - Sq(x / 27) - Sq((y + .8) / 13));
            sky = Blend(sky, 0x1b0c1f, .87 * shade);
            if (y < 4) return sky;

            // The crests alternate between a warm slip face and a long,
            // cool shadow. Their separated curves keep depth at small sizes.
            double back = 10.8 + 2.1 * Math.Sin(.1 * x + .4) + .06 * x;
            back += 3.8 * Sat(1 - Sq((x + 12) / 18));
            int color = Ridge(sky, y - back, 0xf88d37, 0x9d2930);
            double middle = 16 - 3 * Math.Cos(.12 * x - 2.9) - .07 * x;
            color = Ridge(color, y - middle, 0xffc360, 0xad3321);
            color = Ridge(color, y - Trail(x), 0xffbc51, 0x833026);
            double front = 28 + 3.5 * Math.Sin(.13 * x + 1);
            return Ridge(color, y - front, 0xc75626, 0x321328);
        }

        int Ridge(int sky, double height, int lit, int dark)
        {
            int sand = Grad(0xffdd86, lit, dark, .44 + .08 * height);
            return Blend(sky, sand, Coverage(height));
        }

        static double Trail(double x) { return 22 + 1.6 * Math.Sin(-.085 * x + .2); }

        void Camel(double x, double size, double step, double opacity)
        {
            const int ink = 0x250c1a;
            double y = Trail(x);
            Stroke(Pixels, x - 2.8 * size, y - 3.7 * size, x + 1.9 * size, y - 3.9 * size, 2.45 * size, ink, opacity);
            Stroke(Pixels, x - .5 * size, y - 4.7 * size, x, y - 4.7 * size, 3.2 * size, ink, opacity);
            Stroke(Pixels, x + 2 * size, y - 3.7 * size, x + 4 * size, y - 4 * size, 1.1 * size, ink, opacity);
            Stroke(Pixels, x + 4 * size, y - 4 * size, x + 4.9 * size, y - 7 * size, 1.15 * size, ink, opacity);
            Stroke(Pixels, x + 4.9 * size, y - 7 * size, x + 6.2 * size, y - 6.7 * size, 1.33 * size, ink, opacity);
            Stroke(Pixels, x - 3 * size, y - 4 * size, x - 4.5 * size, y - 2 * size, .58, ink, opacity);
            for (int i = -1; i <= 1; i += 2)
            {
                double hip = x + (2.15 * i - .42) * size;
                Stroke(Pixels, hip, y - 3.6 * size, hip + step * i * size, y, .83, ink, opacity);
                Stroke(Pixels, hip, y - 3.6 * size, hip - step * i * size, y + .3, .69, ink, opacity);
            }
        }

        protected override void Animate(OrbMotion motion, double amount)
        {
            double t = motion.Phase;
            double trek = ((t + 11) / 24) % 1, x0 = (trek - .5) * 20;
            double haze = Sat(8 * trek) * Sat(8 * (1 - trek));
            Camel(x0 - 7, 1, Math.Cos(t * 2.3), haze);
            Camel(x0 + 6, .89, Math.Cos(t * 2.3 + .58), haze);
            Stroke(Pixels, x0 - 1, Trail(x0 - 7) - 6.7, x0 + 4, Trail(x0 + 6) - 4, .46, 0x381323, haze);
            for (int i = 0; i < 2; i++)
            {
                double phase = (t / (5 + i) + i * .56 + .2) % 1;
                double x = -2 - phase * 21, y = -26 + 13 * phase + 3 * i;
                double fade = Sq(Math.Sin(Pi * phase));
                Stroke(Pixels, x + 7, y - 4.3, x, y, .56, 0xffeba4, .54 * fade);
                Spark(x, y, .76, 0xffcd6c, fade, 3, 2.1);
            }
            for (int i = 0; i < 33; i++)
            {
                double f = (t / (2.5 + .3 * (i % 5)) + i * .381) % 1;
                double x = (i % 7 - 3) * 6 + (f - .5) * 14;
                double y = 13 + (i * 7 % 17) - 2.5 * Math.Sin(f * Pi);
                double fade = Sq(Math.Sin(f * Pi)) * Sat((32 - Math.Sqrt(x * x + y * y)) / 4);
                Spark(x, y, i % 3 == 0 ? .51 : .34, 0xffe394, fade);
            }
        }
    }
}
