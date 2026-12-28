using System;
using System.Drawing;
using System.Linq;
using System.Windows.Forms;
using CodexWeekly;

internal static partial class Tests
{
    private static void CheckMenu()
    {
        var settings = new WidgetSettings(null) { Mode = WidgetMode.Ball, OrbSizePercent = 140 };
        OrbTheme selected = null;
        int resetPreview = 0, changes = 0;
        using (var menu = new WidgetMenu(settings, value => settings.OrbSizePercent = value, delegate { },
            theme => { if (theme == null) resetPreview++; }, theme => selected = theme))
        {
            var now = DateTimeOffset.UtcNow;
            var quota = new Quota(59, now.AddDays(3), now, false);
            var buttons = menu.Items.Cast<MenuButton>();
            Func<string, MenuButton> item = name => buttons.Single(button => button.Text == name);
            menu.Command += icon => { if (icon == MenuIcon.Pin) changes++; };
            menu.Prepare(true, true, quota, true);
            Check(!item("立即同步").Enabled && item("隐藏到托盘").Available, "menu honors refresh and visibility");
            menu.UpdateQuota(quota, false);
            item("保持置顶").PerformClick();
            item("恢复悬浮球原始大小").PerformClick();
            Check(changes == 1 && !item("保持置顶").CloseOnClick && settings.OrbSizePercent == OrbSize.Standard &&
                  item("立即同步").Enabled, "switches stay open, size reset and refresh work");
            var area = new Rectangle(-1920, -40, 1920, 1040);
            foreach (double scale in new[] { 1.0, 1.25, 1.5, 2.0 })
            {
                menu.Fit(area, scale);
                foreach (int x in new[] { area.Left, area.Right - 160 })
                {
                    var box = new Rectangle(x, area.Bottom - 160, 160, 160);
                    var point = new Point(box.Left + 80, box.Top + 80);
                    bool beside = menu.PositionBeside(ref point, area, box);
                    var bounds = new Rectangle(point, menu.Size);
                    Check(beside && area.Contains(bounds) && !box.IntersectsWith(bounds),
                          "keep edge preview clear at " + scale + "x");
                }
                item("悬浮球主题").PerformClick();
                var visible = buttons.Where(button => button.Available).ToList();
                Check(visible.Count == OrbThemes.All.Count + 1 && visible.All(button =>
                      menu.ClientRectangle.Contains(button.Bounds) && !button.Bounds.IsEmpty &&
                      !visible.Any(other => other != button && other.Bounds.IntersectsWith(button.Bounds))),
                      "all theme choices fit without overlap at " + scale + "x");
                using (var image = new Bitmap(menu.Width, menu.Height))
                    menu.DrawToBitmap(image, menu.ClientRectangle);
                Check(menu.Navigate(Keys.Escape) && item("悬浮球主题").Available && selected == null,
                      "escape restores the main page without selecting");
            }
            Check(resetPreview == 4, "leaving the gallery restores the desktop preview");
            menu.Fit(new Rectangle(0, 0, 800, 590), 2);
            Check(menu.Height < 590, "small work area fits the full menu");
            menu.Prepare(false, false, null, false);
            item("悬浮球主题").PerformClick();
            item(OrbThemes.All[2].Title).PerformClick();
            Check(selected == OrbThemes.All[2] && item("显示到桌面") != null, "tray gallery selects by theme identity");
        }
    }
}
