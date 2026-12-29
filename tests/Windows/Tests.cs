using System;
using System.Globalization;
using System.IO;
using System.Text;
using System.Threading;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Shapes;
using System.Windows.Threading;
using System.Windows.Interop;
using System.Runtime.InteropServices;
using CodexWeekly;
using Path = System.IO.Path;
using RectPx = System.Drawing.Rectangle;

internal static partial class Tests
{
    private static int count;
    private static void Check(bool passed, string message)
    {
        if (!passed) throw new Exception("FAIL " + message);
        Console.WriteLine("OK  " + message);
        count++;
    }
    private static bool Near(double a, double b) { return Math.Abs(a - b) < 0.000001; }
    private static string Record(DateTimeOffset now, DateTimeOffset reset, int used)
    {
        return "{\"timestamp\":\"" + now.ToString("o", CultureInfo.InvariantCulture) +
            "\",\"ordinal\":10,\"type\":\"event_msg\",\"payload\":{\"type\":\"token_count\"," +
            "\"rate_limits\":{\"limit_id\":\"codex\",\"primary\":{\"used_percent\":" + used +
            ",\"window_minutes\":10080,\"resets_at\":" + reset.ToUnixTimeSeconds() + "}}}}\n";
    }
    private static void Layout(Card card)
    {
        card.Root.Measure(new Size(Double.PositiveInfinity, Double.PositiveInfinity));
        card.Root.Arrange(new Rect(card.Root.DesiredSize));
        card.Root.UpdateLayout();
    }
    private static double MarkerRatio(Card card)
    {
        var dot = card.Find<Ellipse>("Marker");
        return (Canvas.GetLeft(dot) + dot.Width / 2) / card.Find<Grid>("Gauge").ActualWidth;
    }
    private static void CheckDocking()
    {
        var area = new RectPx(-1920, -40, 1920, 1040);
        var box = new RectPx(-960, 260, 334, 122);
        Check(DockGeometry.Nearest(box,area,1)==DockSide.None, "drag to centre releases dock");
        Check(DockGeometry.Nearest(new RectPx(-1912,210,334,122),area,1)==DockSide.Left, "left edge on secondary display");
        Check(DockGeometry.Nearest(new RectPx(-980,-38,334,122),area,1)==DockSide.Top, "top edge at negative origin");
        Check(DockGeometry.Nearest(new RectPx(-312,225,334,122),area,1)==DockSide.Right, "right edge, partial overhang");
        Check(DockGeometry.Nearest(new RectPx(-1280,876,334,122),area,1)==DockSide.Bottom, "bottom respects taskbar work area");
        var near = new RectPx(-346,350,334,122);
        Check(DockGeometry.Nearest(near,area,1) == DockSide.None &&
            DockGeometry.Nearest(near,area,1.5) == DockSide.Right, "snap radius scales with display DPI");
        Check(DockGeometry.Nearest(new RectPx(-340,-39,334,122),area,1)==DockSide.Top, "closer edge wins at corner");
        Check(DockGeometry.Place(new RectPx(-2050,970,334,122),area,DockSide.Left).Bottom == area.Bottom,
            "snap within usable bounds");
        var delay = new HideDelay();
        delay.Reset(0,0);
        Check(!delay.Due(0,false,false) && !delay.Due(600,false,false) && delay.Due(650,false,false),
            "wait for pointer to leave, then hide");
        Check(!delay.Due(700,true,false) && !delay.Due(1500,true,false) &&
            !delay.Due(1600,false,false) && !delay.Due(2100,false,false), "reentry resets countdown");
        Check(!delay.Due(2400,false,true) && !delay.Due(5000,false,true), "never hide during drag or menu");
        delay.Reset(5000,2000);
        Check(!delay.Due(5000,false,false) && !delay.Due(6400,false,false) && delay.Due(7000,false,false),
            "tray reveal has a grace period");
        foreach (DockSide side in new[] {DockSide.Left,DockSide.Right,DockSide.Top,DockSide.Bottom})
        {
            var snapped = DockGeometry.Place(box,area,side);
            var expanded = DockGeometry.Resize(snapped,new RectPx(0,0,370,240),area,side);
            Check(area.Contains(expanded) && DockGeometry.Nearest(expanded,area,1)==side &&
                DockGeometry.Resize(expanded,box,area,side) == snapped, side+" dock retained across mode changes");
        }
    }

