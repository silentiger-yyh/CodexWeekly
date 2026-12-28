using System;

namespace CodexWeekly
{
    internal sealed class AlpineFace : SceneFace
    {
        internal static OrbTheme Define(string id, string title)
        {
            return new OrbTheme(id, title, 0xf1feff, 0x83ecff, 0x5595ff, side => new AlpineFace(side));
        }

        struct Flake
        {
            internal double X, Y, Size;
        }
        readonly Flake[] snow = new Flake[44];

        AlpineFace(int side) : base(side)
        {
            BuildDisc(39, 0xabdbff, 0x508ae9, Landscape);
            for (int i = 0; i < 52; i++)
            {
                double x = -38 + i * 31 % 77, y = -38 + i * i * 13 % 31;
                if (x * x + y * y < 37 * 37 && Sq(x + 8) + Sq(y + 22) > 49)
                    Dot(x, y, i % 9 == 0 ? .7 : .34, 0xffffff, .75);
            }
            for (int i = 0; i < snow.Length; i++)
            {
                double r = 21 + 12 * Math.Abs(Math.Sin(i * 1.35));
                snow[i] = new Flake { X = r * Math.Cos(i * 2.4), Y = r * Math.Sin(i * 2.4), Size = i / 2 % 4 == 0 ? .87 : .46 };
            }
        }

        int Landscape(double x, double y, double r)
        {
            double d = Math.Sqrt(Sq(x + 8) + Sq(y + 22));
            double shadow = Math.Sqrt(Sq(x + 5.25) + Sq(y + 24.25));
            int color = y < 2 ? Grad(0x0c1638, 0x142654, 0x22558c, (y + 32) / 34)
                              : Blend(0x22558c, 0x85dbee, (y - 2) / 19);
            color = Blend(color, 0x97cdff, .55 * Sq(Sat(1 - d / 14)));
            color = Blend(color, 0xfaffff, Coverage(6 - d) * Coverage(shadow - 5.75));

            // Separate silhouettes use different slopes. The near ridge and
            // tree line mask the bases, leaving a dark strip for the value.
            double ridge = 4 + 3 * Math.Cos(.22 * x) - .36 * Math.Abs(x);
            color = Blend(color, 0x608fce, Coverage(y - ridge));
            color = Peak(color, (x + 27) / .96, (y + 4) / .96);
            color = Peak(color, (x - 22) / 1.05, (y + 2) / 1.05);
            color = Peak(color, (x + 3) / .72, (y - 12) / .72);
            double valley = 28 - Math.Abs(x) * .42;
            color = Blend(color, 0x112958, Coverage(y - valley + 4));
            double tree = Math.Round((x + 38) / 2.5);
            double h = 3.4 + 3.5 * Math.Abs(Math.Cos(tree * 1.76));
            double canopy = valley - h * Sat(1 - Math.Abs(x + 38 - tree * 2.5) / 2);
            color = Blend(color, 0x081634, Coverage(y - canopy));
            double shade = Sat((29 - Math.Abs(x)) / 10) * Sat((15 - Math.Abs(y)) / 7);
            return Blend(color, 0x071639, .66 * shade);
        }

        int Peak(int color, double x, double y)
        {
            double u = Math.Abs(x);
            double slope = u < 9 ? (x > 0 ? 1.22 : 1.31) * u : 11 + (u - 9) * .92;
            if (y < slope - 1) return color;
            int rock = x > 0 && x > (y - 8) * .5 ? 0x4876b5 : 0x224580;
            double ice = 5.6 + u * .79 + 2 * Math.Sin(1.28 * x) + 1.4 * Math.Cos(.65 * x);
            int face = Blend(rock, 0xd8f6ff, Coverage(ice - y));
            // Contrast under the readout in the middle of the frame.
            face = Blend(face, 0x102651, .7 * Sat((13 - y) / 9));
            return Blend(color, face, Coverage(y - slope));
        }

        protected override void Animate(OrbMotion motion, double amount)
        {
            for (int layer = 0; layer < 2; layer++)
            {
                double t = (motion.Phase / (layer == 0 ? 4 : 5.5) + .5 * layer) % 1;
                double opacity = .5 - .5 * Math.Cos(Tau * t);
                for (int i = layer; i < snow.Length; i += 2)
                {
                    var p = snow[i];
                    Spark(p.X, p.Y - 5 + t * 10, p.Size, 0xffffff, opacity);
                }
            }
        }
    }
}
