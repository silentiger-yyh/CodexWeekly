using System;
using System.Drawing;
using System.Reflection;
using System.Threading;
using System.Windows.Threading;
using Microsoft.Win32;
using Forms = System.Windows.Forms;

namespace CodexWeekly
{
    // One message loop, tray icon and quota monitor across all display modes.
    // Startup in ball mode never needs to instantiate the WPF card or load XAML.
    internal sealed partial class Widget : IDisposable
    {
        readonly Dispatcher ui = Dispatcher.CurrentDispatcher;
        readonly HideDelay delay = new HideDelay();
        readonly System.Diagnostics.Stopwatch clock = System.Diagnostics.Stopwatch.StartNew();
        readonly DispatcherTimer edgeTimer = new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(100) };
        readonly UsageMonitor monitor;
        readonly Forms.NotifyIcon tray = new Forms.NotifyIcon();
        readonly WidgetSettings settings;
        IDesktopView view;
        Rectangle? resizeStart;
        bool closing, busy;

        // Only a publisher waiting for this specific launch needs a readiness signal.
        internal void NotifyReady(string id)
        {
            Guid token;
            EventWaitHandle ready;
            if (view.ShownNow && Guid.TryParseExact(id, "N", out token) &&
                EventWaitHandle.TryOpenExisting(@"Local\CodexWeekly-Ready-" + token.ToString("N"), out ready))
                using (ready) ready.Set();
        }

        internal Widget(string path)
        {
            settings = new WidgetSettings(path);
            monitor = new UsageMonitor(Render);
            edgeTimer.Tick += delegate
            {
                CheckEdge();
            };
            tray.Icon = Icon.ExtractAssociatedIcon(Assembly.GetExecutingAssembly().Location);
            tray.Text = "Codex 周额度";
            tray.MouseDown += delegate(object sender, Forms.MouseEventArgs e)
            {
                if (e.Button == Forms.MouseButtons.Right)
                    EnsureMenu();
            };
            tray.MouseClick += delegate(object sender, Forms.MouseEventArgs e)
            {
                if (e.Button == Forms.MouseButtons.Left)
                    ToggleVisibility();
            };
        }

        internal void Start(bool showBall)
        {
            DefaultLocation();
            settings.Load();
            if (showBall)
                settings.Mode = WidgetMode.Ball;
            view = Open(settings.Mode, settings.Left, settings.Top);
            KeepVisible();
            if (showBall)
                Save();
#if VERIFY
            if (Preview)
                return;
#endif
            tray.Visible = true;
            SystemEvents.DisplaySettingsChanged += OnScreenChanged;
            SystemEvents.PowerModeChanged += OnPowerChanged;
            ArmEdge(2000);
            monitor.Start();
        }
        internal void Post(Action action)
        {
            if (!closing && !ui.HasShutdownStarted)
                ui.BeginInvoke(new Action(delegate {
                    if (!closing)
                        action();
                }));
        }
#if VERIFY
        internal bool Preview;
        internal IDesktopView PreviewWindow
        {
            get {
                return view;
            }
        }
#endif
        IDesktopView Open(WidgetMode layout, double x, double y)
        {
            byte alpha = 255;
#if VERIFY
            if (Preview)
                alpha = 0;
#endif
            if (layout == WidgetMode.Ball)
            {
                var ball = new BallWindow(this, alpha);
                try
                {
                    ball.SetTheme(settings.Theme);
                    ball.SetOrbSize(settings.OrbSizePercent);
                    ball.Prepare(layout, x, y, settings.Pinned, settings.BallMotion);
                    if (ball.Presented)
                        return ball;
                }
                catch (System.ComponentModel.Win32Exception)
                {
                }
                catch (EntryPointNotFoundException)
                {
                }
                catch (InvalidOperationException)
                {
                }
                ball.Finish();
            }
            // Keep the previous vector dial for Windows sessions without layered bitmap support.
            var panel = CreatePanel(alpha);
            panel.SetTheme(settings.Theme);
            if (layout == WidgetMode.Ball)
                panel.SetOrbSize(settings.OrbSizePercent);
            panel.Prepare(layout, x, y, settings.Pinned, settings.BallMotion);
            return panel;
        }
        [System.Runtime.CompilerServices.MethodImpl(System.Runtime.CompilerServices.MethodImplOptions.NoInlining)]
        IDesktopView CreatePanel(byte alpha)
        {
            return new PanelWindow(this) { Opacity = alpha / 255.0 };
        }

