using System;
using RectPx = System.Drawing.Rectangle;

namespace CodexWeekly
{
    internal enum DockSide
    {
        None,
        Left,
        Top,
        Right,
        Bottom
    }

    internal static class DockGeometry
    {
        // All screen coordinates use physical pixels. The panel has 15 DIPs of shadow
        // inside the outer window. A further 9 DIPs give a 24-DIP snap distance.
        public static DockSide Nearest(RectPx box, RectPx area, double dpi)
        {
            if (!box.IntersectsWith(area))
                return DockSide.None;
            int[] gaps = { box.Left - area.Left, box.Top - area.Top, area.Right - box.Right, area.Bottom - box.Bottom };
            double best = 9 * dpi;
            DockSide result = DockSide.None;
            for (int i = 0; i < gaps.Length; ++i)
            {
                if (gaps[i] > best || (result != DockSide.None && gaps[i] == best))
                    continue;
                result = (DockSide)(i + 1);
                best = gaps[i];
            }
            return result;
        }

        public static RectPx Place(RectPx box, RectPx area, DockSide side)
        {
            int right = Math.Max(area.Left, area.Right - box.Width);
            int bottom = Math.Max(area.Top, area.Bottom - box.Height);
            int x = side == DockSide.Left    ? area.Left
                    : side == DockSide.Right ? right
                                             : Math.Max(area.Left, Math.Min(box.X, right));
            int y = side == DockSide.Top      ? area.Top
                    : side == DockSide.Bottom ? bottom
                                              : Math.Max(area.Top, Math.Min(box.Y, bottom));
            return new RectPx(x, y, box.Width, box.Height);
        }

        public static RectPx Resize(RectPx old, RectPx current, RectPx area, DockSide side)
        {
            int dx = old.Width - current.Width, dy = old.Height - current.Height;
            bool onVertical = side == DockSide.Left || side == DockSide.Right;
            bool onHorizontal = side == DockSide.Top || side == DockSide.Bottom;
            // Preserve the handle's centre along the edge. Away from edges, keep the
            // heading still, with room to expand towards the interior of the screen.
            int x = old.X + (onHorizontal ? dx / 2 : old.Left - area.Left > area.Right - old.Right ? dx : 0);
            int y = old.Y + (onVertical ? dy / 2 : 0);
            return Place(new RectPx(x, y, current.Width, current.Height), area, side);
        }
    }

    internal sealed class HideDelay
    {
        public const int DelayMs = 650;
        private long outside = -1, earliest;
        public void Reset(long now, int graceMs)
        {
            outside = -1;
            earliest = now + graceMs;
        }
        public bool Due(long now, bool pointerInside, bool interacting)
        {
            if (pointerInside || interacting)
            {
                outside = -1;
                return false;
            }
            if (outside < 0)
                outside = now;
            return now >= earliest && now - outside >= DelayMs;
        }
    }
}
