using System;
using System.Collections.Generic;

namespace CodexWeekly
{
    // Polar caches for themes whose highlights travel around the bezel.
    internal abstract class OrbitFace : SceneFace
    {
        protected const int Turn = 4096;
        protected struct Polar
        {
            internal int Index, Angle;
            internal float Radius;
        }
        protected readonly Polar[] interior, orbit;
        static readonly double[] wave = BuildWave();

        static double[] BuildWave()
        {
            var table = new double[Turn];
            for (int i = 0; i < Turn; i++) table[i] = Math.Sin(i * Tau / Turn);
            return table;
        }

        protected OrbitFace(int side, double pathRadius) : base(side)
        {
            var inner = new List<Polar>();
            var outer = new List<Polar>();
            for (int y = 0; y < Side; y++)
            for (int x = 0; x < Side; x++)
            {
                double r = Math.Sqrt(Sq(axis[x]) + Sq(axis[y]));
                bool inBand = r >= 15 && r <= 30;
                bool onRing = Math.Abs(r - pathRadius) < 1.5;
                if (!inBand && !onRing) continue;
                var point = new Polar {
                    Index = y * Side + x,
                    Radius = (float)r,
                    Angle = (int)Math.Round(Math.Atan2(axis[y], axis[x]) * Turn / Tau)
                };
                if (inBand) inner.Add(point);
                if (onRing) outer.Add(point);
            }
            interior = inner.ToArray();
            orbit = outer.ToArray();
        }

        protected static double SinAt(int a) { return wave[a & (Turn - 1)]; }
        protected static double CosAt(int a) { return SinAt(a + Turn / 4); }

        protected void Light(double r, double angle, double size, int color, double halo, double flare)
        {
            Spark(r * Math.Cos(angle), r * Math.Sin(angle), size, color, 1, halo, flare, angle / 2);
        }
    }
}
