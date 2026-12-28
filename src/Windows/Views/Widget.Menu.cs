using System;
using System.Drawing;
using Forms = System.Windows.Forms;

namespace CodexWeekly
{
    internal sealed partial class Widget
    {
        Forms.ContextMenuStrip menu;
        void EnsureMenu()
        {
            if (menu != null)
                return;
            menu = new Forms.ContextMenuStrip();
            Forms.ToolStripMenuItem visibilityItem, cardItem, ballItem, motionItem, autoItem, pinItem, refreshItem;
            menu.Font = new Font("Microsoft YaHei UI", 9F);
            visibilityItem = AddMenuItem("隐藏到托盘", ToggleVisibility);
            refreshItem = AddMenuItem("立即同步", Sync);
            menu.Items.Add(new Forms.ToolStripSeparator());
            cardItem = AddMenuItem("卡片模式", delegate { SetMode(WidgetMode.Card); });
            ballItem = AddMenuItem("悬浮球模式", delegate { SetMode(WidgetMode.Ball); });
            menu.Items.Add(new Forms.ToolStripSeparator());
            menu.Items.Add(
                ThemeMenu.Create(() => settings.Theme, selected => Post(delegate { SelectTheme(selected); })));
            motionItem = AddMenuItem("悬浮球动效", delegate {
                settings.BallMotion = !settings.BallMotion;
                view.Animate(settings.BallMotion);
                Save();
            });
            autoItem = AddMenuItem("贴边自动隐藏", ToggleAutoHide);
            pinItem = AddMenuItem("保持置顶", TogglePin);
            AddMenuItem("移到屏幕右上角", ResetLocation);
            AddMenuItem("退出", Quit);
            menu.Opening += delegate
            {
                visibilityItem.Text = view.ShownNow && !view.Tucked ? "隐藏到托盘" : "显示到桌面";
                pinItem.Checked = settings.Pinned;
                cardItem.Checked = settings.Mode == WidgetMode.Card;
                ballItem.Checked = settings.Mode == WidgetMode.Ball;
                motionItem.Checked = settings.BallMotion;
                autoItem.Checked = settings.AutoHide;
                refreshItem.Enabled = !busy;
            };
            menu.Closed += delegate
            {
                delay.Reset(clock.ElapsedMilliseconds, 800);
            };
            tray.ContextMenuStrip = menu;
        }
        public void ContextMenu()
        {
            EnsureMenu();
            menu.Show(Forms.Cursor.Position);
        }
        Forms.ToolStripMenuItem AddMenuItem(string name, Action execute)
        {
            var item = new Forms.ToolStripMenuItem(name);
            item.Click += delegate
            {
                Post(execute);
            };
            menu.Items.Add(item);
            return item;
        }
    }
}
