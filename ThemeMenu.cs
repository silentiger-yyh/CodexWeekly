using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;
using System.Windows.Forms;

namespace CodexWeekly
{
    // Render only when the submenu is opened. The menu owns the small
    // bitmaps, never the full-size scenes, clocks, or a second quota reader.
    internal static class ThemeMenu
    {
        sealed class Choice : ToolStripMenuItem
        {
            readonly OrbTheme theme;
            internal Choice(OrbTheme theme, Action<OrbTheme> select) : base(theme.Title)
            {
                this.theme = theme;
                Click += delegate { select(theme); };
            }

            internal void Prepare(OrbTheme active, int size)
            {
                Checked = active == theme;
                if (Image != null && Image.Width == size) return;
                var previous = Image;
                Image = Thumbnail(theme, size);
                if (previous != null) previous.Dispose();
            }

            protected override void Dispose(bool disposing)
            {
                if (disposing && Image != null)
                {
                    var owned = Image;
                    Image = null;
                    owned.Dispose();
                }
                base.Dispose(disposing);
            }
        }

        internal static ToolStripMenuItem Create(Func<OrbTheme> current, Action<OrbTheme> select)
        {
            var menu = new ToolStripMenuItem("悬浮球主题");
            var list = (ToolStripDropDownMenu)menu.DropDown;
            list.ShowImageMargin = true;
            list.ShowCheckMargin = true;
            foreach (var section in OrbThemes.Sections)
            {
                if (list.Items.Count > 0) list.Items.Add(new ToolStripSeparator());
                list.Items.Add(new ToolStripLabel(section.Title) { ForeColor = SystemColors.GrayText });
                foreach (var theme in section.Themes) list.Items.Add(new Choice(theme, select));
            }
            menu.DropDownOpening += delegate {
                int size = Math.Max(22, (int)Math.Round(22 * menu.Owner.DeviceDpi / 96.0));
                var active = current();
                list.SuspendLayout();
                try
                {
                    list.ImageScalingSize = new Size(size, size);
                    foreach (ToolStripItem entry in list.Items)
                    {
                        var item = entry as Choice;
                        if (item != null) item.Prepare(active, size);
                    }
                }
                finally { list.ResumeLayout(); }
            };
            return menu;
        }

        internal static Bitmap Thumbnail(OrbTheme theme, int size)
        {
            var art = new OrbArt(OrbArt.CanvasSize, theme);
            art.SetDial(41, 68);
            art.Render(new OrbMotion());
            using (var image = new Bitmap(art.Side, art.Side, PixelFormat.Format32bppPArgb))
            {
                var pixels = image.LockBits(new Rectangle(0, 0, art.Side, art.Side),
                    ImageLockMode.WriteOnly, PixelFormat.Format32bppPArgb);
                try { Marshal.Copy(art.Pixels, 0, pixels.Scan0, art.Pixels.Length); }
                finally { image.UnlockBits(pixels); }
                var icon = new Bitmap(size, size, PixelFormat.Format32bppPArgb);
                try
                {
                    using (var g = Graphics.FromImage(icon))
                    {
                        g.CompositingMode = CompositingMode.SourceCopy;
                        g.InterpolationMode = InterpolationMode.HighQualityBicubic;
                        g.PixelOffsetMode = PixelOffsetMode.HighQuality;
                        g.DrawImage(image, new Rectangle(0, 0, size, size));
                    }
                    return icon;
                }
                catch { icon.Dispose(); throw; }
            }
        }
    }
}
