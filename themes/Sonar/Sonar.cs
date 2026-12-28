using System;
using System.Collections.Generic;

namespace CodexWeekly
{
    internal sealed class SonarFace : SceneFace
    {
        internal static OrbTheme Define(string id, string title)
        {
            return new OrbTheme(id, title, 0xc2ffd5, 0x41ffc2, 0x00bfa7, side => new SonarFace(side));
        }

        const int Phosphor = 0x40ffb8;
        struct Sample
        {
            internal int Index;
            internal float Angle, Radius;
        }
        readonly Sample[] sweep;
        static readonly double[] Bearings = { -1, 1.2, 2.64, 3.94 };
        static readonly double[] Distances = { 24, 22, 27, 20 };

        SonarFace(int side) : base(side)
        {
            BuildDisc(40, Phosphor, 0x00bc97, Dial);
            var samples = new List<Sample>();
            for (int y = 0; y < Side; y++)
            for (int x = 0; x < Side; x++)
            {
                double dx = axis[x], dy = axis[y], r = Math.Sqrt(dx * dx + dy * dy);
                int i = y * Side + x;
                if (r < 30.5)
                    samples.Add(new Sample { Index = i, Radius = (float)r, Angle = (float)Math.Atan2(dy, dx) });
                if (r < 36 || r > 44) continue;
                double cut = Coverage(.7 - Math.Min(Math.Abs(dx), Math.Abs(dy))) * Coverage(43 - r);
                if (cut > 0) dial[i] = Paint(dial[i], Phosphor, (int)(256 * cut));
            }
            sweep = samples.ToArray();
        }

        int Dial(double x, double y, double r)
        {
            int color = r < 31 ? Grad(0x02141d, 0x033133, 0x084445, (r - 14) / 17)
                               : Blend(0x084445, 0x03181f, (r - 31) / 8);
            double circle = r < 34 ? Math.Abs(r - Math.Round(r / 10) * 10) : Math.Abs(r - 37);
            color = Blend(color, Phosphor, .29 * Coverage(.275 - circle));
            if (r > 12 && r < 30 && r % 4 < 2)
            {
                double grid = Math.Min(Math.Min(Math.Abs(x), Math.Abs(y)), Math.Abs(Math.Abs(x) - Math.Abs(y)) * .707);
                color = Blend(color, Phosphor, .33 * Coverage(.3 - grid));
            }
            if (r > 37 && r < 40)
            {
                double tick = Math.Atan2(y, x) * 48 / Tau;
                double d = Math.Abs(tick - Math.Round(tick)) * Tau * r / 48;
                color = Blend(color, Phosphor, .6 * Coverage(.3 - d) * Coverage(r - 37.8) * Coverage(39 - r));
            }
            return color;
        }

        protected override void Animate(OrbMotion motion, double amount)
        {
            double head = motion.Phase % 5 * Tau / 5 - .82;
            foreach (var p in sweep)
            {
                double a = head - p.Angle;
                if (a < 0) a += Tau;
                if (a > Tau) a -= Tau;
                if (a > 1.6 && a < Tau - .2) continue;
                double r = p.Radius, fade = Sat((r - 6) / 14) * Coverage(30 - r);
                int i = p.Index;
                int c = Blend(dial[i], Phosphor, .57 * fade * Sat(1 - a / 1.6));
                double ray = Coverage(.5 - Math.Min(a, Tau - a) * r);
                Pixels[i] = Blend(c, r > 23 ? 0xdcfff5 : Phosphor, ray * fade);
            }
            for (int i = 0; i < Bearings.Length; i++)
            {
                double angle = Bearings[i], x = Distances[i] * Math.Cos(angle), y = Distances[i] * Math.Sin(angle);
                double life = (head - angle + Tau) % Tau / Tau;
                double light = .3 + .7 * Sat(life / .04) * Sq(Sat((.58 - life) / .54));
                Spark(x, y, i == 0 ? 1.6 : 1, Phosphor, light, 6);
                for (int row = First(y - 5), end = Last(y + 5); row <= end; row++)
                for (int col = First(x - 5), last = Last(x + 5); col <= last; col++)
                {
                    double d = Math.Sqrt(Sq(axis[col] - x) + Sq(axis[row] - y));
                    Tint(row * Side + col, Phosphor, (int)(192 * light * Coverage(.3 - Math.Abs(3.6 - d))));
                }
            }
        }
    }
}
