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

namespace CodexWeekly
{
    // Values 0 and 1 retain the layout settings written by earlier versions.
    internal enum WidgetMode { Card = 0, Floating = 1, Ball = 2 }

    internal sealed class Card
    {
        public readonly Grid Root;
        public readonly Button Pin, Refresh, Exit, SwitchMode;
        private const double BallCenter = OrbArt.Radius, RingRadius = OrbArt.RingRadius;
        private readonly Grid ball;
        private LiquidOrb liquid;
        private bool motionEnabled = true;
        private OrbTheme theme;
        private readonly Path ring;
        private readonly Ellipse ringMarker, ringTip, barTip;
        private readonly Grid gauge;
        private readonly Border fill;
        private readonly Ellipse marker;
        private readonly TextBlock markerValue;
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
            Pin = Find<Button>("Pin");
            SwitchMode = Find<Button>("SwitchMode");
            Refresh = Find<Button>("Refresh");
            Exit = Find<Button>("Exit");
            gauge = Find<Grid>("Gauge");
            fill = Find<Border>("Fill");
            marker = Find<Ellipse>("Marker");
            markerValue = Label("Expected");
            ball = Find<Grid>("Ball");
            ring = Find<Path>("Ring");
            ringMarker = Find<Ellipse>("RingMarker");
            ringTip = Find<Ellipse>("RingTip");
            barTip = Find<Ellipse>("BarTip");
            mint = (Brush)Root.Resources["Mint"];
            gold = (Brush)Root.Resources["Gold"];
            mute = (Brush)Root.Resources["Mute"];
            gauge.SizeChanged += delegate { MoveBar(); };
            markerValue.SizeChanged += delegate { MoveBar(); };
            Root.IsVisibleChanged += delegate { SetBusy(busy); };
        }

        internal void Suspend(bool value)
        {
            suspended=value;
            if(liquid!=null)liquid.Suspend(value);
            SetBusy(busy);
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
            // The layered themes draw their own dial; the WPF readout remains on top.
            ((Canvas)ring.Parent).Visibility=value==OrbTheme.Neon ? Visibility.Visible : Visibility.Hidden;
        }

        public void SetPinned(bool pinned)
        {
            Pin.Foreground = pinned ? mint : mute;
            Find<Path>("PinGlyph").Fill = pinned ? mint : Brushes.Transparent;
            Pin.ToolTip = pinned ? "取消置顶" : "保持置顶";
        }

        public static double WidthFor(WidgetMode layout)
        {
            return layout == WidgetMode.Ball ? 2 * BallCenter + 30 : layout == WidgetMode.Floating ? 334 : 370;
        }
        public static WidgetMode Next(WidgetMode layout)
        {
            return layout == WidgetMode.Card ? WidgetMode.Floating :
                layout == WidgetMode.Floating ? WidgetMode.Ball : WidgetMode.Card;
        }
        public void SetMode(WidgetMode layout)
        {
            mode = layout;
            SetBusy(busy);
            bool enabled = layout == WidgetMode.Floating;
            bool sphere = layout == WidgetMode.Ball;
            if(sphere && liquid==null) CreateFallback();
            Root.Width = WidthFor(layout);
            ball.Visibility = sphere ? Visibility.Visible : Visibility.Collapsed;
            Find<Border>("CardShadow").Visibility = Find<Border>("Card").Visibility =
                sphere ? Visibility.Collapsed : Visibility.Visible;
            Find<Border>("Card").Padding = enabled ? new Thickness(15, 9, 15, 9) : new Thickness(19, 14, 19, 14);
            foreach (Button button in Find<StackPanel>("Actions").Children)
                button.Width = enabled ? 26 : 30;
            Find<Rectangle>("WindowIcon").Visibility = Find<Rectangle>("FloatIcon").Visibility =
                enabled ? Visibility.Collapsed : Visibility.Visible;
            Find<Canvas>("BallIcon").Visibility = enabled ? Visibility.Visible : Visibility.Collapsed;
            string modeHint = enabled ? "切换到悬浮球模式" : "切换到悬浮窗模式";
            SwitchMode.ToolTip = modeHint;
            AutomationProperties.SetName(SwitchMode, modeHint);
            Find<Grid>("Numbers").Visibility = enabled ? Visibility.Collapsed : Visibility.Visible;
            Find<Border>("Footer").Visibility = enabled ? Visibility.Collapsed : Visibility.Visible;
            gauge.Margin = new Thickness(0, enabled ? 5 : 3, 0, 0);
            Label("Title").Text = enabled ? "周额度剩余" : "周额度";
            Label("CompactValue").Visibility = enabled ? Visibility.Visible : Visibility.Collapsed;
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
            barTip.Visibility = actual > 0 ? Visibility.Visible : Visibility.Hidden;
            Canvas.SetLeft(barTip,fill.Width-barTip.Width/2);
            // The marker is anchored to time alone, including at 0% and 100%.
            double center = length * expected / 100.0;
            Canvas.SetLeft(marker, center - marker.Width / 2);
            double width = markerValue.ActualWidth;
            Canvas.SetLeft(markerValue, Math.Max(0, Math.Min(length - width, center - width / 2)));
        }

        public void Draw(Quota q, DateTimeOffset now, bool syncing, string error, bool expired)
        {
            SetBusy(syncing);
            if (q != null && !q.Current(now)) { q = null; expired = true; }
            var status = Label("Status");
            var noData = Label("NoData");
            var reset = Label("Reset");
            string warning = error ?? "";
            string tip;
            markerValue.Visibility = marker.Visibility = q == null ? Visibility.Hidden : Visibility.Visible;
            noData.Visibility = q == null && mode == WidgetMode.Floating ? Visibility.Visible : Visibility.Hidden;
            if (q == null)
            {
                actual = expected = 0;
                Label("CompactValue").Text = "–%";
                Label("Value").Text = "–";
                Label("Countdown").Text = "–";
                markerValue.Text = "";
                reset.Text = expired ? "等待新周期额度" : syncing ? "正在读取周额度" : "暂无周额度数据";
                noData.Text = reset.Text;
                status.Text = syncing ? "" : "未同步";
                tip = reset.Text;
                Description = "Codex · " + reset.Text;
            }
            else
            {
                actual = q.Remaining;
                expected = q.TargetAt(now);
                string value = Quota.Percent(actual);
                string target = Quota.Percent(expected) + "%";
                Label("CompactValue").Text = value + "%";
                Label("Value").Text = value;
                Label("Countdown").Text = Quota.Countdown(q.Reset - now);
                markerValue.Text = target;
                reset.Text = q.Reset.ToLocalTime().ToString("M月d日 HH:mm", CultureInfo.InvariantCulture) + " 重置";
                Description = "Codex 周额度剩余" + value + "%";
                tip = "剩余 " + value + "% · 匀速 " + target + "\n" + reset.Text;
                bool cached = warning.Length > 0 || (now - q.Observed).TotalMinutes >= 2;
                status.Text = cached ? "缓存 " + q.Observed.ToLocalTime().ToString("HH:mm",
                    CultureInfo.InvariantCulture) : "";
                if (cached) tip += " · 缓存";
            }
            MoveBar();
            status.Foreground = !syncing && warning.Length > 0 ? gold : mute;
            if (mode == WidgetMode.Ball) DrawBall(q != null, tip);
            status.ToolTip = warning.Length > 0 ? warning : tip;
            gauge.ToolTip = reset.ToolTip = Label("Title").ToolTip = Label("CompactValue").ToolTip = tip;
            ToolTipService.SetInitialShowDelay(gauge, 420);
            AutomationProperties.SetName(gauge, tip);
        }
    }
}
