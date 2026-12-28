using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;
using System.Windows.Forms;

namespace CodexWeekly
{
    // Keep the thumbnails between opens, but only animate one hovered face.
    internal static class ThemeMenu
    {
        sealed class Choice : ToolStripMenuItem
        {
            readonly OrbTheme theme;
            internal Choice(OrbTheme theme, Action<OrbTheme> hover, Action<OrbTheme> select) : base(theme.Title)
            {
                this.theme = theme;
                MouseEnter += delegate
                {
                    hover(theme);
                };
                MouseLeave += delegate
                {
                    hover(null);
                };
                Click += delegate
                {
                    select(theme);
                };
            }

            internal void Prepare(OrbTheme active, int size)
            {
                Checked = active == theme;
                if (Image != null && Image.Width == size)
                    return;
                var previous = Image;
                Image = Thumbnail(theme, size);
                if (previous != null)
                    previous.Dispose();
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

        internal static ToolStripMenuItem Create(WidgetSettings settings, Func<bool> onDesktop, Func<Quota> quota,
                                                 Action<OrbTheme> preview, Action<OrbTheme> select)
        {
            var menu = new ToolStripMenuItem("悬浮球主题");
            var list = (ToolStripDropDownMenu)menu.DropDown;
            list.ShowImageMargin = true;
            list.ShowCheckMargin = true;
            var header = new MenuOrbPreview();
            list.Items.Add(header);
            bool desktop = false;
            OrbTheme pending = null;
            var timer = new Timer { Interval = 80 };
            Action<OrbTheme> hover = delegate(OrbTheme theme)
            {
                timer.Stop();
                pending = theme;
                if (list.Visible)
                    timer.Start();
            };
            timer.Tick += delegate
            {
                timer.Stop();
                if (!list.Visible)
                    return;
                if (desktop)
                    preview(pending);
                else
                    header.Display(pending ?? settings.Theme, quota(), pending != null && settings.BallMotion);
            };
            foreach (var section in OrbThemes.Sections)
            {
                if (list.Items.Count > 1)
                    list.Items.Add(new ToolStripSeparator());
                list.Items.Add(new ToolStripLabel(section.Title) { ForeColor = SystemColors.GrayText });
                foreach (var theme in section.Themes)
                    list.Items.Add(new Choice(theme, hover, select));
            }
            menu.DropDownOpening += delegate
            {
                double scale = menu.Owner.DeviceDpi / 96.0;
                int size = Math.Max(22, (int)Math.Round(22 * scale));
                desktop = onDesktop();
                list.SuspendLayout();
                try
                {
                    header.Available = !desktop;
                    if (!desktop)
                    {
                        header.Size = new Size((int)Math.Round(124 * scale), (int)Math.Round(96 * scale));
                        header.Display(settings.Theme, quota(), false);
                    }
                    list.ImageScalingSize = new Size(size, size);
                    foreach (ToolStripItem entry in list.Items)
                    {
                        var item = entry as Choice;
                        if (item != null)
                            item.Prepare(settings.Theme, size);
                    }
                }
                finally
                {
                    list.ResumeLayout();
                }
            };
            menu.DropDownClosed += delegate
            {
                timer.Stop();
                pending = null;
                if (desktop)
                    preview(null);
                header.Clear();
            };
            menu.Disposed += delegate
            {
                timer.Dispose();
            };
            return menu;
        }

        internal static void CopyPixels(OrbArt art, Bitmap image)
        {
            var pixels = image.LockBits(new Rectangle(0, 0, art.Side, art.Side), ImageLockMode.WriteOnly,
                                        PixelFormat.Format32bppPArgb);
            try
            {
                Marshal.Copy(art.Pixels, 0, pixels.Scan0, art.Pixels.Length);
            }
            finally
            {
                image.UnlockBits(pixels);
            }
        }

        internal static Bitmap Thumbnail(OrbTheme theme, int size)
        {
            var art = new OrbArt(OrbArt.CanvasSize, theme);
            art.SetDial(41, 68);
            art.Render(new OrbMotion());
            using (var image = new Bitmap(art.Side, art.Side, PixelFormat.Format32bppPArgb))
            {
                CopyPixels(art, image);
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
                catch
                {
                    icon.Dispose();
                    throw;
                }
            }
        }
    }
}
