using System;
using System.Collections.Generic;

namespace CodexWeekly
{
    internal sealed class MatrixFace : SceneFace
    {
        internal static OrbTheme Define(string id, string title)
        {
            return new OrbTheme(id, title, 0xf4ff83, 0x98fc38, 0x10cb5a, side => new MatrixFace(side));
        }

        // Each 3 by 5 digit is packed row-major into fifteen bits. Tile the
        // strip vertically, with the leading glyph brighter than its trail.
        static readonly int[] Glyphs = { 0x7b6f, 0x2c97, 0x73e7, 0x73cf, 0x5bc9, 0x79cf, 0x79ef, 0x7249, 0x7bef, 0x7bcf };
        const int Period = 60;
        struct Cell
        {
            internal int Index, Column;
            internal float Y, Opacity;
        }
        readonly Cell[][] columns = new Cell[13][];
        readonly double[][] strips = new double[13][];

        MatrixFace(int side) : base(side)
        {
            BuildDisc(39, 0x8eec5b, 0x47ca19, Terminal);
            for (int j = 0; j < columns.Length; j++)
            {
                strips[j] = BuildStrip(j);
                var list = new List<Cell>();
                double x = (j - 6) * 4.6;
                int left = First(x - 1.6), right = Last(x + 1.6);
                for (int row = 0; row < side; row++)
                for (int col = left; col <= right; col++)
                {
                    double dx = axis[col], dy = axis[row];
                    if (dx * dx + dy * dy > 30 * 30) continue;
                    int u = (int)Math.Floor(dx - x + 1.5);
                    if (u < 0 || u >= 3) continue;
                    double shade = 1 - .9 * Sat((14 - Math.Abs(dy)) / 4) * Sat((26 - Math.Abs(dx)) / 5);
                    list.Add(new Cell { Index = row * side + col, Column = u * Period,
                                        Y = (float)(dy + 30), Opacity = (float)shade });
                }
                columns[j] = list.ToArray();
            }
            for (int a = -1; a <= 1; a += 2)
            for (int b = -1; b <= 1; b += 2)
            {
                Stroke(31 * a, 31 * b, 23 * a, 31 * b, 1.4, 0xc3fd4a);
                Stroke(31 * a, 31 * b, 31 * a, 23 * b, 1.4, 0xc3fd4a);
                Dot(27 * a, 27 * b, 1, 0x56f073);
            }
        }

        static double[] BuildStrip(int column)
        {
            var strip = new double[3 * Period];
            for (int row = 0; row < Period / 6; row++)
            {
                int glyph = Glyphs[(column * 7 + row * 3) % Glyphs.Length];
                for (int bit = 0; bit < 15; bit++)
                    if ((glyph & (1 << (14 - bit))) != 0)
                        strip[bit % 3 * Period + row * 6 + bit / 3] = .13 + .87 * row / 9.0;
            }
            return strip;
        }

        static int Terminal(double x, double y, double r)
        {
            int body = Grad(0x020f0c, 0x092613, 0x071504, (r - 8) / 30);
            return Blend(body, 0x45b329, .04 * (1 + Math.Cos(y * Pi)));
        }

        protected override void Animate(OrbMotion motion, double amount)
        {
            for (int j = 0; j < columns.Length; j++)
            {
                double drop = (motion.Phase * (14 + 3.4 * (j % 5)) + j * 26.81 + .5) % Period;
                double[] strip = strips[j];
                foreach (var cell in columns[j])
                {
                    double y = cell.Y - drop;
                    if (y < 0) y += Period;
                    if (y >= Period) y -= Period;
                    int row = (int)y, next = row + 1 == Period ? 0 : row + 1;
                    double a = strip[cell.Column + row], b = strip[cell.Column + next];
                    if (a == 0 && b == 0) continue;
                    double opacity = (a + (b - a) * Coverage(y - row - .5)) * cell.Opacity;
                    int ink = row >= 53 ? 0xedff9b : 0x69f943;
                    Pixels[cell.Index] = Blend(dial[cell.Index], ink, opacity);
                }
            }
        }
    }
}
