using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Text;

namespace CodexWeekly
{
    // All drawing and hit targets use the same 96-DPI coordinates.
    internal static class MenuInk
    {
        internal static readonly Color Text = Rgb(0xf2f6ff), Muted = Rgb(0xb1c0d5), Accent = Rgb(0x82efdb);
        internal static readonly Color Hover = Color.FromArgb(20, Color.White), Line = Color.FromArgb(27, Color.White);

        internal static Color Rgb(int hex) { return Color.FromArgb(255, Color.FromArgb(hex)); }

        internal static void Prepare(Graphics g, float scale)
        {
            g.ScaleTransform(scale, scale);
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.TextRenderingHint = TextRenderingHint.AntiAliasGridFit;
        }

        internal static GraphicsPath Round(float x, float y, float w, float h, float r)
        {
            var path = new GraphicsPath();
            float d = r * 2;
            path.AddArc(x, y, d, d, 180, 90);
            path.AddArc(x + w - d, y, d, d, 270, 90);
            path.AddArc(x + w - d, y + h - d, d, d, 0, 90);
            path.AddArc(x, y + h - d, d, d, 90, 90);
            path.CloseFigure();
            return path;
        }

        internal static void Box(Graphics g, Color color, float x, float y, float w, float h, float r,
                                 Color edge = default(Color))
        {
            using (var shape = Round(x, y, w, h, r))
            using (var brush = new SolidBrush(color))
            {
                g.FillPath(brush, shape);
                if (!edge.IsEmpty)
                    using (var pen = new Pen(edge, .9f)) g.DrawPath(pen, shape);
            }
        }

        internal static void Label(Graphics g, string value, Color color, float x, float mid, float size = 13,
                                   StringAlignment align = StringAlignment.Near, bool numeric = false)
        {
            using (var font = new Font(numeric ? "Segoe UI Semibold" : "Microsoft YaHei UI",
                                       size, FontStyle.Regular, GraphicsUnit.Pixel))
            using (var brush = new SolidBrush(color))
            using (var fmt = new StringFormat(StringFormat.GenericTypographic))
            {
                fmt.Alignment = align;
                fmt.LineAlignment = StringAlignment.Center;
                g.DrawString(value, font, brush, x, mid, fmt);
            }
        }

        internal static void LineAt(Graphics g, float y, float right)
        {
            using (var pen = new Pen(Line, 1)) g.DrawLine(pen, 20, y, right, y);
        }

        internal static void Toggle(Graphics g, float x, float y, bool enabled)
        {
            Box(g, enabled ? Accent : Rgb(0x465269), x, y, 34, 19, 9.5f);
            using (var brush = new SolidBrush(enabled ? Rgb(0x143736) : Text))
                g.FillEllipse(brush, x + (enabled ? 18 : 3), y + 3, 13, 13);
        }
    }
}
