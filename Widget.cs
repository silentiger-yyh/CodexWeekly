using System;
using System.Drawing;
using System.Globalization;
using System.IO;
using System.Reflection;
using System.Threading;
using System.Windows.Threading;
using Microsoft.Win32;
using Forms = System.Windows.Forms;

[assembly: AssemblyTitle("Codex 周额度")]
[assembly: AssemblyDescription("Codex 每周额度与匀速参考点")]
[assembly: AssemblyProduct("Codex Weekly")]
[assembly: AssemblyVersion("1.19.0.0")]
[assembly: System.Runtime.Versioning.TargetFramework(".NETFramework,Version=v4.8")]

namespace CodexWeekly
{
    internal interface IDesktopView
    {
        bool ShownNow { get; }
        bool Tucked { get; }
        bool Interacting { get; }
        Rectangle Box { get; }
        double Scale { get; }
        void MoveTo(Rectangle box);
        void Prepare(WidgetMode mode,double left,double top,bool pin,bool motion);
        void Pin(bool value);
        void Animate(bool value);
        void SetTheme(OrbTheme theme);
        void Tuck(DockSide side);
        void Expand(bool animate);
        void Reveal();
        void Hide();
        void Finish();
        string Draw(Quota q, DateTimeOffset now, bool busy, string error, bool expired);
    }

    // One message loop, tray icon and quota monitor across all display modes.
    // Startup in ball mode never needs to instantiate the WPF card or load XAML.
    internal sealed class Widget : IDisposable
    {
        readonly Dispatcher ui=Dispatcher.CurrentDispatcher;
        readonly HideDelay delay=new HideDelay();
        readonly System.Diagnostics.Stopwatch clock=System.Diagnostics.Stopwatch.StartNew();
        readonly DispatcherTimer edgeTimer=new DispatcherTimer{Interval=TimeSpan.FromMilliseconds(100)};
        readonly UsageMonitor monitor;
        readonly Forms.NotifyIcon tray=new Forms.NotifyIcon();
        Forms.ContextMenuStrip menu;
        readonly string settingsPath;
        IDesktopView view;
        WidgetMode mode;
        OrbTheme theme;
        bool closing, busy;
        bool pinned=true, autoHide=true, ballMotion=true;
        double left,top;
        DockSide dock;

        [STAThread]
        public static void Main(string[] args)
        {
            bool first;
            using(var signal=new EventWaitHandle(false,EventResetMode.AutoReset,
                @"Local\CodexWeekly-Show-59AF95C4-95E5-4451-9C2D-8980B9B697CE",out first))
            {
                if(!first){signal.Set();return;}
                Forms.Application.EnableVisualStyles();
                using(var app=new Widget(Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
                    "CodexWeekly","window.txt")))
                {
                    var wait=ThreadPool.RegisterWaitForSingleObject(signal,delegate { app.Post(app.Reveal); },null,Timeout.Infinite,false);
                    try
                    {
                        app.Post(delegate {
                            app.Start(Array.IndexOf(args,"--ball")>=0);
                            if(args.Length==2 && args[0]=="--notify-ready")
                                app.Post(delegate { app.NotifyReady(args[1]); });
                        });
                        Dispatcher.Run();
                    }
                    finally {wait.Unregister(null);}
                }
            }
        }

        // Only a publisher waiting for this specific launch needs a readiness signal.
        void NotifyReady(string id)
        {
            Guid token;
            EventWaitHandle ready;
            if(view.ShownNow && Guid.TryParseExact(id,"N",out token) &&
                EventWaitHandle.TryOpenExisting(@"Local\CodexWeekly-Ready-"+token.ToString("N"),out ready))
                using(ready)ready.Set();
        }

        internal Widget(string path)
        {
            settingsPath=path;
            monitor=new UsageMonitor(Render);
            edgeTimer.Tick+=delegate { CheckEdge(); };
            tray.Icon=Icon.ExtractAssociatedIcon(Assembly.GetExecutingAssembly().Location);
            tray.Text="Codex 周额度";
            tray.MouseDown+=delegate(object sender,Forms.MouseEventArgs e) {
                if(e.Button==Forms.MouseButtons.Right)EnsureMenu();
            };
            tray.MouseClick+=delegate(object sender,Forms.MouseEventArgs e) {
                if(e.Button==Forms.MouseButtons.Left) ToggleVisibility();
            };
        }

