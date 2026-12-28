using System.Drawing;
using System.Drawing.Drawing2D;

namespace CodexWeekly
{
    internal enum MenuIcon { Refresh, Back, Next, Ball, Card, Size, Motion, Dock, Pin, Hide, Show, Exit, Check }

    internal static class MenuIcons
    {
        internal static void Draw(Graphics g, MenuIcon icon, float x, float y, Color color)
        {
            var state = g.Save();
            g.TranslateTransform(x - 9, y - 9);
            using (var pen = new Pen(color, 1.55f) {
                StartCap = LineCap.Round, EndCap = LineCap.Round, LineJoin = LineJoin.Round })
            {
                switch (icon)
                {
                    case MenuIcon.Refresh:
                        g.DrawArc(pen, 2, 2, 14, 14, 25, 309);
                        g.DrawLines(pen, new[] { new Point(11, 6), new Point(16, 6), new Point(16, 1) });
                        break;
                    case MenuIcon.Back:
                        g.DrawLines(pen, new[] { new Point(8, 3), new Point(2, 9), new Point(8, 15) });
                        g.DrawLine(pen, 2, 9, 16, 9);
                        break;
                    case MenuIcon.Next:
                        g.DrawLines(pen, new[] { new Point(7, 5), new Point(11, 9), new Point(7, 13) });
                        break;
                    case MenuIcon.Ball:
                        g.DrawEllipse(pen, 2, 2, 14, 14);
                        g.DrawArc(pen, 5, 5, 8, 8, 190, 65);
                        break;
                    case MenuIcon.Card:
                        using (var path = MenuInk.Round(1.5f, 3, 15, 12, 2.5f)) g.DrawPath(pen, path);
                        g.DrawLine(pen, 5, 8, 9, 8);
                        g.DrawLine(pen, 5, 11, 13, 11);
                        break;
                    case MenuIcon.Size:
                        g.DrawEllipse(pen, 1.5f, 10.5f, 6, 6);
                        g.DrawLine(pen, 8, 10, 15, 3);
                        g.DrawLines(pen, new[] { new Point(10, 2), new Point(16, 2), new Point(16, 8) });
                        break;
                    case MenuIcon.Motion:
                        g.DrawPolygon(pen, new[] { new Point(7, 2), new Point(9, 8), new Point(14, 10),
                            new Point(9, 12), new Point(7, 17), new Point(5, 12), new Point(1, 10), new Point(5, 8) });
                        g.DrawLine(pen, 14, 1, 14, 5);
                        g.DrawLine(pen, 12, 3, 16, 3);
                        break;
                    case MenuIcon.Dock:
                        using (var path = MenuInk.Round(1.5f, 2, 15, 14, 3)) g.DrawPath(pen, path);
                        g.DrawLine(pen, 11, 3, 11, 15);
                        g.DrawLines(pen, new[] { new Point(5, 7), new Point(7, 9), new Point(5, 11) });
                        break;
                    case MenuIcon.Pin:
                        g.DrawPolygon(pen, new[] { new Point(10, 1), new Point(17, 8), new Point(14, 8),
                            new Point(10, 12), new Point(10, 15), new Point(3, 8), new Point(6, 8), new Point(10, 4) });
                        g.DrawLine(pen, 6, 12, 2, 16);
                        break;
                    case MenuIcon.Hide:
                    case MenuIcon.Show:
                        g.DrawLine(pen, 9, 2, 9, 11);
                        int tip = icon == MenuIcon.Hide ? 11 : 2, tail = icon == MenuIcon.Hide ? 7 : 6;
                        g.DrawLines(pen, new[] { new Point(5, tail), new Point(9, tip), new Point(13, tail) });
                        g.DrawLines(pen, new[] { new Point(2, 12), new Point(2, 15),
                            new Point(16, 15), new Point(16, 12) });
                        break;
                    case MenuIcon.Exit:
                        g.DrawArc(pen, 2, 2, 14, 14, -56, 292);
                        g.DrawLine(pen, 9, 1, 9, 8);
                        break;
                    case MenuIcon.Check:
                        g.DrawLines(pen, new[] { new Point(4, 9), new Point(8, 13), new Point(14, 5) });
                        break;
                }
            }
            g.Restore(state);
        }
    }
}
