using System;
using System.ComponentModel;
using System.Diagnostics;
using System.Drawing;
using System.Globalization;
using System.Runtime.InteropServices;
using System.Windows.Forms;

namespace CodexWeekly
{
    // Independent of WPF. The shell still owns positioning, tray, menus and polling.
    internal sealed partial class BallWindow : Form, IDesktopView
    {
        [DllImport("user32.dll")] static extern uint GetDpiForWindow(IntPtr h);
        [DllImport("user32.dll")] static extern uint GetDpiForSystem();
        [DllImport("user32.dll")] static extern bool SystemParametersInfo(uint id,uint unused,out int value,uint flags);
        delegate void WinEventProc(IntPtr hook,uint evt,IntPtr hwnd,int obj,int child,uint thread,uint time);
        [DllImport("user32.dll")] static extern IntPtr SetWinEventHook(uint first,uint last,IntPtr module,
            WinEventProc callback,uint process,uint thread,uint flags);
        [DllImport("user32.dll")] static extern bool UnhookWinEvent(IntPtr hook);
        [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr window,IntPtr after,
            int x,int y,int width,int height,uint flags);
        [DllImport("user32.dll")] static extern IntPtr RegisterPowerSettingNotification(
            IntPtr window,ref Guid setting,uint flags);
        [DllImport("user32.dll")] static extern bool UnregisterPowerSettingNotification(IntPtr registration);
        // GUID_SESSION_DISPLAY_STATUS follows the current session, including remote desktops.
        static readonly Guid DisplayStatus=new Guid("2b84c20e-ad23-4ddf-93db-05ffbd7efca5");
        IntPtr displayRegistration;
        bool displayOff;
        const uint ForegroundEvent=3, SkipOwnProcess=2;
        readonly WinEventProc foregroundChanged;
        IntPtr foregroundHook;

