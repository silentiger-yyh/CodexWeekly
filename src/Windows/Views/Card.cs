using System;
using System.Globalization;
using System.Reflection;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Documents;
using System.Windows.Markup;
using System.Windows.Media;
using System.Windows.Media.Animation;
using System.Windows.Shapes;
using System.Windows.Threading;

namespace CodexWeekly
{
    internal sealed class Card
    {
        public readonly Grid Root;
        public readonly Button Refresh, Exit, SwitchMode;
        private const double BallCenter = OrbArt.Radius, RingRadius = OrbArt.RingRadius;
        private readonly Grid ball;
        private LiquidOrb liquid;
        private bool motionEnabled = true;
        private OrbTheme theme = OrbThemes.Default;
        private readonly Path ring;
        private readonly Ellipse ringMarker, ringTip;
        private readonly Grid gauge;
        private readonly Border fill;
        private readonly Ellipse marker;
        private readonly Rectangle paceHit;
        private readonly DispatcherTimer clock = new DispatcherTimer { Interval=TimeSpan.FromSeconds(1) };
        private Quota quota;
        private bool hovering;
        private readonly Brush mint, gold, mute;
        private WidgetMode mode;
        private bool busy, spinning, suspended;
        private double drawnArc = -1;
        private double actual, expected;
        public string Description { get; private set; }
        public Card()
        {
            using (var s = Assembly.GetExecutingAssembly().GetManifestResourceStream("Card.xaml"))
                Root = (Grid)XamlReader.Load(s);
            SwitchMode = Find<Button>("SwitchMode");
            Refresh = Find<Button>("Refresh");
            Exit = Find<Button>("Exit");
            gauge = Find<Grid>("Gauge");
            fill = Find<Border>("Fill");
            marker = Find<Ellipse>("Marker");
            paceHit = Find<Rectangle>("PaceHit");
            ball = Find<Grid>("Ball");
            ring = Find<Path>("Ring");
            ringMarker = Find<Ellipse>("RingMarker");
            ringTip = Find<Ellipse>("RingTip");
            mint = (Brush)Root.Resources["Mint"];
            gold = (Brush)Root.Resources["Gold"];
            mute = (Brush)Root.Resources["Mute"];
            gauge.SizeChanged += delegate { MoveBar(); };
            paceHit.MouseEnter += delegate { ShowPace(true); };
            paceHit.MouseLeave += delegate { ShowPace(false); };
            clock.Tick += delegate { UpdateClock(DateTimeOffset.UtcNow); };
            Root.IsVisibleChanged += delegate { SetBusy(busy); UpdateTimer(); };
        }

        internal void Suspend(bool value)
        {
            suspended=value;
            if(liquid!=null)liquid.Suspend(value);
            SetBusy(busy);
            UpdateTimer();
        }

        public T Find<T>(string name) where T : FrameworkElement { return (T)Root.FindName(name); }
        private TextBlock Label(string name) { return Find<TextBlock>(name); }
        public void SetBallAnimation(bool enabled)
        {
            motionEnabled=enabled;
            if(liquid!=null)liquid.SetAnimation(enabled);
        }
        private void CreateFallback()
        {
            liquid=new LiquidOrb();
            liquid.DialChanged = UpdateRingVisibility;
            liquid.SetTheme(theme);
            liquid.Suspend(suspended);
            liquid.SetAnimation(motionEnabled);
            Find<Grid>("BallScene").Children.Add(liquid);
            ball.MouseMove+=delegate(object sender,System.Windows.Input.MouseEventArgs e){
                liquid.SetPointer(e.GetPosition(ball));
            };
            ball.MouseLeave+=delegate{liquid.SetPointer(null);};
        }
        internal void SetTheme(OrbTheme value)
        {
            theme=value;
            if(liquid!=null)liquid.SetTheme(value);
            UpdateRingVisibility();
        }
        private void UpdateRingVisibility()
        {
            // The material includes both markers. Only the software water face needs the WPF ring.
            bool ownDial = liquid != null ? liquid.DrawsDial : !theme.LiquidDial;
            ((Canvas)ring.Parent).Visibility=ownDial ? Visibility.Hidden : Visibility.Visible;
        }

