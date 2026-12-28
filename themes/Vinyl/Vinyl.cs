using System;
using System.Collections.Generic;

namespace CodexWeekly
{
    internal sealed class VinylFace : SceneFace
    {
        internal static OrbTheme Define(string id, string title)
        {
            return new OrbTheme(id, title, 0xfff9ed, 0xf8f5ee, 0x9faec4, side => new VinylFace(side));
        }

        struct Groove
        {
            internal int Index;
            internal float Bearing;
        }
        readonly Groove[] grooves;
        static readonly int[] Graphite = { 0x18171c, 0x565760, 0x19191e, 0x09090d, 0x46484e, 0x141315, 0x18171c };

        VinylFace(int side) : base(side)
        {
            BuildDisc(41.5, 0xffffff, 0, Record);
            Tonearm();
            // Cache the angular phase only where a reflection can land. The
            // cartridge and arm stay still as the pair of highlights travels.
            var tracks = new List<Groove>();
            for (int y = 0; y < Side; y++)
            for (int x = 0; x < Side; x++)
            {
                double dx = axis[x], dy = axis[y], r2 = dx * dx + dy * dy;
                if (r2 < 19 * 19 || r2 > 40.5 * 40.5) continue;
                if (dx > 18 && dy < -10 && Math.Abs(.6 * dx + dy + 1.2) < 4.2) continue;
                double angle = Math.Atan2(dy, dx);
                tracks.Add(new Groove { Index = y * Side + x, Bearing = (float)(angle < 0 ? angle + Pi : angle) });
            }
            grooves = tracks.ToArray();
        }

        int Record(double x, double y, double r)
        {
            double a = (Math.Atan2(y, x) - 35 * Pi / 180 + Tau) % Tau * 6 / Tau;
            int j = Math.Min((int)a, 5);
            int vinyl = Blend(Graphite[j], Graphite[j + 1], a - j);
            int groove = (int)Math.Round(r) - 19;
            if (groove >= 0 && groove < 22)
                vinyl = Blend(vinyl, 0xffffff, (groove % 6 == 0 ? .33 : .15) * Coverage(.2 - Math.Abs(19 + groove - r)));
            int label = Grad(0x7a0925, 0xd5253e, 0xf45640, (r - 5) / 14);
            label = Blend(label, 0xffffff, .48 * Coverage(.2 - Math.Abs(17 - r)));
            // Preserve the label's saturated edge while giving the white
            // percentage enough contrast at its widest glyph positions.
            double shade = Sat((15 - Math.Abs(y)) / 6) * Sat((25 - Math.Abs(x)) / 5);
            return Blend(Blend(vinyl, label, Coverage(18.8 - r)), 0x32031a, .38 * shade);
        }

        void Tonearm()
        {
            Dot(38, -30, 6, 0x161820);
            Dot(38, -30, 5, 0x9d9da8);
            Dot(37.6, -30.5, 4.3, 0xe3e3e1);
            Stroke(38, -30, 33, -21, 4.8, 0x050409);
            Stroke(33, -21, 23, -15, 4.8, 0x050409);
            Stroke(38, -30, 33, -21, 2.7, 0xbcbcc6);
            Stroke(33, -21, 23, -15, 2.7, 0xbcbcc6);
            Stroke(37.6, -30.4, 32.6, -21.4, 1, 0xffffff);
            Stroke(32.6, -21.4, 22.6, -15.4, 1, 0xffffff);
            Dot(38, -30, 2.1, 0x35363d);
            Stroke(21.7, -14.2, 25.1, -16.25, 6.4, 0x090a0e);
            Stroke(21, -13.8, 24, -15.6, 4, 0xef3445);
            Stroke(20.6, -15, 23.6, -16.8, 1, 0xffafa5);
        }

        protected override void Animate(OrbMotion motion, double amount)
        {
            double phase = motion.Phase % 12 * Tau / 12;
            double head = (.6 + phase) % Pi;
            foreach (var p in grooves)
            {
                double d = Math.Abs(p.Bearing - head);
                if (d > Pi / 2) d = Pi - d;
                if (d > .54) continue;
                double strength = d < .27 ? .06 + .26 * d / .27 : .32 * (.54 - d) / .27;
                Pixels[p.Index] = Blend(dial[p.Index], 0xffffff, strength);
            }
            for (int i = 0; i < 3; i++)
            {
                double a = phase - 1.7 + i * .14;
                Spark(14 * Math.Cos(a), 14 * Math.Sin(a), .57, 0xffffff, .72);
            }
        }
    }
}