        void EnsureMenu()
        {
            if(menu!=null)return;
            menu=new Forms.ContextMenuStrip();
            Forms.ToolStripMenuItem visibilityItem, compactItem, cardItem, ballItem, motionItem, autoItem, pinItem, refreshItem;
            menu.Font=new Font("Microsoft YaHei UI",9F);
            visibilityItem=AddMenuItem("隐藏到托盘",ToggleVisibility);
            refreshItem=AddMenuItem("立即同步",Sync);
            menu.Items.Add(new Forms.ToolStripSeparator());
            cardItem=AddMenuItem("卡片模式",delegate{SetMode(WidgetMode.Card);});
            compactItem=AddMenuItem("悬浮窗模式",delegate{SetMode(WidgetMode.Floating);});
            ballItem=AddMenuItem("悬浮球模式",delegate{SetMode(WidgetMode.Ball);});
            menu.Items.Add(new Forms.ToolStripSeparator());
            var themes=new Forms.ToolStripMenuItem("悬浮球主题");
            foreach(OrbTheme option in Enum.GetValues(typeof(OrbTheme)))
            {
                var choice=option;
                var item=new Forms.ToolStripMenuItem(OrbThemes.Title(choice));
                item.Click+=delegate { Post(delegate { SelectTheme(choice); }); };
                themes.DropDownOpening+=delegate { item.Checked=theme==choice; };
                themes.DropDownItems.Add(item);
            }
            menu.Items.Add(themes);
            motionItem=AddMenuItem("悬浮球动效",delegate{
                ballMotion=!ballMotion;
                view.Animate(ballMotion);
                Save();
            });
            autoItem=AddMenuItem("贴边自动隐藏",ToggleAutoHide);
            pinItem=AddMenuItem("保持置顶",TogglePin);
            AddMenuItem("移到屏幕右上角",ResetLocation);
            AddMenuItem("退出",Quit);
            menu.Opening+=delegate {
                visibilityItem.Text=view.ShownNow && !view.Tucked ? "隐藏到托盘":"显示小窗";
                pinItem.Checked=pinned;
                compactItem.Checked=mode==WidgetMode.Floating;
                cardItem.Checked=mode==WidgetMode.Card;
                ballItem.Checked=mode==WidgetMode.Ball;
                motionItem.Checked=ballMotion;
                autoItem.Checked=autoHide;
                refreshItem.Enabled=!busy;
            };
            menu.Closed+=delegate {delay.Reset(clock.ElapsedMilliseconds,800);};
            tray.ContextMenuStrip=menu;
        }
        internal void Start(bool showBall)
        {
            Restore();
            if(showBall)mode=WidgetMode.Ball;
            view=Open(mode,left,top);
            KeepVisible();
            if(showBall)Save();
#if VERIFY
            if(Preview)return;
#endif
            tray.Visible=true;
            SystemEvents.DisplaySettingsChanged+=OnScreenChanged;
            SystemEvents.PowerModeChanged+=OnPowerChanged;
            ArmEdge(2000);
            monitor.Start();
        }
        internal void Post(Action action)
        {
            if(!closing && !ui.HasShutdownStarted)ui.BeginInvoke(new Action(delegate{if(!closing)action();}));
        }
#if VERIFY
        internal bool Preview;
        internal IDesktopView PreviewWindow {get{return view;}}
#endif
        IDesktopView Open(WidgetMode layout,double x,double y)
        {
            byte alpha=255;
#if VERIFY
            if(Preview)alpha=0;
#endif
            if(layout==WidgetMode.Ball)
            {
                var ball=new BallWindow(this,alpha);
                try
                {
                    ball.SetTheme(theme);
                    ball.Prepare(layout,x,y,pinned,ballMotion);
                    if(ball.Presented)return ball;
                }
                catch(System.ComponentModel.Win32Exception){}
                catch(EntryPointNotFoundException){}
                catch(InvalidOperationException){}
                ball.Finish();
            }
            // Keep the previous vector dial for Windows sessions without layered bitmap support.
            var panel=CreatePanel(alpha);
            panel.SetTheme(theme);
            panel.Prepare(layout,x,y,pinned,ballMotion);
            return panel;
        }
        [System.Runtime.CompilerServices.MethodImpl(System.Runtime.CompilerServices.MethodImplOptions.NoInlining)]
        IDesktopView CreatePanel(byte alpha){return new PanelWindow(this){Opacity=alpha/255.0};}