        public static double WidthFor(WidgetMode layout)
        {
            return layout == WidgetMode.Ball ? OrbArt.CanvasSize : 280 + 30;
        }
        public static WidgetMode Next(WidgetMode layout)
        {
            return layout == WidgetMode.Card ? WidgetMode.Ball : WidgetMode.Card;
        }
        public void SetMode(WidgetMode layout)
        {
            mode = layout;
            bool sphere = layout == WidgetMode.Ball;
            if(sphere && liquid==null)CreateFallback();
            Root.Width = WidthFor(layout);
            ball.Visibility = sphere ? Visibility.Visible : Visibility.Collapsed;
            Find<Border>("CardShadow").Visibility = Find<Border>("Card").Visibility =
                sphere ? Visibility.Collapsed : Visibility.Visible;
            SetBusy(busy);
            UpdateTimer();
        }

        // Twelve o'clock is the start of the scale. WPF screen Y increases downwards.
        private static Point OnRing(double percent)
        {
            double a = percent * Math.PI / 50.0;
            return new Point(BallCenter + RingRadius * Math.Sin(a), BallCenter - RingRadius * Math.Cos(a));
        }
        private void DrawBall(bool available, string tip)
        {
            var number = Label("BallValue");
            string value = available ? Quota.Percent(actual) : "–";
            if (number.Text != value) number.Text = value;
            liquid.SetLevel(actual, available, expected);
            TextElement.SetForeground(Find<Viewbox>("BallReadout"),
                Label("Status").Foreground == gold ? gold : TextElement.GetForeground(Root));
            ringMarker.Visibility = available ? Visibility.Visible : Visibility.Hidden;
            double arc = available ? actual : 0;
            if (drawnArc != arc)
            {
                ring.Data = CreateArc(arc);
                drawnArc = arc;
            }
            ringTip.Visibility = arc > 0 ? Visibility.Visible : Visibility.Hidden;
            Point end = OnRing(arc);
            Canvas.SetLeft(ringTip,end.X-ringTip.Width/2);
            Canvas.SetTop(ringTip,end.Y-ringTip.Height/2);
            Point p = OnRing(expected);
            Canvas.SetLeft(ringMarker, p.X - ringMarker.Width / 2);
            Canvas.SetTop(ringMarker, p.Y - ringMarker.Height / 2);
            ball.ToolTip = tip;
            AutomationProperties.SetName(ball, Description);
            AutomationProperties.SetHelpText(ball, tip);
        }

        private static Geometry CreateArc(double percent)
        {
            if (percent <= 0) return Geometry.Empty;
            if (percent >= 100)
                return new EllipseGeometry(new Point(BallCenter,BallCenter),RingRadius,RingRadius);
            var path = new StreamGeometry();
            using (var g = path.Open())
            {
                g.BeginFigure(OnRing(0),false,false);
                g.ArcTo(OnRing(percent),new Size(RingRadius,RingRadius),0,
                    percent > 50,SweepDirection.Clockwise,true,false);
            }
            path.Freeze();
            return path;
        }

        public void SetBusy(bool running)
        {
            if (busy != running)
            {
                busy = running;
                Refresh.IsEnabled = !busy;
            }
            bool animate = busy && !suspended && Root.IsVisible && mode != WidgetMode.Ball;
            if (spinning == animate) return;
            spinning = animate;
            var r = (RotateTransform)Find<Canvas>("Spinner").RenderTransform;
            if (r.IsFrozen)
            {
                r = r.Clone();
                Find<Canvas>("Spinner").RenderTransform = r;
            }
            var spin = spinning ? new DoubleAnimation(0, 360, TimeSpan.FromSeconds(1.15))
                { RepeatBehavior = RepeatBehavior.Forever } : null;
            r.BeginAnimation(RotateTransform.AngleProperty, spin);
        }

        private void MoveBar()
        {
            double length = gauge.ActualWidth;
            fill.Width = length * actual / 100.0;
            double center = length * expected / 100.0;
            Canvas.SetLeft(marker, center - marker.Width / 2);
            Canvas.SetLeft(paceHit, center - paceHit.Width / 2);
        }

