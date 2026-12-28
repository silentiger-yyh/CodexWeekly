using System;

namespace CodexWeekly
{
    internal sealed class StormFace : SceneFace
    {
        internal static OrbTheme Define(string id, string title)
        {
            return new OrbTheme(id, title, 0xefeaff, 0xb88bff, 0x823cff, side => new StormFace(side));
        }

        // Forks share endpoints with their parent bolt. The central readout
        // stays quiet while each side brightens on its own smooth envelope.
        static readonly double[][] Bolts = {
            new double[] { -5,-27, -16,-20, -12,-19, -24,-14, -21,-10, -29,-4, -26,-3, -29,7 },
            new double[] { -24,-14, -23,-18, -30,-20 },
            new double[] { -21,-10, -17,-10, -13,-13 },
            new double[] { 11,-26, 21,-19, 19,-18, 29,-10, 25,-9, 29,-1, 25,3, 29,6, 24,15 },
            new double[] { 25,-9, 20,-11, 18,-15 },
            new double[] { 25,3, 23,8, 18,12 },
            new double[] { -23,11, -15,17, -19,18, -9,21, -11,23, 5,26, 1,23, 13,20, 10,18, 21,14 },
            new double[] { -9,21, -6,17, 0,17, 5,13 },
            new double[] { 13,20, 17,21, 21,19 }
        };

        StormFace(int side) : base(side)
        {
            BuildDisc(40, 0x976aff, 0x702ec8, Clouds);
        }

        static int Clouds(double x, double y, double r)
        {
            double u = x + 3.4 * Math.Sin(y * .32);
            double v = y + 2.6 * Math.Sin(x * .29 + 1.2);
            double banks = Math.Cos(.32 * u) + Math.Sin(.47 * v) + .46 * Math.Cos(.7 * u + .26 * v);
            double wisp = Math.Sin(u * 1.3 - .84 * v) * .12 + Math.Cos(u + v) * .13;
            int face = Grad(0x060821, 0x1c0c49, 0x371478, (r - 12) / 27);
            double strength = Sat((r - 15) / 9) * Sat((39 - r) / 9);
            return Blend(face, 0xac75ff, strength * Sat(.23 + .13 * banks + wisp));
        }

        protected override void Animate(OrbMotion motion, double amount)
        {
            for (int i = 0; i < Bolts.Length; i++)
            {
                int group = i / 3;
                double t = motion.Phase * Tau / (3.8 + .61 * group) + group * 2.24;
                bool fork = i % 3 != 0;
                double light = (.18 + .82 * Sq(.5 + .5 * Math.Cos(t))) * (fork ? .68 : 1);
                double[] points = Bolts[i];
                double x = points[0], y = points[1];
                for (int j = 2; j < points.Length; j += 2)
                {
                    double jitter = .74 * Math.Sin(t * 2 + j * 1.31);
                    double xx = points[j] + jitter, yy = points[j + 1] - .5 * jitter;
                    Stroke(Pixels, x, y, xx, yy, 5, 0x8130ff, light * .23);
                    Stroke(Pixels, x, y, xx, yy, 2, 0x9954ff, light * .69);
                    Stroke(Pixels, x, y, xx, yy, fork ? .55 : .92, 0xf5f4ff, light);
                    x = xx;
                    y = yy;
                }
            }
        }
    }
}
