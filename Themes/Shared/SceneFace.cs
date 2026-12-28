using System;

namespace CodexWeekly
{
    // Coordinates are relative to the orb center, in DIPs, with positive Y
    // pointing down. Prepare the stationary art once per theme and DPI.
    internal abstract class SceneFace : OrbFace
    {
        protected readonly double[] axis;

        protected SceneFace(int side) : base(side)
        {
            axis = new double[side];
            for (int i = 0; i < side; i++) axis[i] = (coord[i] - C) * Zoom;
        }

        protected double Coverage(double inset) { return Sat(inset * dpi + .5); }
        protected int First(double x) { return Math.Max(0, (int)Math.Floor(Side * .5 + x * dpi)); }
        protected int Last(double x) { return Math.Min(Side - 1, (int)Math.Ceiling(Side * .5 + x * dpi)); }

        protected static int Blend(int a, int b, double fraction)
        {
            // Blend is for opaque surfaces. Mix returns its argument directly
            // at an endpoint, which may be an RGB literal with no alpha bits.
            return Opaque | Mix(a, b, (int)(fraction * 256));
        }

        protected static int Paint(int pixel, int color, int amount)
        {
            if (amount <= 0) return pixel;
            if (amount >= 256) return Opaque | color;
            int alpha = (int)((uint)pixel >> 24);
            Over(ref pixel, ref alpha, color, amount);
            return (Math.Min(255, alpha) << 24) | (pixel & 0xffffff);
        }

        protected void Tint(int index, int color, int amount)
        {
            Pixels[index] = Paint(Pixels[index], color, amount);
        }

        protected void BuildDisc(double radius, int rim, int halo, Func<double, double, double, int> shade)
        {
            for (int y = 0; y < Side; y++)
            for (int x = 0; x < Side; x++)
            {
                double dx = axis[x], dy = axis[y], r = Math.Sqrt(dx * dx + dy * dy);
                if (r > radius + 10) continue;
                int alpha = (int)(55 * Sat(1 - Math.Abs(r - radius) / 10));
                int pixel = Mix(0, halo, alpha);
                if (r <= radius + 1)
                {
                    int color = shade(dx, dy, r);
                    color = Mix(color, rim, (int)(106 * Coverage(.35 - Math.Abs(r - radius))));
                    Over(ref pixel, ref alpha, color, (int)(256 * Coverage(radius - r)));
                }
                dial[y * Side + x] = (Math.Min(255, alpha) << 24) | (pixel & 0xffffff);
            }
        }

        // Stationary strokes and points are composited into the background
        // at construction. Their extents are expressed in the same DIPs.
        protected void Stroke(double x0, double y0, double x1, double y1,
                              double width, int color, double opacity = 1)
        {
            Stroke(dial, x0, y0, x1, y1, width, color, opacity);
        }

        protected void Stroke(int[] target, double x0, double y0, double x1, double y1,
                              double width, int color, double opacity = 1)
        {
            double dx = x1 - x0, dy = y1 - y0, length2 = dx * dx + dy * dy;
            double margin = width * .5 + 1;
            int left = First(Math.Min(x0, x1) - margin), right = Last(Math.Max(x0, x1) + margin);
            int top = First(Math.Min(y0, y1) - margin), bottom = Last(Math.Max(y0, y1) + margin);
            for (int row = top; row <= bottom; row++)
            for (int col = left; col <= right; col++)
            {
                double x = axis[col] - x0, y = axis[row] - y0;
                double s = length2 == 0 ? 0 : Sat((x * dx + y * dy) / length2);
                double distance = Math.Sqrt(Sq(x - s * dx) + Sq(y - s * dy));
                int i = row * Side + col;
                target[i] = Paint(target[i], color, (int)(256 * opacity * Coverage(width * .5 - distance)));
            }
        }

        protected void Dot(double x, double y, double radius, int color, double opacity = 1)
        {
            Stroke(x, y, x, y, radius * 2, color, opacity);
        }

        // A tiny antialiased circle with an optional soft halo and four pointed
        // rays. Rasterize only the particle's bounds, never another full frame.
        protected void Spark(double x, double y, double radius, int color, double light,
                             double halo = 0, double flare = 0, double rotation = 0)
        {
            if (light <= 0) return;
            double cos = Math.Cos(rotation), sin = Math.Sin(rotation);
            double box = Math.Max(halo, Math.Max(radius, flare)) + 1;
            int x0 = First(x - box), x1 = Last(x + box), y0 = First(y - box), y1 = Last(y + box);
            for (int row = y0; row <= y1; row++)
            for (int col = x0; col <= x1; col++)
            {
                int i = row * Side + col;
                double dx = axis[col] - x, dy = axis[row] - y;
                double d = Math.Sqrt(dx * dx + dy * dy);
                if (d < halo) Tint(i, color, (int)(210 * light * (1 - d / halo)));
                double body = Coverage(radius - d);
                if (flare > 0)
                {
                    double u = Math.Abs(cos * dx + sin * dy), v = Math.Abs(cos * dy - sin * dx);
                    body = Math.Max(body, Coverage(flare - Math.Max(u, v) - 4 * Math.Min(u, v)));
                }
                if (body > 0) Tint(i, halo == 0 ? color : 0xffffff, (int)(256 * body * light));
            }
        }
    }
}