        readonly Widget app;
        readonly ToolTip hint=new ToolTip{InitialDelay=400,ReshowDelay=400,AutoPopDelay=8500,ShowAlways=true};
        readonly OrbMotion motion=new OrbMotion();
        FramePacer pacer;
        OrbArt art;
        OrbTheme theme = OrbThemes.Default;
        DesktopFrame canvas;
        long stamp, interactiveUntil;
        double lastX,lastY;
        bool dirty,readoutDirty;
        int hertz=60;
        int orbSizePercent = OrbSize.Standard;
        bool pinned, moving, dragging, active, hasQuota, warning, enabled=true, closing;
        double scale=1,amount,expected;
        Point grab,origin;
        string tooltip;
        DockSide edge;
        readonly EdgeSlide slide = new EdgeSlide();
        byte opacity;
        public bool ShownNow {get{return Visible;}}
        public bool Tucked {get{return edge!=DockSide.None;}}
        public bool Interacting {get{return dragging;}}
        public Rectangle Box {get{return Bounds;}}
        public new double Scale {get{return scale;}}
        internal bool Running {get{return active;}}
#if VERIFY
        internal bool WatchingForeground {get{return foregroundHook!=IntPtr.Zero;}}
#endif
        internal int Hertz {get{return hertz;}}
        internal bool Presented {get;private set;}
        internal OrbMotion Motion {get{return motion;}}
        internal OrbArt Art {get{return art;}}
        internal event Action FramePresented;
        internal BallWindow(Widget owner, byte alpha=255)
        {
            foregroundChanged=OnForegroundChanged;
            app=owner;
            opacity=alpha;
            Text="Codex 周额度";
            ConfigureHint();
            FormBorderStyle=FormBorderStyle.None;
            StartPosition=FormStartPosition.Manual;
            AutoScaleMode=AutoScaleMode.None;
            ShowInTaskbar=false;
            MaximizeBox=MinimizeBox=false;
            SetStyle(ControlStyles.Opaque|ControlStyles.StandardDoubleClick|ControlStyles.UserPaint,true);
        }
        protected override bool ShowWithoutActivation {get{return true;}}
        protected override CreateParams CreateParams
        {
            get
            {
                var p=base.CreateParams;
                p.ExStyle|=0x80000|0x80;  // WS_EX_LAYERED, WS_EX_TOOLWINDOW
                return p;
            }
        }
        public static double SystemScale()
        {
            try {return Math.Max(1,GetDpiForSystem()/96.0);}
            catch(EntryPointNotFoundException){using(var g=Graphics.FromHwnd(IntPtr.Zero))return g.DpiX/96.0;}
        }
        protected override void OnHandleCreated(EventArgs e)
        {
            base.OnHandleCreated(e);
            if(closing)return;
            pacer=new FramePacer(Handle);
            if(opacity!=0)
            {
                Guid setting=DisplayStatus;
                displayRegistration=RegisterPowerSettingNotification(Handle,ref setting,0);
            }
            UpdatePin();
            RefreshPacing();
        }
        protected override void OnHandleDestroyed(EventArgs e)
        {
            StopWatchingForeground();
            if(displayRegistration!=IntPtr.Zero)UnregisterPowerSettingNotification(displayRegistration);
            displayRegistration=IntPtr.Zero;
            displayOff=false;
            if(pacer!=null){pacer.Dispose();pacer=null;}
            base.OnHandleDestroyed(e);
        }
        protected override void OnPaintBackground(PaintEventArgs e){}
        protected override void OnPaint(PaintEventArgs e){}
        public void Prepare(WidgetMode mode,double x,double y,bool pin,bool animate)
        {
            enabled=animate;
            scale=SystemScale();
            int side = OrbSize.Pixels(orbSizePercent, scale);
            SetBounds((int)Math.Round(x*scale),(int)Math.Round(y*scale),side,side);
            Pin(pin);
            uint dpi;
            try {dpi=GetDpiForWindow(Handle);}catch(EntryPointNotFoundException){dpi=(uint)Math.Round(96*scale);}
            RecreateSurface(dpi);
            Show();
            Present();
        }
        public void SetOrbSize(int percent)
        {
            if (orbSizePercent == percent) return;
            orbSizePercent = percent;
            if (art != null) RecreateSurface((uint)Math.Round(scale * 96));
        }
        void RecreateSurface(uint dpi)
        {
            if(closing || !IsHandleCreated)return;
            scale=Math.Max(1,Math.Min(6,dpi/96.0));
            int side = OrbSize.Pixels(orbSizePercent, scale);
            hertz=FramePacer.Hertz(Handle);
            if(art==null || art.Side!=side)
            {
                if(canvas!=null)canvas.Dispose();
                canvas=new DesktopFrame(side);
                art=OrbArt.Replace(art,side,theme);
                readoutDirty=true;
                slide.ResetSurface();
                Size=new Size(side,side);
                dirty=true;
            }
            RefreshPacing();
            Present();
        }
        public void Pin(bool value)
        {
            pinned = value;
            UpdatePin();
            if (!pinned && Visible && !Tucked)
                SetWindowPos(Handle, IntPtr.Zero, 0, 0, 0, 0, 0x0001 | 0x0002 | 0x0010 | 0x0200);
        }
        void StopWatchingForeground()
        {
            if(foregroundHook==IntPtr.Zero)return;
            UnhookWinEvent(foregroundHook);
            foregroundHook=IntPtr.Zero;
        }
        void UpdatePin()
        {
            if(closing)return;
            TopMost=pinned || Tucked;
            if(!pinned || !Visible || !IsHandleCreated){StopWatchingForeground();return;}
            // Foreground events arrive on the UI thread. No polling or frame timer.
            if(foregroundHook==IntPtr.Zero)
                foregroundHook=SetWinEventHook(ForegroundEvent,ForegroundEvent,IntPtr.Zero,
                    foregroundChanged,0,0,SkipOwnProcess);
            RaisePinned();
        }
        void OnForegroundChanged(IntPtr hook,uint evt,IntPtr hwnd,int obj,int child,uint thread,uint time)
        {
            if(hook==foregroundHook && hwnd!=IntPtr.Zero && !dragging)RaisePinned();
        }
        void RaisePinned()
        {
            if(!pinned || closing || !IsHandleCreated || !Visible)return;
            // HWND_TOPMOST, preserving size, position, input focus and owner order.
            SetWindowPos(Handle,new IntPtr(-1),0,0,0,0,0x0001|0x0002|0x0010|0x0200);
        }
        public void MoveTo(Rectangle box){Location=box.Location;}
        public void Reveal(){if(!Visible)Show();if(pinned)RaisePinned();else Activate();}
        public void Finish(){closing=true;Dispose();}
        protected override void OnFormClosing(FormClosingEventArgs e)
        {
            if(!closing && app!=null){closing=true;app.Quit();}
            base.OnFormClosing(e);
        }
        protected override void Dispose(bool disposing)
        {
            closing=true;
            if(disposing)
            {
                StopWatchingForeground();
                if(pacer!=null){pacer.Dispose();pacer=null;}
                if(canvas!=null){canvas.Dispose();canvas=null;}
                if(art!=null){art.Dispose();art=null;}
                hint.Dispose();
            }
            base.Dispose(disposing);
        }
        protected override void OnVisibleChanged(EventArgs e)
        {
            base.OnVisibleChanged(e);
            if(closing)return;
            UpdatePin();
            if(!Visible){slide.Stop();StopDrag(false);}
            RefreshPacing();
            if(Visible)Present();
        }
        public void Animate(bool value)
        {
            enabled=value;
            if(!value)motion.Reset(true);
            RefreshPacing();
            dirty=true;
            if(!Tucked)Present();
        }
        public void SetTheme(OrbTheme value)
        {
            if(theme==value)return;
            theme=value;
            if(art==null)return;
            art=OrbArt.Replace(art,art.Side,theme);
            readoutDirty=dirty=true;
            if(!Tucked)Present();
        }
        public string Draw(Quota q,DateTimeOffset now,bool busy,string error,bool expired)
        {
            if(q!=null && !q.Current(now)){q=null;expired=true;}
            bool valid=q!=null;
            double next=valid?q.Remaining:0,target=valid?q.TargetAt(now):0;
            bool problem=!busy && !String.IsNullOrEmpty(error);
            string title,tip;
            if(valid)
            {
                string value=Quota.Percent(next);
                title="Codex 周额度剩余"+value+"%";
                tip="剩余 "+value+"% · 匀速 "+Quota.Percent(target)+"%\n"+
                    q.Reset.ToLocalTime().ToString("M月d日 HH:mm",CultureInfo.InvariantCulture)+" 重置";
                if(!String.IsNullOrEmpty(error)||(now-q.Observed).TotalMinutes>=2)tip+=" · 缓存";
            }
            else
            {
                tip=expired?"等待新周期额度":busy?"正在读取周额度":"暂无周额度数据";
                title="Codex · "+tip;
            }
            if(Text!=title)Text=title;
            if(tooltip!=tip)
            {
                tooltip=tip;
                hint.SetToolTip(this,tip);
            }
            bool change=hasQuota!=valid || next!=amount || Math.Abs(expected-target)>.00001 || warning!=problem;
            hasQuota=valid;amount=next;expected=target;warning=problem;
            if(change && art!=null)
            {
                readoutDirty=true;
                RefreshPacing();
                dirty=true;
                if(!Tucked && Visible)Present();
            }
            return title;
        }
        internal void SetDisplayOff(bool off)
        {
            if(displayOff==off || closing)return;
            displayOff=off;
            slide.Stop();
            RefreshPacing();
            if(!off)Present();
        }
        void RefreshPacing()
        {
            bool wanted=Visible && !displayOff && !Tucked && enabled && hasQuota && !closing;
            if(active!=wanted)
            {
                active=wanted;
                stamp=Stopwatch.GetTimestamp();
                if(!active){motion.Reset(false);interactiveUntil=0;dirty=true;}
            }
            if(pacer!=null) pacer.Set((active || slide.Running) ?
                FramePacer.Rate(hertz,slide.Running || interactiveUntil!=0) : 0);
        }
        internal void PointAt(bool inside,double x,double y)
        {
            if(!active)return;
            // Repainting a layered window can produce repeated WM_MOUSEMOVE messages.
            if(inside==motion.Inside && (!inside || (lastX==x && lastY==y)))return;
            lastX=x;lastY=y;
            motion.Pointer(inside,x,y);
            bool boost=interactiveUntil==0;
            interactiveUntil=Stopwatch.GetTimestamp()+(long)(Stopwatch.Frequency*(inside?1.2:.45));
            if(boost)RefreshPacing();
        }
        void NextFrame()
        {
            if(closing || !Visible || art==null || (!active && !slide.Running))return;
            long now=Stopwatch.GetTimestamp();
            if(active)
            {
                motion.Step((now-stamp)/(double)Stopwatch.Frequency);
                stamp=now;
                if(interactiveUntil!=0 && now>=interactiveUntil){interactiveUntil=0;RefreshPacing();}
                dirty=true;
            }
            if (slide.Running)
            {
                slide.Step(now, Tucked);
                if (!slide.Running) RefreshPacing();
            }
            Present();
            if(FramePresented!=null)FramePresented();
        }
        void Present()
        {
            if(closing || !Visible || canvas==null || art==null || !IsHandleCreated || (displayOff && Presented))return;
            // Slide out the last displayed frame. While docked, keep only data changes
            // pending so a sync cannot wake the renderer or rebuild the text and arc.
            if(!Tucked && dirty)
            {
                if(readoutDirty){art.Set(amount,expected,hasQuota,warning);readoutDirty=false;}
                art.Render(motion);
                dirty=false;
            }
            int[] pixels = slide.Compose(art.Pixels, art.Side, scale, Tucked);
            Presented=canvas.Present(Handle,pixels,opacity);
        }
        void Slide(bool animate)
        {
            int use;
            bool allow=animate && Visible && !displayOff && SystemParametersInfo(0x1042,0,out use,0) && use!=0;
            slide.Begin(edge, allow, Stopwatch.GetTimestamp());
            RefreshPacing();
            Present();
        }
        public void Tuck(DockSide side)
        {
            if(side==DockSide.None || Tucked)return;
            edge=side;
            UpdatePin();
            hint.Active=false;
            Slide(true);
        }
        public void Expand(bool animate)
        {
            if(!Tucked)return;
            edge=DockSide.None;
            UpdatePin();
            hint.Active=true;
            dirty=true;
            Slide(animate);
        }
    }
}
