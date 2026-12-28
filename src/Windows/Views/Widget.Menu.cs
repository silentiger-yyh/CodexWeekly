using System;
using System.Drawing;
using Forms = System.Windows.Forms;

namespace CodexWeekly
{
    internal sealed partial class Widget
    {
        WidgetMenu menu;
        bool previewOnDesktop;

        internal void PreviewTheme(OrbTheme theme)
        {
            if (!closing && settings.Mode == WidgetMode.Ball)
                view.SetTheme(theme ?? settings.Theme);
        }

        void EnsureMenu()
        {
            if (menu != null)
                return;
            menu = new WidgetMenu(settings, PreviewOrbSize, FinishOrbResize, PreviewTheme,
                                  selected => Post(delegate { SelectTheme(selected); }));
            menu.Command += delegate(MenuIcon command)
            {
                switch (command)
                {
                    case MenuIcon.Ball: Post(delegate { SetMode(WidgetMode.Ball); }); break;
                    case MenuIcon.Card: Post(delegate { SetMode(WidgetMode.Card); }); break;
                    case MenuIcon.Refresh: Post(Sync); break;
                    case MenuIcon.Hide: Post(ToggleVisibility); break;
                    case MenuIcon.Exit: Post(Quit); break;
                    case MenuIcon.Pin: TogglePin(); break;
                    case MenuIcon.Dock: ToggleAutoHide(); break;
                    case MenuIcon.Motion:
                        settings.BallMotion = !settings.BallMotion;
                        view.Animate(settings.BallMotion);
                        Save();
                        break;
                }
            };
            menu.Opening += delegate
            {
                menu.Prepare(view.ShownNow && !view.Tucked, previewOnDesktop, monitor.Current, busy);
            };
            menu.Closed += delegate
            {
                previewOnDesktop = false;
                delay.Reset(clock.ElapsedMilliseconds, 800);
            };
            tray.ContextMenuStrip = menu;
        }

        public void ContextMenu()
        {
            EnsureMenu();
            var point = Forms.Cursor.Position;
            var area = Forms.Screen.FromPoint(point).WorkingArea;
            menu.Fit(area, view.Scale);
            var box = settings.Mode == WidgetMode.Ball && view.ShownNow && !view.Tucked ? view.Box : Rectangle.Empty;
            previewOnDesktop = menu.PositionBeside(ref point, area, box);
            menu.Show(point);
        }
    }
}