        internal void ShowPace(bool show)
        {
            show = show && quota != null;
            if (hovering == show) return;
            hovering = show;
            Find<Viewbox>("PaceHint").Visibility = show ? Visibility.Visible : Visibility.Collapsed;
            Label("Title").Visibility = show ? Visibility.Collapsed : Visibility.Visible;
            Label("Caption").Text = show ? "实际" : "剩余";
            marker.RenderTransform = show ? new ScaleTransform(1.15, 1.15) : Transform.Identity;
        }

        private void UpdateTimer()
        {
            bool active = !suspended && Root.IsVisible && mode == WidgetMode.Card && quota != null;
            if (!active) ShowPace(false);
            if (clock.IsEnabled == active) return;
            clock.IsEnabled = active;
            if (active) UpdateClock(DateTimeOffset.UtcNow);
        }

        private void UpdateClock(DateTimeOffset now)
        {
            if (quota == null) return;
            if (quota.Reset <= now) { Draw(null, now, busy, null, true); return; }
            Label("Countdown").Text = Quota.Countdown(quota.Reset - now);
            expected = quota.TargetAt(now);
            string percent = expected.ToString("0.0", CultureInfo.InvariantCulture) + "%";
            Label("Expected").Text = percent;
            AutomationProperties.SetName(paceHit, "按 7 天均匀消耗，应剩 " + percent);
            MoveBar();
        }

        public void Draw(Quota q, DateTimeOffset now, bool syncing, string error, bool expired)
        {
            SetBusy(syncing);
            if (q != null && !q.Current(now)) { q = null; expired = true; }
            quota = q;
            var status = Label("Status");
            var noData = Label("NoData");
            string warning = error ?? "";
            string tip;
            marker.Visibility = q == null ? Visibility.Hidden : Visibility.Visible;
            Find<Grid>("Numbers").Visibility = q == null ? Visibility.Collapsed : Visibility.Visible;
            noData.Visibility = q == null ? Visibility.Visible : Visibility.Collapsed;
            status.Text = "";
            if (q == null)
            {
                actual = expected = 0;
                Label("Value").Text = "–";
                Label("Countdown").Text = "–";
                Label("Expected").Text = "";
                noData.Text = expired ? "等待新周期额度" : syncing ? "正在读取额度…" :
                    warning.Length > 0 ? warning : "暂无周额度数据";
                tip = noData.Text;
                Description = "Codex · " + tip;
                Refresh.ToolTip = "每 30 秒自动刷新";
                MoveBar();
            }
            else
            {
                actual = q.Remaining;
                string value = Quota.Percent(actual) + "%";
                Label("Value").Text = value;
                fill.Background = actual <= 10 ? Brushes.IndianRed : actual <= 25 ? Brushes.Orange : mint;
                DateTimeOffset local = q.Reset.ToLocalTime();
                Label("Reset").Text = "下次重置 " + local.ToString("M月d日 HH:mm:ss", CultureInfo.InvariantCulture);
                Refresh.ToolTip = "上次更新于 " + q.Observed.ToLocalTime().ToString("HH:mm:ss",CultureInfo.InvariantCulture);
                UpdateClock(now);
                Description = "Codex 周额度剩余" + value;
                tip = "剩余 " + value + " · 匀速 " + Quota.Percent(expected) + "%\n" +
                    local.ToString("M月d日 HH:mm", CultureInfo.InvariantCulture) + " 重置";
                if (warning.Length > 0 || (now - q.Observed).TotalMinutes >= 2)
                {
                    status.Text = "显示上次结果。" + (warning.Length > 0 ? warning : "额度尚未更新。");
                    tip += " · 缓存";
                }
            }
            status.Visibility = status.Text.Length == 0 ? Visibility.Collapsed : Visibility.Visible;
            status.Foreground = !syncing && warning.Length > 0 ? gold : mute;
            if (mode == WidgetMode.Ball) DrawBall(q != null, tip);
            AutomationProperties.SetName(gauge, tip);
            UpdateTimer();
        }
    }
}
