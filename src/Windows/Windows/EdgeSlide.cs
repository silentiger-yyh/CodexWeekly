using System;
using System.Diagnostics;

namespace CodexWeekly
{
    // The window stays on one monitor. Shift its pixels inside the existing
    // surface, preserving the current offset if the direction reverses.
    internal sealed class EdgeSlide
    {
        const double Duration = 0.145;
        DockSide lastSide;
        long start;
        double from, offset;
        int[] buffer;

        public bool Running
        {
            get {
                return start != 0;
            }
        }

        public void Stop()
        {
            start = 0;
        }

        public void ResetSurface()
        {
            Stop();
            buffer = null;
        }

        public void Begin(DockSide edge, bool animate, long now)
        {
            bool hiding = edge != DockSide.None;
            if (hiding)
                lastSide = edge;
            if (animate)
            {
                from = Running ? offset : (hiding ? 0 : 1);
                offset = from;
                start = now;
            }
            else
            {
                Stop();
                offset = hiding ? 1 : 0;
            }
        }

        public void Step(long now, bool hiding)
        {
            double t = Math.Min(1, (now - start) / (Stopwatch.Frequency * Duration));
            offset = hiding ? from + (1 - from) * t * t : from * (1 - t) * (1 - t);
            if (t >= 1)
                Stop();
        }

        public int[] Compose(int[] pixels, int size, double scale, bool tucked)
        {
            if (!tucked && !Running)
                return pixels;
            int n = Running ? (int)Math.Round(offset * size) : size;
            if (buffer == null || buffer.Length != pixels.Length)
                buffer = new int[pixels.Length];
            Array.Clear(buffer, 0, buffer.Length);
            if (n < size)
            {
                if (Vertical)
                {
                    int skip = lastSide == DockSide.Left ? n : 0;
                    for (int i = 0; i < pixels.Length; i += size)
                        Array.Copy(pixels, i + skip, buffer, i + n - skip, size - n);
                }
                else
                {
                    int skip = lastSide == DockSide.Top ? n : 0;
                    Array.Copy(pixels, skip * size, buffer, (n - skip) * size, (size - n) * size);
                }
            }
            if (tucked)
                PaintHandle(size, scale);
            return buffer;
        }

        bool Vertical
        {
            get {
                return lastSide == DockSide.Left || lastSide == DockSide.Right;
            }
        }
        bool Flipped
        {
            get {
                return lastSide == DockSide.Bottom || lastSide == DockSide.Right;
            }
        }

        // Share the 10 DIP strip's geometry between painting and hit testing.
        static int HandleColor(int k, int j, int size, double scale)
        {
            double x = (k + .5) / scale, y = Math.Abs(j + .5 - size * .5) / scale;
            double a = Math.Max(0, x - 5), b = Math.Max(0, y - 24);
            if (a * a + b * b > 25)
                return 0;
            int color = x < 1 || a * a + b * b > 16         ? 0x3e4e55
                        : Math.Abs(x - 5) <= 1.5 && y <= 14 ? 0x70e5c1
                                                            : 0x1b232b;
            return unchecked((int)0xff000000) | color;
        }

        void PaintHandle(int size, double scale)
        {
            int width = (int)Math.Ceiling(10 * scale);
            for (int j = 0; j < size; j++)
                for (int k = 0; k < width; k++)
                {
                    int color = HandleColor(k, j, size, scale);
                    if (color == 0)
                        continue;
                    int z = Flipped ? size - 1 - k : k;
                    buffer[Vertical ? j * size + z : z * size + j] = color;
                }
        }

        public bool HitHandle(int x, int y, int size, double scale)
        {
            if (x < 0 || y < 0 || x >= size || y >= size)
                return false;
            int k = Vertical ? x : y;
            if (Flipped)
                k = size - 1 - k;
            return HandleColor(k, Vertical ? y : x, size, scale) != 0;
        }
    }
}
