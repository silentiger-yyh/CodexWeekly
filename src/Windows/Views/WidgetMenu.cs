using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Windows.Forms;
using System.Windows.Forms.Layout;

namespace CodexWeekly
{
    internal sealed partial class WidgetMenu : ContextMenuStrip
    {
        const int PanelWidth = 324, PanelHeight = 414;
        static readonly LayoutEngine Pages = new MenuButton.PageLayout();
        readonly WidgetSettings settings;
        readonly OrbSizeControl size;
        readonly MenuButton refresh, themes, visibility;
        bool shown, onDesktop, gallery;
        Quota quota;
        float requestedZoom;
        internal float Zoom
        {
            get
            {
                // A drop-down can be constrained again by WinForms when its
                // native handle is created on a smaller monitor. Keep drawing
                // and hit testing on the same scale as the actual client area.
                Size client = ClientSize;
                if (client.Width <= 0 || client.Height <= 0) return requestedZoom;
                return Math.Min(requestedZoom, Math.Min(client.Width / (float)PanelWidth,
                                                        client.Height / (float)PanelHeight));
            }
        }
        internal event Action<MenuIcon> Command;

        public override LayoutEngine LayoutEngine { get { return Pages; } }

        // The custom surface includes its own one-pixel border.
        sealed class Surface : ToolStripRenderer { }

        internal WidgetMenu(WidgetSettings settings, Action<int> resize, Action finish, Action<OrbTheme> preview,
                            Action<OrbTheme> select)
        {
            this.settings = settings;
            this.preview = preview;
            this.select = select;
            SuspendLayout();
            ShowImageMargin = ShowCheckMargin = ShowItemToolTips = AutoSize = false;
            Padding = Margin = Padding.Empty;
            BackColor = MenuInk.Rgb(0x161d29);
            Renderer = new Surface();
            refresh = Add("立即同步", new Rectangle(268, 10, 40, 40), RefreshIcon, MenuIcon.Refresh);
            Mode(WidgetMode.Ball, MenuIcon.Ball, "悬浮球", 18);
            Mode(WidgetMode.Card, MenuIcon.Card, "卡片", 162);
            themes = new MenuButton("悬浮球主题", new Rectangle(10, 111, 304, 42), DrawTheme);
            themes.Click += delegate { ChangePage(true); };
            Items.Add(themes);
            size = new OrbSizeControl(this, settings.OrbSizePercent, resize, finish);
            Toggle(MenuIcon.Motion, "动态效果", 230, () => settings.BallMotion);
            Toggle(MenuIcon.Dock, "贴边自动隐藏", 271, () => settings.AutoHide);
            Toggle(MenuIcon.Pin, "保持置顶", 312, () => settings.Pinned);
            visibility = Add("隐藏到托盘", new Rectangle(10, 370, 121, 36), VisibilityIcon, MenuIcon.Hide);
            Add("退出", new Rectangle(224, 370, 90, 36), ExitIcon, MenuIcon.Exit);
            mainCount = Items.Count;
            Fit(Screen.FromPoint(Cursor.Position).WorkingArea, BallWindow.SystemScale());
            ResumeLayout(true);
        }

        internal void Fit(Rectangle area, double scale)
        {
            float zoom = (float)Math.Min(scale, Math.Min((area.Width - 8.0) / PanelWidth,
                                                         (area.Height - 8.0) / PanelHeight));
            if (requestedZoom == zoom && ClientSize.Width >= (int)(zoom * PanelWidth) &&
                ClientSize.Height >= (int)(zoom * PanelHeight)) return;
            requestedZoom = zoom;
            Size = new Size((int)Math.Round(zoom * PanelWidth), (int)Math.Round(zoom * PanelHeight));
            using (var outline = MenuInk.Round(0, 0, Width, Height, 18 * Zoom))
                Region = new Region(outline);
            PerformLayout();
        }

        internal bool PositionBeside(ref Point point, Rectangle area, Rectangle ball)
        {
            int gap = (int)Math.Round(5 * Zoom);
            int right = ball.Right + gap, left = ball.Left - gap - Width;
            bool beside = !ball.IsEmpty && (right + Width <= area.Right || left >= area.Left);
            if (beside) point.X = right + Width <= area.Right ? right : left;
            point.X = Math.Max(area.Left, Math.Min(point.X, area.Right - Width));
            point.Y = Math.Max(area.Top, Math.Min(point.Y - Height / 6, area.Bottom - Height));
            return beside;
        }

        internal void Prepare(bool visible, bool desktop, Quota current, bool busy)
        {
            shown = visible;
            onDesktop = desktop;
            UpdateQuota(current, busy);
            visibility.AccessibleName = visibility.Text = shown ? "隐藏到托盘" : "显示到桌面";
            themes.AccessibleName = "悬浮球主题 " + settings.Theme.Title;
            if (!desktop)
                Fit(Screen.FromPoint(Cursor.Position).WorkingArea, DeviceDpi / 96.0);
            Invalidate();
        }

        internal void UpdateQuota(Quota current, bool busy)
        {
            quota = current;
            refresh.Enabled = !busy;
            Invalidate(new Rectangle(0, 0, Width, (int)(60 * Zoom)));
        }

        protected override void OnItemClicked(ToolStripItemClickedEventArgs e)
        {
            // Framework dropdowns dismiss plain buttons before raising their Click.
            // Navigation, switches and sliders all stay on the current surface.
            var button = e.ClickedItem as MenuButton;
            if (button == null || button.CloseOnClick) base.OnItemClicked(e);
        }

        protected override void OnClosed(ToolStripDropDownClosedEventArgs e)
        {
            size.Finish();
            if (gallery) ChangePage(false);
            base.OnClosed(e);
        }

        protected override void Dispose(bool disposing)
        {
            if (disposing && size != null)
            {
                size.Dispose();
                DisposeGallery();
            }
            base.Dispose(disposing);
        }

        protected override void OnPaintBackground(PaintEventArgs e)
        {
            if (Zoom == 0) return;
            var g = e.Graphics;
            var state = g.Save();
            MenuInk.Prepare(g, Zoom);
            using (var bg = new LinearGradientBrush(new Point(0, 0), new Point(100, PanelHeight),
                                                   MenuInk.Rgb(0x263c4c), MenuInk.Rgb(0x141924)))
            {
                bg.WrapMode = WrapMode.TileFlipXY;
                bg.InterpolationColors = new ColorBlend {
                    Colors = new[] { MenuInk.Rgb(0x263c4c), MenuInk.Rgb(0x1d2736), MenuInk.Rgb(0x141924) },
                    Positions = new[] { 0f, .31f, 1f }
                };
                g.FillRectangle(bg, 0, 0, PanelWidth + 1, PanelHeight + 1);
            }
            MenuInk.Box(g, Color.Transparent, .6f, .6f, PanelWidth - 1.2f, PanelHeight - 1.2f, 17.5f,
                        Color.FromArgb(56, Color.White));
            if (gallery) DrawGallery(g);
            else DrawMain(g);
            g.Restore(state);
        }
    }
}
