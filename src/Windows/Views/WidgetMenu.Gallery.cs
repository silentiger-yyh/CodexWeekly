using System;
using System.Collections.Generic;
using System.Drawing;
using System.Windows.Forms;

namespace CodexWeekly
{
    internal sealed partial class WidgetMenu
    {
        const int RowHeight = 86, TileWidth = 60;
        readonly Dictionary<OrbTheme, Bitmap> thumbnails = new Dictionary<OrbTheme, Bitmap>();
        readonly Timer hover = new Timer { Interval = 80 };
        readonly Action<OrbTheme> preview, select;
        readonly int mainCount;
        MenuOrbPreview header;
        OrbTheme pending;
        int thumbnailSize;

        void DrawThumb(Graphics g, OrbTheme theme, float x, float y, int side)
        {
            int pixels = (int)Math.Round(46 * Zoom);
            if (thumbnailSize != pixels)
            {
                ClearThumbnails();
                thumbnailSize = pixels;
            }
            Bitmap image;
            if (!thumbnails.TryGetValue(theme, out image))
            {
                image = ThemeMenu.Thumbnail(theme, pixels);
                thumbnails.Add(theme, image);
            }
            g.DrawImage(image, x - side / 2f, y - side / 2f, side, side);
        }

        void BuildGallery()
        {
            var back = new MenuButton("返回", new Rectangle(10, 9, 40, 40), delegate(Graphics g, bool hot)
            {
                if (hot) MenuInk.Box(g, MenuInk.Hover, 1, 1, 38, 38, 10);
                MenuIcons.Draw(g, MenuIcon.Back, 20, 20, MenuInk.Text);
            });
            back.Click += delegate { ChangePage(false); };
            Items.Add(back);
            int y = 79;
            foreach (var section in OrbThemes.Sections)
            {
                int x = 12;
                foreach (var theme in section.Themes)
                {
                    var bounds = new Rectangle(x, y, TileWidth, 63);
                    var tile = new MenuButton(theme.Title, bounds, (g, hot) => DrawTile(g, hot, theme), true);
                    tile.AccessibleRole = AccessibleRole.RadioButton;
                    tile.MouseEnter += delegate { HoverTheme(theme); };
                    tile.MouseLeave += delegate { HoverTheme(null); };
                    tile.Click += delegate { select(theme); };
                    Items.Add(tile);
                    x += TileWidth;
                }
                y += RowHeight;
            }
            header = new MenuOrbPreview(delegate
            {
                Invalidate(new Rectangle((int)(252 * Zoom), 0, (int)(70 * Zoom), (int)(58 * Zoom)));
            });
            hover.Tick += delegate
            {
                hover.Stop();
                if (!gallery || !Visible) return;
                if (onDesktop) preview(pending);
                else if (pending == null) header.Clear();
                else header.Display(pending, quota, settings.BallMotion, (int)Math.Round(54 * Zoom));
                Invalidate(new Rectangle(0, 0, Width, (int)(59 * Zoom)));
            };
        }

        void HoverTheme(OrbTheme theme)
        {
            hover.Stop();
            pending = theme;
            if (gallery) hover.Start();
        }

        void ChangePage(bool open)
        {
            gallery = open;
            SuspendLayout();
            if (header == null) BuildGallery();
            size.Finish();
            for (int i = 0; i < Items.Count; i++)
            {
                Items[i].Available = (i >= mainCount) == gallery;
                if (i > mainCount)
                    ((MenuButton)Items[i]).Checked = OrbThemes.All[i - mainCount - 1] == settings.Theme;
            }
            ResumeLayout(true);
            if (!open)
            {
                hover.Stop();
                pending = null;
                header.Clear();
                if (onDesktop) preview(null);
            }
            Invalidate();
        }

        void DrawGallery(Graphics g)
        {
            MenuInk.Label(g, "悬浮球主题", MenuInk.Text, 56, 29, 15);
            var theme = pending ?? settings.Theme;
            MenuInk.Label(g, theme.Title, MenuInk.Accent, 249, 29, 12, StringAlignment.Far);
            if (header.Frame != null)
                g.DrawImage(header.Frame, 258, 2, 54, 54);
            else DrawThumb(g, theme, 285, 29, 52);
            MenuInk.LineAt(g, 56, 304);
            int y = 69;
            foreach (var section in OrbThemes.Sections)
            {
                MenuInk.Label(g, section.Title, MenuInk.Muted, 20, y, 11);
                y += RowHeight;
            }
        }

        void DrawTile(Graphics g, bool hot, OrbTheme theme)
        {
            bool active = theme == settings.Theme;
            if (hot || active)
                MenuInk.Box(g, active ? Color.FromArgb(32, MenuInk.Accent) : MenuInk.Hover,
                            1.5f, 1, 57, 61, 10, active ? Color.FromArgb(130, MenuInk.Accent) : MenuInk.Line);
            DrawThumb(g, theme, 30, 23, 46);
            MenuInk.Label(g, theme.Title, active ? MenuInk.Accent : MenuInk.Text, 30, 51, 11, StringAlignment.Center);
            if (active)
            {
                MenuInk.Box(g, MenuInk.Accent, 43, 4, 12, 12, 6);
                var state = g.Save();
                g.TranslateTransform(49, 10);
                g.ScaleTransform(.7f, .7f);
                MenuIcons.Draw(g, MenuIcon.Check, 0, 0, MenuInk.Rgb(0x123431));
                g.Restore(state);
            }
        }

        void ClearThumbnails()
        {
            foreach (var image in thumbnails.Values) image.Dispose();
            thumbnails.Clear();
        }

        void DisposeGallery()
        {
            hover.Dispose();
            if (header != null) header.Dispose();
            ClearThumbnails();
        }
    }
}
