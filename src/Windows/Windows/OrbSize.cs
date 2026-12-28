using System;
using System.Drawing;

namespace CodexWeekly
{
    internal static class OrbSize
    {
        internal const int Minimum = 50, Standard = 100, Maximum = 200;

        internal static int Clamp(int percent)
        {
            return Math.Max(Minimum, Math.Min(percent, Maximum));
        }

        // Screen placement uses device DPI. Only the orb canvas uses the user zoom.
        internal static int Pixels(int percent, double dpiScale)
        {
            return (int)Math.Round(OrbArt.CanvasSize * dpiScale * Clamp(percent) / 100.0);
        }

        internal static Rectangle AroundCenter(Rectangle start, Size size, Rectangle area, DockSide dock)
        {
            int x = start.X + (start.Width - size.Width) / 2;
            int y = start.Y + (start.Height - size.Height) / 2;
            return DockGeometry.Place(new Rectangle(x, y, size.Width, size.Height), area, dock);
        }
    }
}