        public void Quit()
        {
            if (closing)
                return;
            closing = true;
            ui.BeginInvokeShutdown(DispatcherPriority.Background);
        }
        public void Dispose()
        {
            closing = true;
            edgeTimer.Stop();
            SystemEvents.DisplaySettingsChanged -= OnScreenChanged;
            SystemEvents.PowerModeChanged -= OnPowerChanged;
            monitor.Dispose();
            if (view != null)
                view.Finish();
            tray.Visible = false;
            var icon = tray.Icon;
            tray.Dispose();
            if (icon != null)
                icon.Dispose();
            if (menu != null)
                menu.Dispose();
        }
        public void Sync()
        {
            monitor.Sync();
        }
        void Render(Quota q, DateTimeOffset now, bool syncing, string error, bool expired)
        {
            if (closing)
                return;
            busy = syncing;
            if (menu != null && menu.Visible) menu.UpdateQuota(q, syncing);
            string label = view.Draw(q, now, syncing, error, expired);
            if (tray.Text != label)
                tray.Text = label;
        }
        public void FinishedMoving()
        {
            if (closing || !view.ShownNow)
                return;
            var after = view.Box;
            var area = Forms.Screen.FromRectangle(after).WorkingArea;
            settings.Dock = settings.AutoHide ? DockGeometry.Nearest(after, area, view.Scale) : DockSide.None;
            Place(after, area);
            ArmEdge(0);
            Save();
        }
        public void TogglePin()
        {
            settings.Pinned = !settings.Pinned;
            view.Pin(settings.Pinned);
            Save();
        }
        internal void PreviewOrbSize(int percent)
        {
            percent = OrbSize.Clamp(percent);
            if (closing || percent == settings.OrbSizePercent)
                return;
            Rectangle start = resizeStart ?? view.Box;
            resizeStart = start;
            settings.OrbSizePercent = percent;
            if (settings.Mode != WidgetMode.Ball)
                return;
            if (view.Tucked)
                ExpandEdge(false, 800);
            var area = Forms.Screen.FromRectangle(start).WorkingArea;
            view.SetOrbSize(percent);
            var current = view.Box;
            var target = OrbSize.AroundCenter(start, current.Size, area, settings.Dock);
            if (current.Location != target.Location)
                view.MoveTo(target);
        }
        internal void FinishOrbResize()
        {
            if (closing || !resizeStart.HasValue)
                return;
            resizeStart = null;
            Save();
        }
        public void NextMode()
        {
            Post(delegate { SetMode(Card.Next(settings.Mode)); });
        }
        internal void SelectTheme(OrbTheme selected)
        {
            if (closing)
                return;
            settings.Theme = selected;
            if (settings.Mode != WidgetMode.Ball)
            {
                SetMode(WidgetMode.Ball);
                return;
            }
            view.SetTheme(settings.Theme);
            if (!view.ShownNow || view.Tucked)
                Reveal();
            Save();
        }
        internal void SetMode(WidgetMode requested)
        {
            if (closing)
                return;
            if (!view.ShownNow || view.Tucked)
                Reveal();
            if (settings.Mode == requested)
                return;
            edgeTimer.Stop();
            var before = view.Box;
            var area = Forms.Screen.FromRectangle(before).WorkingArea;
            double scale = view.Scale;
            var old = view;
            view = Open(requested, before.X / scale, before.Y / scale);
            settings.Mode = requested;
            monitor.Show();
            old.Finish();
            Action position = delegate
            {
                if (closing || !view.ShownNow || settings.Mode != requested)
                    return;
                var box = view.Box;
                var to = DockGeometry.Resize(before, box, area, settings.Dock);
                if (to.Location != box.Location)
                    view.MoveTo(to);
                ArmEdge(1100);
                Save();
            };
            position();
            ui.BeginInvoke(DispatcherPriority.ContextIdle, position);
        }
        void ToggleVisibility()
        {
            if (view.ShownNow && !view.Tucked)
                HideToTray();
            else
                Reveal();
        }
        public void HideToTray()
        {
            edgeTimer.Stop();
            view.Hide();
            view.Expand(false);
        }
        internal void Reveal()
        {
            if (closing || view == null)
                return;
            view.Reveal();
            ExpandEdge(false, 2000);
            KeepVisible();
            monitor.Poll();
        }
        void ToggleAutoHide()
        {
            settings.AutoHide = !settings.AutoHide;
            ExpandEdge(false, 1400);
            var bounds = view.Box;
            var area = Forms.Screen.FromRectangle(bounds).WorkingArea;
            settings.Dock =
                settings.AutoHide && view.ShownNow ? DockGeometry.Nearest(bounds, area, view.Scale) : DockSide.None;
            if (view.ShownNow)
                Place(bounds, area);
            ArmEdge(1400);
            Save();
        }
        void ArmEdge(int graceMs)
        {
            edgeTimer.Stop();
            delay.Reset(clock.ElapsedMilliseconds, graceMs);
            if (view.ShownNow && !closing && !view.Tucked && settings.AutoHide && settings.Dock != DockSide.None)
                edgeTimer.Start();
        }
        void CheckEdge()
        {
            if (!view.ShownNow || closing || !settings.AutoHide || settings.Dock == DockSide.None || view.Tucked)
            {
                edgeTimer.Stop();
                return;
            }
            bool interacting = view.Interacting || (menu != null && menu.Visible) ||
                               Forms.Control.MouseButtons != Forms.MouseButtons.None;
            if (!delay.Due(clock.ElapsedMilliseconds, view.Box.Contains(Forms.Cursor.Position), interacting))
                return;
            edgeTimer.Stop();
            view.Tuck(settings.Dock);
        }
        public void ExpandEdge(bool animate, int graceMs)
        {
            view.Expand(animate);
            ArmEdge(graceMs);
        }
        void OnPowerChanged(object sender, PowerModeChangedEventArgs e)
        {
            if (e.Mode == PowerModes.Resume)
                Post(delegate {
                    monitor.Poll();
                    RecheckScreen();
                });
        }
        void OnScreenChanged(object sender, EventArgs e)
        {
            Post(RecheckScreen);
        }
        void RecheckScreen()
        {
            if (closing || !view.ShownNow)
                return;
            ExpandEdge(false, 1500);
            KeepVisible();
        }
        void DefaultLocation()
        {
            var area = Forms.Screen.PrimaryScreen.WorkingArea;
            double scale = BallWindow.SystemScale();
            double width = Card.WidthFor(settings.Mode);
            settings.Left = Math.Max(area.Left / scale, area.Right / scale - width - 5);
            settings.Top = area.Top / scale + Math.Min(54, Math.Max(0, area.Height / scale - 252));
        }
        void KeepVisible()
        {
            if (closing || !view.ShownNow)
                return;
            var bounds = view.Box;
            if (!bounds.IsEmpty)
                Place(bounds, Forms.Screen.FromRectangle(bounds).WorkingArea);
        }
        void Place(Rectangle bounds, Rectangle area)
        {
            var target = DockGeometry.Place(bounds, area, settings.Dock);
            if (bounds.Location != target.Location)
                view.MoveTo(target);
        }

        void Save()
        {
            settings.Save(view.Box, view.Scale);
        }
    }
}
