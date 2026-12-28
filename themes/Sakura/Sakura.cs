using System;

namespace CodexWeekly
{
    internal sealed class SakuraFace : SceneFace
    {
        internal static OrbTheme Define(string id, string title)
        {
            return new OrbTheme(id, title, 0xffd6de, 0xff85ad, 0xed5194, side => new SakuraFace(side));
        }

        SakuraFace(int side) : base(side)
        {
            BuildDisc(38.5, 0xffb1d3, 0xe54180, Night);
            for (int i = 0; i < 7; i++)
            {
                double y = 18 + i * 1.4, x = 7 + Math.Sin(i * 4.6) * 2, w = 2 + i * .8;
                Stroke(x - w, y, x + w, y, .7, 0xff97a6, .5 - .04 * i);
            }
            for (int i = 0; i < 17; i++)
            {
                double r = 26 + 3 * Math.Sin(i * 5.15);
                Dot(r * Math.Cos(i * 2.4), r * Math.Sin(i * 2.4), .55 + .3 * Math.Sin(i * 1.6), 0xffbfd9, .52);
            }
            Branch(0, 0, 1);
            Branch(1, 2, -.94);
        }

        int Night(double x, double y, double r)
        {
            int face = r < 30 ? Grad(0x190e20, 0x301028, 0x661739, (r - 10) / 20)
                              : Blend(0x661739, 0x3d122c, (r - 30) / 9);
            double d = Math.Sqrt(Sq(x - 9) + Sq(y + 21));
            face = Blend(face, 0xff7da1, .5 * Sq(Sat(1 - d / 14)));
            face = Blend(face, Blend(0xfff3db, 0xff8c9e, (y + 25) / 10), Coverage(5.6 - d));
            double mist = Coverage(.65 - Math.Abs(y + 19)) + Coverage(.3 - Math.Abs(y + 16.5));
            return Blend(face, 0xbd4765, mist * Sat(1 - Math.Abs(x - 3) / 14));
        }

        void Branch(double x, double y, double k)
        {
            int[] points = { -42, -1, -43, -10, -41, -19, -33, -27, -29, -32, -21, -38, -7, -43 };
            for (int i = 2; i < points.Length; i += 2)
            {
                double x0 = x + k * points[i - 2], y0 = y + k * points[i - 1];
                double x1 = x + k * points[i], y1 = y + k * points[i + 1];
                Stroke(x0, y0, x1, y1, 1.9, 0x371225);
                Stroke(x0, y0, x1, y1, .65, 0xcd6686);
            }
            Stroke(x - 38 * k, y - 22 * k, x - 40 * k, y - 33 * k, 1, 0xb65378);
            Stroke(x - 42 * k, y - 10 * k, x - 35 * k, y - 17 * k, .9, 0xb65378);
            Bud(x - 40 * k, y - 33 * k);
            Bud(x - 8 * k, y - 43 * k);
            Bud(x - 40 * k, y - 8 * k);
            if (k > 0) Blossom(x - 35 * k, y - 17 * k, 3.9, .5);
            else Bud(x - 35 * k, y - 17 * k);
            Blossom(x - 41 * k, y - 22 * k, k > 0 ? 5.1 : 3.7, -.4);
            Blossom(x - 18 * k, y - 39 * k, k > 0 ? 5.4 : 6.4, .35);
            Blossom(x - 30 * k, y - 31 * k, k > 0 ? 8.4 : 5.7, -.09);
        }

        void Bud(double x, double y)
        {
            Dot(x, y, 1.6, 0xee6894);
            Dot(x - .4, y - .5, .8, 0xffcdce);
        }

        void Blossom(double x, double y, double size, double rotation)
        {
            for (int i = 0; i < 5; i++)
            {
                double a = i * Tau / 5 + rotation;
                Petal(dial, x, y, size * (.96 + .09 * Math.Cos(i * 3.7)), a, 1);
            }
            for (int i = 0; i < 8; i++)
            {
                double a = i * Tau / 8;
                Dot(x + size * .22 * Math.Cos(a), y + size * .22 * Math.Sin(a), size * .055, 0xffce7c);
            }
            Dot(x, y, size * .12, 0xffede2);
        }

        // One notched petal shape is shared by the flowers and the drifting sprites.
        void Petal(int[] target, double x, double y, double size, double rotation, double opacity)
        {
            double cos = Math.Cos(rotation), sin = Math.Sin(rotation);
            double extent = size + 1;
            int x0 = First(x - extent), x1 = Last(x + extent), y0 = First(y - extent), y1 = Last(y + extent);
            for (int row = y0; row <= y1; row++)
            for (int col = x0; col <= x1; col++)
            {
                double dx = axis[col] - x, dy = axis[row] - y;
                double u = Math.Abs(dx * cos + dy * sin) / size, v = (dx * sin - dy * cos) / size;
                if (v < 0 || v > 1.15) continue;
                double w = 1 - Sq((v - .54) / .52) - Sq(u / .38);
                double shape = Math.Min(w * .21, Math.Min(1 - v, .83 + 1.2 * u - v));
                int ink = Grad(0xbc255a, 0xff96b6, 0xffedf0, v);
                int i = row * Side + col;
                target[i] = Paint(target[i], ink, (int)(256 * opacity * Coverage(shape * size)));
            }
        }

        protected override void Animate(OrbMotion motion, double amount)
        {
            for (int i = 0; i < 6; i++)
            {
                double t = (motion.Phase / (6.3 + i * .57) + (i * 7 + 4) % 40 / 40.0) % 1;
                double shift = i * 2.3;
                double x = (i % 2 == 0 ? -28 : 28) + 5 * Math.Sin(shift + t * Tau) + 14 * (t - .5);
                double a = shift + t * (i % 2 == 0 ? 6 : -6);
                double opacity = (.88 - .16 * t) * Sat(t / .16) * Sat((1 - t) / .2);
                Petal(Pixels, x - 2.5 * Math.Sin(a), -36 + 72 * t + 2.5 * Math.Cos(a), 5, a, opacity);
            }
        }
    }
}