    [DllImport("user32.dll")] private static extern int GetWindowRgn(IntPtr h, IntPtr region);
    [DllImport("gdi32.dll")] private static extern IntPtr CreateRectRgn(int left, int top, int right, int bottom);
    [DllImport("gdi32.dll")] private static extern bool DeleteObject(IntPtr region);
    [DllImport("gdi32.dll")] private static extern bool PtInRegion(IntPtr region, int x, int y);

    private static void Pump(int ms)
    {
        var frame = new DispatcherFrame();
        var timer = new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(ms) };
        timer.Tick += delegate { timer.Stop(); frame.Continue=false; };
        timer.Start();
        Dispatcher.PushFrame(frame);
    }
    private static byte[] Pixels(FrameworkElement scene)
    {
        var bmp = new System.Windows.Media.Imaging.RenderTargetBitmap(82,82,96,96,System.Windows.Media.PixelFormats.Pbgra32);
        bmp.Render(scene);
        var data = new byte[82*82*4];
        bmp.CopyPixels(data,82*4,0);
        return data;
    }
    private static byte[] LiquidPixels(OrbArt art,double t,double amount,double entry,byte[] pixels=null)
    {
        var m=new OrbMotion{Phase=t-entry};
        m.Pointer(true,.55,-.3);
        m.Phase=t; m.X=.55; m.Y=-.3; m.Tilt=1.6; m.Hover=1;
        art.RenderFace(m,amount);
        if(pixels==null)pixels=new byte[82*82*4];
        for(int row=0;row<82;row++)
            Buffer.BlockCopy(art.Pixels,4*((row+15)*112+15),pixels,row*82*4,82*4);
        return pixels;
    }
    private static void OrbEffects()
    {
        // Render successive frames with the same optics, as the desktop widget does.
        var art=new OrbArt(112);
        var start = LiquidPixels(art,0,.4,10);
        var next = LiquidPixels(art,1,.4,10);
        var sweep = LiquidPixels(art,0,.4,.525);
        int trails = 0, glass = 0;
        for(int y=0;y<82;++y) for(int x=0;x<82;++x)
        {
            int i = 4*(y*82+x)+1;
            double r = Math.Sqrt(((x-40.5)/OrbArt.Zoom)*((x-40.5)/OrbArt.Zoom)+((y-40.5)/OrbArt.Zoom)*((y-40.5)/OrbArt.Zoom));
            if (r>32 && r<35.5 && Math.Abs(next[i]-start[i])>18) ++trails;
            if (r<26 && sweep[i]-start[i]>10) ++glass;
        }
        Check(trails>35 && glass>50,"moving perimeter lights and a distinct pointer sweep");
        double darkest=255, brightest=0;
        var pixels=new byte[82*82*4];
        foreach (double level in new[] {0,.2,.4,.5,.6,.8,1})
        for (int step=0;step<12;++step)
        {
            LiquidPixels(art,.37*step,level,.095*step,pixels);
            double total=0;
            for(int y=32;y<50;++y) for(int x=21;x<61;++x)
            {
                int i=(y*82+x)*4;
                total+=.2126*pixels[i+2]+.7152*pixels[i+1]+.0722*pixels[i];
            }
            double mean=total/(40*18);
            darkest=Math.Min(darkest,mean);
            brightest=Math.Max(brightest,mean);
        }
        Console.WriteLine("Readout background luma across 84 frames: {0:F0} to {1:F0} / 255",darkest,brightest);
        Check(darkest>44 && brightest<131,"lighter blue centre with headroom for the white readout");
    }
    // Runs against this test process's own transparent, non-activating HWND only.
    private static int TestWindow()
    {
        var app = new Application { ShutdownMode = ShutdownMode.OnExplicitShutdown };
        var card = new Card();
        card.SetMode(WidgetMode.Card);
        var panel = new EdgePanel(card.Root);
        var host = new Window {
            WindowStyle = WindowStyle.None, ResizeMode = ResizeMode.NoResize,
            AllowsTransparency = true, ShowActivated = false, ShowInTaskbar = false,
            Background = System.Windows.Media.Brushes.Transparent, Opacity = 0,
            SizeToContent = SizeToContent.WidthAndHeight, Content = panel.Surface,
            Left = SystemParameters.WorkArea.Left + 28, Top = SystemParameters.WorkArea.Top + 64
        };
        var region = CreateRectRgn(0,0,0,0);
        try
        {
            host.Show();
            Pump(100);
            var hwnd = new WindowInteropHelper(host).Handle;
            LiquidOrb liquid = null;
            Console.WriteLine("Windows motion effects enabled = " + SystemParameters.ClientAreaAnimation);
            Check(!WindowFrame.Bounds(host).IsEmpty && hwnd != IntPtr.Zero, "WPF window created without activation");
            foreach (var layout in new[] {WidgetMode.Ball, WidgetMode.Card})
            {
                card.SetMode(layout);
                var sample = DateTimeOffset.UtcNow;
                card.Draw(new Quota(60, sample.AddHours(70), sample, false), sample, false, null, false);
                host.UpdateLayout();
                Pump(80);
                var starting = WindowFrame.Bounds(host);
                card.SetBusy(true);
                Check(card.Find<Canvas>("Spinner").RenderTransform.HasAnimatedProperties==(layout!=WidgetMode.Ball),
                    "only visible panels animate a sync "+layout);
                card.Suspend(true);
                Check(!card.Find<Canvas>("Spinner").RenderTransform.HasAnimatedProperties,"stop spinner on tuck "+layout);
                card.Suspend(false);
                card.SetBusy(false);
                Check(Math.Abs(starting.Width-Card.WidthFor(layout)*WindowFrame.Scale(host)) <= 1,
                    layout+" native width after switching modes");
                if (layout == WidgetMode.Ball)
                {
                    liquid = (LiquidOrb)card.Find<Grid>("BallScene").Children[0];
                    Check(starting.Width == starting.Height &&
                        card.Root.InputHitTest(new Point(51,51)) != null &&
                        card.Root.InputHitTest(new Point(4,4)) == null,
                        "round hit area accepts centre clicks and leaves outer corners clear");
                    Check(liquid.Running, "app motion enabled independent of Windows window transition settings");
                    var a = Pixels(liquid);
                    var point = card.Find<Ellipse>("RingMarker");
                    var digits = card.Find<TextBlock>("BallValue");
                    var digitOrigin = digits.TranslatePoint(new Point(),card.Root);
                    double markerX = Canvas.GetLeft(point), markerY = Canvas.GetTop(point);
                    liquid.SetPointer(new Point(60,20));
                    Pump(410);
                    var b = Pixels(liquid);
                    liquid.SetPointer(null);
                    int differences = 0;
                    for (int i=0;i<a.Length;i+=4) if (Math.Abs(a[i+1]-b[i+1]) > 4) differences++;
                    Check(differences>30,
                        "rendered liquid displacement and lighting ("+differences+" pixels)");
                    Check(Near(markerX,Canvas.GetLeft(point)) && Near(markerY,Canvas.GetTop(point)),
                        "ring marker unaffected by live wave animation");
                    Check(digits.Text=="40" && (digits.TranslatePoint(new Point(),card.Root)-digitOrigin).Length<.01,
                        "readout stays still through the pointer sweep");
                    card.SetBallAnimation(false);
                    Pump(120);
                    Check(!liquid.Running,"stop motion from the widget menu");
                    card.SetBallAnimation(true);
                    Pump(120);
                    Check(liquid.Running,"resume motion from the widget menu");
                    card.Draw(null,sample,false,"offline",false);
                    Check(!liquid.Running,"no moving liquid for unknown quota");
                    card.Draw(new Quota(60, sample.AddHours(70), sample, false), sample, false, null, false);
                }
                else Check(liquid==null || !liquid.Running, "stop liquid frames outside ball mode");
                var area = System.Windows.Forms.Screen.FromRectangle(starting).WorkingArea;
                foreach (DockSide side in new[] {DockSide.Left,DockSide.Top,DockSide.Right,DockSide.Bottom})
                {
                    var target = DockGeometry.Place(starting,area,side);
                    WindowFrame.Position(host,target);
                    Pump(50);
                    var actual = WindowFrame.Bounds(host);
                    Check(actual == target, layout + " " + side + " snap on Windows");
                    panel.Tuck(side, true);
                    Pump(330);
                    if (layout == WidgetMode.Ball) Check(!liquid.Running, "pause animation when hidden at "+side);
                    Check(panel.Tucked && card.Root.Visibility == Visibility.Hidden &&
                        WindowFrame.Bounds(host) == actual, "hide panel while retaining " + side + " anchor");
                    bool vertical = side == DockSide.Left || side == DockSide.Right;
                    int x = side == DockSide.Left ? 1 : side == DockSide.Right ? actual.Width - 2 : actual.Width/2;
                    int y = side == DockSide.Top ? 1 : side == DockSide.Bottom ? actual.Height - 2 : actual.Height/2;
                    int away = (int)Math.Round(WindowFrame.Scale(host)*15);
                    Check(GetWindowRgn(hwnd,region) > 1 && PtInRegion(region,x,y) &&
                        !PtInRegion(region, actual.Width/2,actual.Height/2) &&
                        !PtInRegion(region,vertical ? (side == DockSide.Left ? away : actual.Width - away) : x,
                            vertical ? y : (side == DockSide.Top ? away : actual.Height - away)),
                        side + " handle is interactive and former panel area is click-through");
                    panel.Expand(true);
                    Pump(270);
                    if (layout == WidgetMode.Ball)
                        Check(liquid.Running, "restore animation after "+side+" reveal");
                    Check(!panel.Tucked && card.Root.IsHitTestVisible && card.Root.Visibility == Visibility.Visible &&
                        (GetWindowRgn(hwnd,region) == 0 || PtInRegion(region,actual.Width/2,actual.Height/2)),
                        side + " expands and restores input region");
                }
            }
            panel.Tuck(DockSide.Right,true);
            Pump(40);
            panel.Expand(true);
            Pump(290);
            Check(!panel.Tucked && card.Root.IsVisible && card.Root.IsHitTestVisible,
                "quick hover during hide cancels pending collapse");
        }
        finally
        {
            DeleteObject(region);
            host.Close();
            app.Shutdown();
        }
        Console.WriteLine("{0} desktop checks passed",count);
        return 0;
    }
    private static int MeasureRefresh()
    {
        var clock = System.Diagnostics.Stopwatch.StartNew();
        var dispatcher = Dispatcher.CurrentDispatcher;
        var limit = new DispatcherTimer { Interval = TimeSpan.FromSeconds(56) };
        int started = 0, completed = 0, successful = 0;
        double previous = -1, gap = 0;
        bool active = false;
        using (var watcher = new UsageMonitor((q, now, busy, error, expired) => {
            if (busy == active) return;
            active = busy;
            if (busy)
            {
                double seconds = clock.Elapsed.TotalSeconds;
                if (previous >= 0) gap = seconds - previous;
                previous = seconds;
                started++;
                Console.WriteLine("Request {0} started at +{1:F3}s", started, seconds);
            }
            else
            {
                completed++;
                if (error == null && q != null) successful++;
                Console.WriteLine("Request {0} finished at +{1:F3}s, response OK = {2}, remaining = {3}",
                    completed, clock.Elapsed.TotalSeconds, error == null, q == null ? "unknown" : q.Remaining + "%");
                if (completed >= 2) dispatcher.BeginInvokeShutdown(DispatcherPriority.Background);
            }
        }))
        {
            limit.Tick += delegate { dispatcher.BeginInvokeShutdown(DispatcherPriority.Background); };
            limit.Start();
            dispatcher.BeginInvoke(new Action(delegate { watcher.Start(); watcher.Sync(); }));
            Dispatcher.Run();
            limit.Stop();
        }
        Console.WriteLine("Interval {0:F3}s",gap);
        Check(started == 2 && completed == 2 && gap >= 29 && gap < 33, "30-second automatic refresh; no concurrent request");
        Check(successful == 2, "two successful Codex lookups");
        return 0;
    }
    [STAThread]
    public static int Main(string[] args)
    {
        try
        {
            if (args.Length > 0 && args[0] == "--edges") return TestWindow();
            if (args.Length > 0 && args[0] == "--ball") return TestBallWindow();
            if (args.Length > 0 && args[0] == "--interval") return MeasureRefresh();
            if (args.Length > 0 && args[0] == "--live")
            {
                var client = new CodexClient();
                Quota live = client.Fetch(CancellationToken.None);
                Check(live != null, "Codex CLI response with weekly quota");
                Console.WriteLine("Remaining {0}%   target {1}%   reset {2:o}", live.Remaining,
                    Quota.Percent(live.TargetAt(DateTimeOffset.UtcNow)), live.Reset.ToLocalTime());
                return 0;
            }
            DateTimeOffset now = new DateTimeOffset(2026, 2, 10, 6, 0, 0, TimeSpan.Zero);
            Check(UsageMonitor.RefreshInterval == TimeSpan.FromSeconds(30), "automatic sync interval");
            CheckDocking();
            CheckMenu();
            CheckSlides();
            CheckOrbSizing();
            CheckSettings();
            CheckQuotaFixtures();
            CheckFrameReuse();
            CheckMaterials();
            var reset = now.AddHours(84);
            var q = new Quota(30, reset, now, false);
            Check(q.Remaining == 70 && q.TargetAt(now) == 50, "half-week, independent remaining amount");
            Check(Near(q.TargetAt(now.AddMinutes(1)), 50 - 100.0/10080), "minute rate");
            Check(Near(q.TargetAt(now.AddHours(1)), 50 - 100.0/168), "hourly rate");
            Check(q.TargetAt(reset.AddDays(-8)) == 100 && q.TargetAt(reset.AddSeconds(1)) == 0, "time bounds");
            Check(q.TargetAt(now.ToOffset(TimeSpan.FromHours(8))) == 50, "time zone invariant");
            Check(!q.Current(reset) && !q.Current(reset.AddHours(1)), "no expired snapshot at reset");
            Check(new Quota(120,reset,now,false).Remaining == 0 && new Quota(-1,reset,now,false).Remaining == 100, "usage bounds");
            var week = "{\"usedPercent\":35.5,\"windowDurationMins\":10080,\"resetsAt\":" + reset.ToUnixTimeSeconds() + "}";
            var five = week.Replace("10080,", "300,");
            string primary = "{\"rateLimits\":{\"limitId\":\"codex\",\"primary\":" + week + ",\"secondary\":null}}";
            string multi = "{\"rateLimitsByLimitId\":{\"codex\":{\"primary\":" + five + ",\"secondary\":" + week +
                "}},\"rateLimits\":{\"primary\":" + week.Replace("35.5", "11") + "}}";
            Check(Json.FromApi(Json.Parse(primary),now).Remaining == 64.5, "primary week, fractional usage");
            Check(Json.FromApi(Json.Parse(multi),now).Remaining == 64.5, "prefer codex bucket, secondary week");
            Check(Json.FromApi(Json.Parse(primary.Replace(week,five)),now) == null, "ignore short window");
            Check(Json.FromApi(Json.Parse(primary.Replace("\"codex\"","\"other\"")),now) == null, "ignore unrelated quota");
            Check(Json.FromApi(Json.Parse(primary.Replace("35.5","null")),now) == null, "null is not 100% remaining");
            Check(Json.FromApi(Json.Parse(primary.Replace("resetsAt","other")),now) == null, "missing reset time");
            Check(Json.FromApi(Json.Parse(primary),reset) == null, "ignore expired API response");
            Check(Json.FromEvent("{\"timestamp\":",now) == null, "partial JSON");
            Check(Json.FromEvent(Record(now, reset, 30).Replace("token_count","message"),now) == null, "skip non-usage records");
            var dir = Path.Combine(args[0], "fixtures", Guid.NewGuid().ToString("N"));
            var folder = Path.Combine(dir, "sessions", "2026", "02", "10");
            Directory.CreateDirectory(folder);
            string a = Path.Combine(folder, "first.jsonl"), b = Path.Combine(folder, "second.jsonl");
            try
            {
                var encoding = new UTF8Encoding(false);
                File.WriteAllText(a, Record(now.AddMinutes(-15), reset, 10), encoding);
                File.WriteAllText(b, new string('x', 600000) + "\n" + Record(now.AddMinutes(-1), reset, 20) + "{\"t", encoding);
                File.SetLastWriteTimeUtc(a, now.UtcDateTime);
                File.SetLastWriteTimeUtc(b, now.UtcDateTime.AddHours(-1));
                var logs = new Sessions(dir);
                var first = logs.Latest(now, DateTimeOffset.MinValue);
                Check(first != null && first.Remaining == 80 && first.Local, "latest event timestamp wins over newer file time");
                Check(logs.Latest(now, first.Observed) == null, "no change in logs");
                File.AppendAllText(b, "\n" + Record(now, reset, 40), encoding);
                File.SetLastWriteTimeUtc(b, now.UtcDateTime.AddHours(-1));
                Check(logs.Latest(now, first.Observed).Remaining == 60, "detect growth even with unchanged file time");
                File.WriteAllText(b, Record(now,reset,48)+new string('x',16320),encoding);
                Check(logs.Latest(now,DateTimeOffset.MinValue).Remaining==52,
                    "read event split across 16 KiB pages");
                File.WriteAllText(b, Record(now,reset,55)+new string('x',80000)+"\n{}",encoding);
                Check(logs.Latest(now,DateTimeOffset.MinValue).Remaining==45,
                    "skip unrelated long records without decoding");
            }
            finally { File.Delete(a); File.Delete(b); }
            TestRaster();
            var app = new Application();
            OrbEffects();
            var card = new Card();
            card.SetMode(WidgetMode.Card);
            card.Draw(q, now, true, null, false);
            Layout(card);
            var gauge = card.Find<Grid>("Gauge");
            var caption = card.Find<TextBlock>("Caption");
            var expected = card.Find<TextBlock>("Expected");
            Check(card.Find<TextBlock>("Title").Text == "Codex 周额度" &&
                card.Find<TextBlock>("Value").Text == "70%" && caption.Text == "剩余", "single classic card header");
            Check(card.Find<Border>("Card").ActualWidth == 280 && card.Root.ActualHeight < 155 &&
                card.Find<Border>("Fill").Height == 5 && card.Find<Ellipse>("Marker").Width == 11,
                "classic card width, bar and gold marker");
            Check(Near(MarkerRatio(card),.5) && Near(card.Find<Border>("Fill").ActualWidth,gauge.ActualWidth*.7),
                "gold dot at half-week and bar at 70 percent");
            Check(card.Find<TextBlock>("Countdown").Text == "3天 12:00:00" &&
                card.Find<TextBlock>("Reset").Text == "下次重置 "+reset.ToLocalTime().ToString("M月d日 HH:mm:ss", CultureInfo.InvariantCulture),
                "local reset time and countdown to the second");
            Check(Quota.Countdown(TimeSpan.FromMilliseconds(100)) == "00:00:01" &&
                Quota.Countdown(TimeSpan.Zero) == "等待更新", "last partial second and expiry");
            card.Draw(new Quota(90,reset,now,false),now,false,null,false);
            Layout(card);
            Check(Near(MarkerRatio(card),.5) && expected.Text == "50.0%" &&
                card.Find<Viewbox>("PaceHint").Visibility == Visibility.Collapsed, "hide reference text until hover");
            card.ShowPace(true);
            Check(caption.Text == "实际" && card.Find<Viewbox>("PaceHint").Visibility == Visibility.Visible,
                "instant pace feedback");
            card.ShowPace(false);
            Check(caption.Text == "剩余" && card.Find<TextBlock>("Status").Text == "", "restore the clean header");
            card.Draw(new Quota(59,now.AddMinutes(3850),now,false),now,false,null,false);
            Layout(card);
            Check(expected.Text == "38.2%" && Near(MarkerRatio(card),3850.0/10080), "pace follows time");
            card.Draw(new Quota(0,now.AddDays(7),now,false),now,false,null,false);
            Layout(card);
            Check(Near(MarkerRatio(card),1) && card.Find<TextBlock>("Value").Text=="100%", "full week");
            card.Draw(new Quota(0,now.AddSeconds(1),now,false),now,false,null,false);
            Layout(card);
            Check(MarkerRatio(card) < .001, "marker reaches start of track");
            card.Draw(q,reset,false,null,false);
            Layout(card);
            Check(card.Find<Ellipse>("Marker").Visibility == Visibility.Hidden && card.Find<Border>("Fill").Width == 0,
                "clear bar and dot on rollover");
            card.Draw(null,now,false,"offline",false);
            Check(card.Find<TextBlock>("Value").Text == "–" && card.Refresh.IsEnabled, "empty view and retry");
            Check(Enum.GetValues(typeof(WidgetMode)).Length==2 && Card.Next(WidgetMode.Card)==WidgetMode.Ball &&
                Card.Next(WidgetMode.Ball)==WidgetMode.Card, "only card and ball modes");
            card.SetMode(WidgetMode.Ball);
            card.Draw(new Quota(75, reset, now, false),now,false,null,false);
            Layout(card);
            var ball = card.Find<Grid>("Ball");
            var liquid = (LiquidOrb)card.Find<Grid>("BallScene").Children[0];
            Check(Near(NeonFace.LevelY(0),62.5) && Near(NeonFace.LevelY(0.5),36) &&
                Near(NeonFace.LevelY(1),9.5),"water level follows remaining percentage");
            Check(!liquid.Running,"offscreen graphic does not request frames");
            var dot = card.Find<Ellipse>("RingMarker");
            var tip = card.Find<Ellipse>("RingTip");
            Check(dot.Stroke==null && Near(Canvas.GetLeft(tip)+tip.Width/2,74.5) && Near(Canvas.GetTop(tip)+tip.Height/2,41),
                "outline-free marker and clockwise white tip in fallback");
            var ring = card.Find<System.Windows.Shapes.Path>("Ring");
            Check(Near(ring.StrokeThickness,OrbArt.RingWidth) &&
                Near(card.Find<Ellipse>("RingTrack").StrokeThickness,OrbArt.TrackWidth),
                "WPF fallback uses the themed ring widths");
            foreach (var theme in OrbThemes.All)
            {
                card.SetTheme(theme);
                Check(((Canvas)ring.Parent).Visibility == (theme.LiquidDial ? Visibility.Visible : Visibility.Hidden),
                    theme.Id + " fallback draws one quota ring");
                Check(!liquid.Running, theme.Id + " offscreen fallback stays idle");
            }
            card.SetTheme(OrbThemes.Default);
            var value = card.Find<TextBlock>("BallValue");
            var readout = card.Find<Viewbox>("BallReadout");
            var mid = readout.TranslatePoint(new Point(readout.ActualWidth/2,readout.ActualHeight/2),ball);
            Check(card.Root.FindName("BallBrand") == null && Math.Abs(mid.X-41)<0.6 &&
                Math.Abs(mid.Y-40)<0.6 && Near(value.FontSize,28*1.09) && value.FontWeight == FontWeights.SemiBold,
                "ball percentage is centered, semibold and nine percent larger");
            Check(Near(ball.ActualWidth,82) && Near(ball.ActualHeight,82) &&
                card.Find<Border>("Card").Visibility == Visibility.Collapsed &&
                Near(card.Root.ActualWidth,112) && Near(card.Root.ActualHeight,112),"ball diameter and shadow padding");
            string ballTip = "剩余 25% · 匀速 50%\n" + reset.ToLocalTime().ToString("M月d日 HH:mm",CultureInfo.InvariantCulture) + " 重置";
            Check(value.Text == "25" && ball.ToolTip.ToString() == ballTip,"short two-line ball tooltip");
            var originalArc = ring.Data;
            card.Draw(new Quota(75,reset,now,true),now,true,null,false);
            Check(Object.ReferenceEquals(originalArc,ring.Data), "no ring rebuild when quota is unchanged");
            var spinner = card.Find<Canvas>("Spinner");
            Check(!spinner.RenderTransform.HasAnimatedProperties && !card.Refresh.IsEnabled,
                "no hidden refresh animation in ball mode");
            card.SetMode(WidgetMode.Card);
            Check(!spinner.RenderTransform.HasAnimatedProperties,"no spinner in an offscreen panel");
            card.SetMode(WidgetMode.Ball);
            Check(!spinner.RenderTransform.HasAnimatedProperties,"stop busy spinner when returning to ball mode");
            Check(ball.ToolTip.ToString()==ballTip,"no noise from local data or active refresh");
            card.Draw(new Quota(75,reset,now,true),now,false,"offline",false);
            Check(ball.ToolTip.ToString()==ballTip+" · 缓存","a single short stale-data indicator");
            card.Draw(new Quota(75,reset,now,false),now,false,null,false);
            Check(ball.ToolTip.ToString()==ballTip,"fresh lookup clears stale-data indicator");
            Check(Near(ring.Data.Bounds.Left,41) && Near(ring.Data.Bounds.Bottom,41) &&
                Near(ring.Data.Bounds.Right,74.5) && Near(ring.Data.Bounds.Top,7.5),
                "quarter filled clockwise from twelve to three");
            Check(Near(Canvas.GetLeft(dot)+dot.Width/2,41) && Near(Canvas.GetTop(dot)+dot.Height/2,74.5),
                "half week marker at six");
            card.Draw(new Quota(12.5,reset,now,false),now,false,null,false);
            Layout(card);
            Check(value.Text == "87.5" && Near(Canvas.GetTop(dot)+dot.Height/2,74.5) &&
                ring.Data.Bounds.Width > 58,"amount changes without shifting marker");
            card.Draw(new Quota(0,now.AddDays(7),now,false),now,false,null,false);
            Check(value.Text == "100" && ring.Data is System.Windows.Media.EllipseGeometry &&
                Near(Canvas.GetTop(dot)+dot.Height/2,7.5), "full circle at 100%");
            card.Draw(new Quota(100,now.AddHours(42),now,false),now,false,null,false);
            Check(value.Text == "0" && tip.Visibility == Visibility.Hidden && ring.Data.IsEmpty() &&
                Near(Canvas.GetLeft(dot)+dot.Width/2,74.5),"empty ring and independent marker at three");
            card.Draw(q,reset,false,null,false);
            Check(value.Text == "–" && dot.Visibility == Visibility.Hidden && ring.Data.IsEmpty(),
                "expired week clears all ball values");
            card.SetMode(WidgetMode.Card);
            card.Draw(q,now,false,null,false);
            Layout(card);
            Check(caption.Text == "剩余" && card.Find<TextBlock>("Title").Text == "Codex 周额度",
                "restore the classic header");
            Check(card.SwitchMode.ToolTip.ToString().Contains("悬浮球模式"), "card offers ball mode");
            Check(ball.Visibility == Visibility.Collapsed && Near(MarkerRatio(card),0.5) &&
                card.Root.ActualWidth==Card.WidthFor(WidgetMode.Card),"restore card layout after ball");
            Console.WriteLine("{0} tests passed", count);
            return 0;
        }
        catch (Exception ex)
        {
            Console.Error.WriteLine(ex.Message);
            Console.Error.WriteLine(ex.StackTrace);
            return 1;
        }
    }
}

