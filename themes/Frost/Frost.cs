using System;

namespace CodexWeekly
{
    internal sealed class FrostFace : SceneFace
    {
        internal static OrbTheme Define(string id, string title)
        {
            return new OrbTheme(id, title, 0xffffff, 0xaaf3ff, 0x7a9fff, side => new FrostFace(side));
        }

        FrostFace(int side) : base(side)
        {
            BuildDisc(39.5, 0xc8f3ff, 0x74b7ff, Ice);
            for (int i = 0; i < 16; i++)
            {
                double a = 2.4 * i, r = 27 + 3.5 * Math.Cos(1.68 * i);
                Dot(r * Math.Cos(a), r * Math.Sin(a), i % 3 == 0 ? .76 : .44, 0xc0edff, .63);
            }
        }

        static int Ice(double x, double y, double r)
        {
            double a = Math.Atan2(y, x);
            double facets = Math.Cos(6 * a) + .53 * Math.Sin(12 * a) + .64 * Math.Cos(18 * a);
            int face = Grad(0x091428, 0x143259, 0x3d6b8d, (r - 9) / 30);
            face = Blend(face, 0xadf2ff, Sat((r - 17) / 19) * (.26 + .12 * facets));
            return Blend(face, 0x061333, .4 * Sat((14 - Math.Abs(y)) / 6));
        }

        // Scaling the branches in place gives breathing motion without
        // turning the crystal or moving its center underneath the readout.
        void Crystal(double radius, double angle, double light)
        {
            for (int i = 0; i < 6; i++)
            {
                double a = angle + i * Tau / 6;
                double u = radius * Math.Cos(a), v = radius * Math.Sin(a);
                double readout = Sat((13 - Math.Abs(v * .48)) / 5);
                double from = .47 + .15 * readout;
                double opacity = light * (1 - .64 * readout);
                Stroke(Pixels, from * u, from * v, u, v, 1.12, 0xd5f5ff, opacity);
                for (int n = 0; n < 4; n++)
                {
                    double q = .52 + n * .11;
                    if (q < from) continue;
                    double length = (1 - q) * .42;
                    double ox = u * q, oy = v * q;
                    for (int sign = -1; sign <= 1; sign += 2)
                    {
                        double xx = ox + length * (u - sign * v), yy = oy + length * (v + sign * u);
                        Stroke(Pixels, ox, oy, xx, yy, .88, 0xb1ecff, opacity);
                    }
                    Spark(ox, oy, 1.06, 0xe5faff, opacity);
                }
                Spark(u, v, 1.12, 0x81ebff, light, 5.5, 1.9);
            }
        }

        protected override void Animate(OrbMotion motion, double amount)
        {
            double t = motion.Phase * Tau / 6.8;
            double pulse = .5 + .5 * Math.Cos(t);
            Crystal(41 + 7.6 * pulse, -Pi / 2, .47 + .53 * pulse);
            Crystal(40 - 5 * pulse, 0, .89 - .46 * pulse);
            Spark(-15, -20, .84, 0x7acaff, .5 + .42 * Math.Sin(2 * t), 5, 3.4);
            Spark(12, 24, .84, 0x7acaff, .5 - .42 * Math.Sin(2 * t), 5, 3.4);
        }
    }
}
