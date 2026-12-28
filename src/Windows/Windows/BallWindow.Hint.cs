using System;
using System.Drawing;
using System.Windows.Forms;

namespace CodexWeekly
{
    internal sealed partial class BallWindow
    {
        void ConfigureHint()
        {
            hint.OwnerDraw = true;
            hint.BackColor = MenuInk.Rgb(0x1d2736);
            hint.Popup += delegate(object sender, PopupEventArgs e)
            {
                if (Tucked || dragging || String.IsNullOrEmpty(tooltip))
                {
                    e.Cancel = true;
                    return;
                }
                bool twoLines = tooltip.Contains("\n");
                e.ToolTipSize = new Size((int)Math.Ceiling(scale * (twoLines ? 190 : 140)),
                                         (int)Math.Ceiling(scale * (twoLines ? 57 : 36)));
            };
            hint.Draw += delegate(object sender, DrawToolTipEventArgs e)
            {
                var g = e.Graphics;
                var state = g.Save();
                g.Clear(hint.BackColor);
                using (var edge = new Pen(MenuInk.Rgb(0x46556c)))
                    g.DrawRectangle(edge, 0, 0, e.Bounds.Width - 1, e.Bounds.Height - 1);
                MenuInk.Prepare(g, (float)scale);
                float x = (float)(e.Bounds.Width / scale / 2);
                string[] lines = e.ToolTipText.Split('\n');
                MenuInk.Label(g, lines[0].Trim(), MenuInk.Accent, x, 18, 13, StringAlignment.Center);
                if (lines.Length > 1)
                    MenuInk.Label(g, lines[1], MenuInk.Muted, x, 38, 12, StringAlignment.Center);
                g.Restore(state);
            };
        }
    }
}