        public void Quit()
        {
            if(closing)return;
            closing=true;
            ui.BeginInvokeShutdown(DispatcherPriority.Background);
        }
        public void Dispose()
        {
            closing=true;
            edgeTimer.Stop();
            SystemEvents.DisplaySettingsChanged-=OnScreenChanged;
            SystemEvents.PowerModeChanged-=OnPowerChanged;
            monitor.Dispose();
            if(view!=null) view.Finish();
            tray.Visible=false;
            var icon=tray.Icon;
            tray.Dispose();
            if(icon!=null) icon.Dispose();
            if(menu!=null)menu.Dispose();
        }
        public void ContextMenu() { EnsureMenu(); menu.Show(Forms.Cursor.Position); }
        public void Sync() {monitor.Sync();}
        void Render(Quota q,DateTimeOffset now,bool syncing,string error,bool expired)
        {
            if(closing)return;
            busy=syncing;
            string label=view.Draw(q,now,syncing,error,expired);
            if(tray.Text!=label)tray.Text=label;
        }
        Forms.ToolStripMenuItem AddMenuItem(string name,Action execute)
        {
            var item=new Forms.ToolStripMenuItem(name);
            item.Click+=delegate {Post(execute);};
            menu.Items.Add(item);
            return item;
        }
        public void FinishedMoving()
        {
            if(closing || !view.ShownNow)return;
            var after=view.Box;
            var area=Forms.Screen.FromRectangle(after).WorkingArea;
            dock=autoHide?DockGeometry.Nearest(after,area,view.Scale):DockSide.None;
            Place(after,area);
            ArmEdge(0);
            Save();
        }
        public void TogglePin()
        {
            pinned=!pinned;
            view.Pin(pinned);
            Save();
        }
        public void NextMode()
        {
            Post(delegate {SetMode((WidgetMode)(((int)mode+1)%3));});
        }
        internal void SelectTheme(OrbTheme selected)
        {
            if(closing)return;
            theme=selected;
            if(mode!=WidgetMode.Ball){SetMode(WidgetMode.Ball);return;}
            view.SetTheme(theme);
            if(!view.ShownNow || view.Tucked)Reveal();
            Save();
        }
        internal void SetMode(WidgetMode requested)
        {
            if(closing)return;
            if(!view.ShownNow || view.Tucked) Reveal();
            if(mode==requested)return;
            edgeTimer.Stop();
            var before=view.Box;
            var area=Forms.Screen.FromRectangle(before).WorkingArea;
            double scale=view.Scale;
            bool change=(mode==WidgetMode.Ball)!=(requested==WidgetMode.Ball);
            var old=view;
            if(change)view=Open(requested,before.X/scale,before.Y/scale);
            else view.Prepare(requested,before.X/scale,before.Y/scale,pinned,ballMotion);
            mode=requested;
            monitor.Show();
            if(change)old.Finish();
            Action position=delegate {
                if(closing || !view.ShownNow || mode!=requested)return;
                var box=view.Box;
                var to=DockGeometry.Resize(before,box,area,dock);
                if(to.Location!=box.Location) view.MoveTo(to);
                ArmEdge(1100);
                Save();
            };
            position();
            ui.BeginInvoke(DispatcherPriority.ContextIdle,position);
        }
        void ToggleVisibility(){if(view.ShownNow && !view.Tucked)HideToTray();else Reveal();}
        public void HideToTray()
        {
            edgeTimer.Stop();
            view.Hide();
            view.Expand(false);
        }
        void Reveal()
        {
            if(closing || view==null)return;
            view.Reveal();
            ExpandEdge(false,2000);
            KeepVisible();
            monitor.Poll();
        }
        void ToggleAutoHide()
        {
            autoHide=!autoHide;
            ExpandEdge(false,1400);
            var bounds=view.Box;
            var area=Forms.Screen.FromRectangle(bounds).WorkingArea;
            dock=autoHide && view.ShownNow?DockGeometry.Nearest(bounds,area,view.Scale):DockSide.None;
            if(view.ShownNow)Place(bounds,area);
            ArmEdge(1400);
            Save();
        }
        void ArmEdge(int graceMs)
        {
            edgeTimer.Stop();
            delay.Reset(clock.ElapsedMilliseconds,graceMs);
            if(view.ShownNow && !closing && !view.Tucked && autoHide && dock!=DockSide.None)
                edgeTimer.Start();
        }
        void CheckEdge()
        {
            if(!view.ShownNow || closing || !autoHide || dock==DockSide.None || view.Tucked)
            {
                edgeTimer.Stop();return;
            }
            bool interacting=view.Interacting || (menu!=null && menu.Visible) || Forms.Control.MouseButtons!=Forms.MouseButtons.None;
            if(!delay.Due(clock.ElapsedMilliseconds,view.Box.Contains(Forms.Cursor.Position),interacting))return;
            edgeTimer.Stop();
            view.Tuck(dock);
        }
        public void ExpandEdge(bool animate,int graceMs)
        {
            view.Expand(animate);
            ArmEdge(graceMs);
        }
        void ResetLocation()
        {
            dock=DockSide.None;
            view.Expand(false);
            DefaultLocation();
            double scale=BallWindow.SystemScale();
            view.MoveTo(new Rectangle((int)Math.Round(left*scale),(int)Math.Round(top*scale),view.Box.Width,view.Box.Height));
            Reveal();
            Save();
        }
        void OnPowerChanged(object sender,PowerModeChangedEventArgs e)
        {
            if(e.Mode==PowerModes.Resume) Post(delegate {monitor.Poll();RecheckScreen();});
        }
        void OnScreenChanged(object sender,EventArgs e){Post(RecheckScreen);}
        void RecheckScreen()
        {
            if(closing || !view.ShownNow)return;
            ExpandEdge(false,1500);
            KeepVisible();
        }
        void DefaultLocation()
        {
            var area=Forms.Screen.PrimaryScreen.WorkingArea;
            double scale=BallWindow.SystemScale();
            double width=mode==WidgetMode.Ball?OrbArt.CanvasSize:mode==WidgetMode.Floating?334:370;
            left=Math.Max(area.Left/scale,area.Right/scale-width-5);
            top=area.Top/scale+Math.Min(54,Math.Max(0,area.Height/scale-252));
        }
        void KeepVisible()
        {
            if(closing || !view.ShownNow)return;
            var bounds=view.Box;
            if(!bounds.IsEmpty)Place(bounds,Forms.Screen.FromRectangle(bounds).WorkingArea);
        }
        void Place(Rectangle bounds,Rectangle area)
        {
            var target=DockGeometry.Place(bounds,area,dock);
            if(bounds.Location!=target.Location)view.MoveTo(target);
        }
        void Restore()
        {
            DefaultLocation();
            try
            {
                if(!File.Exists(settingsPath))return;
                var parts=File.ReadAllLines(settingsPath);
                double x,y;
                if(parts.Length<4 ||
                   !Double.TryParse(parts[0],NumberStyles.Float,CultureInfo.InvariantCulture,out x) ||
                   !Double.TryParse(parts[1],NumberStyles.Float,CultureInfo.InvariantCulture,out y) ||
                   !(Math.Abs(x)<100000 && Math.Abs(y)<100000))return;
                left=x;top=y;
                pinned=parts[2]=="1";
                mode=parts[3]=="2"?WidgetMode.Ball:parts[3]=="1"?WidgetMode.Floating:WidgetMode.Card;
                autoHide=parts.Length<5 || parts[4]=="1";
                ballMotion=parts.Length<7 || parts[6]=="1";
                theme=OrbThemes.Restore(parts.Length>=8 ? parts[7] : null);
                DockSide stored;
                if(autoHide && parts.Length>=6 && Enum.TryParse(parts[5],out stored) &&
                   Enum.IsDefined(typeof(DockSide),stored))dock=stored;
            }
            catch(IOException){}catch(UnauthorizedAccessException){}
        }
        void Save()
        {
            try
            {
                var p=view.Box;
                double scale=view.Scale;
                Directory.CreateDirectory(Path.GetDirectoryName(settingsPath));
                File.WriteAllLines(settingsPath,new[]{
                    (p.Left/scale).ToString("R",CultureInfo.InvariantCulture),(p.Top/scale).ToString("R",CultureInfo.InvariantCulture),
                    pinned?"1":"0",((int)mode).ToString(CultureInfo.InvariantCulture),
                    autoHide?"1":"0",dock.ToString(),ballMotion?"1":"0",theme.ToString()
                });
            }
            catch(IOException){}catch(UnauthorizedAccessException){}
        }
    }
}
