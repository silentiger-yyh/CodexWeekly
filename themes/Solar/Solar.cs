using System;

namespace CodexWeekly
{
    internal sealed class SolarFace : OrbitFace
    {
        const int Sunlight = 0xffecad, Amber = 0xffae3a, Ember = 0xf25527;
        internal static OrbTheme Define(string id, string title)
        {
            return new OrbTheme(id, title, Sunlight, Amber, Ember, side => new SolarFace(side));
        }

        SolarFace(int side) : base(side, 42)
        {
            BuildDisc(42, Amber, Ember, Face);
        }

        int Face(double x, double y, double r)
        {
            int face = r < 27 ? Grad(0x100d17, 0x291321, 0x651f12, (r - 13) / 14)
                              : Grad(0x651f12, 0x31171a, 0x170f16, (r - 27) / 15);
            if (r <= 36) return face;
            double tick = Math.Atan2(y, x) * 30 / Pi;
            double distance = Math.Abs(tick - Math.Round(tick)) * Tau * r / 60;
            bool major = ((int)Math.Round(tick)) % 5 == 0;
            double cut = Coverage(r - (major ? 37 : 38.8)) * Coverage(40.6 - r);
            return Mix(face, Sunlight, (int)((major ? 230 : 110) * cut * Coverage((major ? .6 : .34) - distance)));
        }

        protected override void Animate(OrbMotion motion, double amount)
        {
            double t = motion.Phase % 1584;
            int first = (int)(t * Turn / 16);
            foreach (var p in interior)
            {
                int a = p.Angle - first;
                int ink = Grad(Ember, Amber, Sunlight, .5 + .5 * CosAt(a));
                int c = dial[p.Index];
                for (int j = 0; j < 5; j++)
                {
                    double d = p.Radius - 26.6 - 2.4 * SinAt(3 * a + j * 274) - .75 * CosAt(9 * a - j * 424);
                    c = Mix(c, ink, (int)((j == 2 ? 240 : 92) * Coverage(.38 - Math.Abs(d))));
                }
                Pixels[p.Index] = c;
            }
            double head = Tau * t / 9;
            int angle = (int)Math.Round(head * Turn / Tau);
            foreach (var p in orbit)
            {
                int a = (angle - p.Angle) & (Turn - 1);
                double tail = 1 - a * Tau / Turn / 1.6;
                if (tail <= 0) continue;
                double cut = Coverage(.62 - Math.Abs(p.Radius - 42));
                int ink = Blend(Amber, Sunlight, tail);
                Tint(p.Index, ink, (int)(cut * tail * 256));
            }
            for (int j = 0; j < 15; j++)
                Light(26 + 3 * Math.Sin(j * 1.8), j * 2.4 - t * Tau / 11, j % 3 == 0 ? .9 : .45, Amber, 4, 0);
            Light(42, head, 2.1, Amber, 11, 0);
        }
    }
}
