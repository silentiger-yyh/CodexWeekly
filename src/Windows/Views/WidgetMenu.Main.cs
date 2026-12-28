using System;
using System.Drawing;
using System.Windows.Forms;

namespace CodexWeekly
{
    internal sealed partial class WidgetMenu
    {
        MenuButton Add(string text, Rectangle rect, Action<Graphics, bool> paint, MenuIcon command, bool close = true)
        {
            var button = new MenuButton(text, rect, paint, close);
            button.Click += delegate
            {
                if (Command != null) Command(command);
                button.Invalidate();
            };
            Items.Add(button);
            return button;
        }

        void DrawMain(Graphics g)
        {
            MenuInk.Label(g, "Codex", MenuInk.Text, 20, 29, 21, StringAlignment.Near, true);
            MenuInk.Label(g, "周额度", MenuInk.Muted, 90, 31, 13);
            bool valid = quota != null && quota.Current(DateTimeOffset.UtcNow);
            string value = valid ? Quota.Percent(quota.Remaining) + "%" : "–";
            var tint = valid && quota.Remaining <= 25 ? MenuInk.Rgb(0xffc275) : MenuInk.Accent;
            MenuInk.Box(g, Color.FromArgb(25, tint), 168, 17, 90, 26, 10);
            MenuInk.Label(g, "剩余", tint, 179, 30, 11);
            MenuInk.Label(g, value, tint, 248, 29, 15, StringAlignment.Far, true);
            MenuInk.Box(g, Color.FromArgb(85, Color.Black), 15, 60, 294, 40, 12, MenuInk.Line);
            MenuInk.LineAt(g, 221, 304);
            MenuInk.LineAt(g, 362, 304);
            MenuIcons.Draw(g, MenuIcon.Size, 32, 170, MenuInk.Muted);
            MenuInk.Label(g, "球体大小", MenuInk.Text, 56, 170);
        }

        void RefreshIcon(Graphics g, bool hot)
        {
            MenuInk.Box(g, hot ? MenuInk.Hover : Color.FromArgb(10, Color.White), 3, 3, 34, 34, 11, MenuInk.Line);
            MenuIcons.Draw(g, MenuIcon.Refresh, 20, 20, refresh.Enabled ? MenuInk.Text : Color.SlateGray);
        }

        void Mode(WidgetMode mode, MenuIcon icon, string title, int x)
        {
            var button = Add(title, new Rectangle(x, 63, 144, 34), delegate(Graphics g, bool hot)
            {
                bool active = settings.Mode == mode;
                var text = active ? MenuInk.Accent : hot ? MenuInk.Text : MenuInk.Muted;
                if (active || hot)
                    MenuInk.Box(g, active ? MenuInk.Rgb(0x304a54) : MenuInk.Hover, .5f, .5f, 143, 33, 9,
                                active ? Color.FromArgb(49, MenuInk.Accent) : Color.Transparent);
                MenuIcons.Draw(g, icon, mode == WidgetMode.Ball ? 49 : 55, 17, text);
                MenuInk.Label(g, title, text, mode == WidgetMode.Ball ? 67 : 73, 17);
            }, icon);
            button.AccessibleRole = AccessibleRole.RadioButton;
            Opening += delegate { button.Checked = settings.Mode == mode; };
        }

        void DrawTheme(Graphics g, bool hot)
        {
            if (hot) MenuInk.Box(g, MenuInk.Hover, 0, 1, 304, 40, 10);
            DrawThumb(g, settings.Theme, 22, 21, 37);
            MenuInk.Label(g, "主题", MenuInk.Text, 46, 21);
            MenuInk.Label(g, settings.Theme.Title, hot ? MenuInk.Accent : MenuInk.Muted, 268, 21,
                          12, StringAlignment.Far);
            MenuIcons.Draw(g, MenuIcon.Next, 285, 21, MenuInk.Muted);
        }

        void Toggle(MenuIcon icon, string name, int y, Func<bool> read)
        {
            var button = Add(name, new Rectangle(10, y, 304, 41), delegate(Graphics g, bool hot)
            {
                if (hot) MenuInk.Box(g, MenuInk.Hover, 0, 1, 304, 39, 10);
                MenuIcons.Draw(g, icon, 22, 20.5f, hot ? MenuInk.Accent : MenuInk.Muted);
                MenuInk.Label(g, name, MenuInk.Text, 46, 20.5f);
                MenuInk.Toggle(g, 258, 11, read());
            }, icon, false);
            button.AccessibleRole = AccessibleRole.CheckButton;
            Opening += delegate { button.Checked = read(); };
            button.Click += delegate { button.Checked = read(); };
        }

        void VisibilityIcon(Graphics g, bool hot)
        {
            if (hot) MenuInk.Box(g, MenuInk.Hover, 0, 0, 121, 36, 10);
            var tint = hot ? MenuInk.Text : MenuInk.Muted;
            MenuIcons.Draw(g, shown ? MenuIcon.Hide : MenuIcon.Show, 22, 18, tint);
            MenuInk.Label(g, visibility.Text, tint, 46, 18);
        }

        static void ExitIcon(Graphics g, bool hot)
        {
            var tint = hot ? MenuInk.Rgb(0xffaca9) : MenuInk.Muted;
            if (hot) MenuInk.Box(g, Color.FromArgb(23, tint), 9, 0, 81, 36, 10);
            MenuIcons.Draw(g, MenuIcon.Exit, 28, 18, tint);
            MenuInk.Label(g, "退出", tint, 46, 18);
        }
    }
}
