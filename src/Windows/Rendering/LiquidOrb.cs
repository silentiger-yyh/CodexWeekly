using System;
using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;

namespace CodexWeekly
{
    // Compatibility host for desktops where UpdateLayeredWindow is unavailable.
    // Draw the same 112 DIP image, including 15 DIP of transparent padding. The
    // XAML quota ring, marker and text are independent of this visual.
    internal sealed class LiquidOrb : FrameworkElement
    {
        readonly OrbMotion motion=new OrbMotion();
        WriteableBitmap bitmap;
        OrbArt art;
        OrbTheme theme = OrbThemes.Default;
        bool available,animationEnabled=true,running,suspended;
        double amount,expected;
        long previous=-1;

        public LiquidOrb()
        {
            IsHitTestVisible=false;
            IsVisibleChanged+=delegate{UpdateAnimation();if(IsVisible)Paint();else ReleaseSurface();};
            Loaded+=delegate{UpdateAnimation();if(bitmap==null)Paint();};
            Unloaded+=delegate{StopAnimation();ReleaseSurface();};
        }
        internal Action DialChanged;
        internal bool DrawsDial { get { return !theme.LiquidDial || (art != null && art.UsesMaterial); } }
        void ReleaseSurface()
        {
            if (art != null) art.Dispose();
            art = null;
            bitmap = null;
        }
        internal bool Running {get{return running;}}
        internal void Suspend(bool value)
        {
            if(suspended==value)return;
            suspended=value;
            UpdateAnimation();
            if(!value)Paint();
        }
        public void SetAnimation(bool enabled)
        {
            if(animationEnabled==enabled)return;
            animationEnabled=enabled;
            if(!enabled)motion.Reset(true);
            UpdateAnimation();
            if(bitmap!=null)Paint();
        }
        internal void SetTheme(OrbTheme value)
        {
            if(theme==value)return;
            theme=value;
            if (suspended || !IsVisible) ReleaseSurface();
            Paint();
        }
        public void SetLevel(double percent,bool valid,double target=0)
        {
            double next=valid?Math.Min(100,Math.Max(0,percent))*.01:0;
            if(bitmap!=null && amount==next && valid==available && expected==target)return;
            available=valid;
            amount=next;
            expected=target;
            UpdateAnimation();
            Paint();
        }
        public void SetPointer(Point? pos)
        {
            if(!running)return;
            if(pos.HasValue) motion.Pointer(true,(pos.Value.X-OrbArt.Radius)/OrbArt.Radius,(pos.Value.Y-OrbArt.Radius)/OrbArt.Radius);
            else motion.Pointer(false,0,0);
        }
        void UpdateAnimation()
        {
            if(suspended || !available || !animationEnabled || !IsVisible){StopAnimation();return;}
            if(running)return;
            running=true;
            previous=-1;
            CompositionTarget.Rendering+=Frame;
        }
        void StopAnimation()
        {
            if(running)CompositionTarget.Rendering-=Frame;
            running=false;
            motion.Reset(false);
        }
        void Frame(object sender,EventArgs e)
        {
            if(!running)return;
            long stamp=((RenderingEventArgs)e).RenderingTime.Ticks;
            if(previous<0 || stamp<previous){previous=stamp;return;}
            long elapsed=stamp-previous;
            if(elapsed==0 || (!motion.Inside && motion.Hover<.035 &&
                elapsed<TimeSpan.TicksPerSecond/75))return;
            previous=stamp;
            motion.Step(elapsed/(double)TimeSpan.TicksPerSecond);
            Paint();
        }
        void Paint()
        {
            if(suspended || !IsVisible)return;
            int side=(int)Math.Round(OrbArt.CanvasSize*Math.Max(1,Math.Min(6,WindowFrame.Scale(this))));
            if(art==null || art.Side!=side || art.Theme!=theme)
            {
                art=OrbArt.Replace(art,side,theme);
                bitmap=new WriteableBitmap(side,side,96,96,PixelFormats.Pbgra32,null);
                InvalidateVisual();
                if (DialChanged != null) DialChanged();
            }
            bool ownDial = DrawsDial;
            if(!ownDial)art.RenderFace(motion,amount);
            else
            {
                art.SetDial(available?amount*100:-1,expected);
                art.Render(motion);
            }
            if (ownDial != DrawsDial && DialChanged != null) DialChanged();
            bitmap.WritePixels(new Int32Rect(0,0,side,side),art.Pixels,side*4,0);
        }
        protected override void OnRender(DrawingContext dc)
        {
            if(bitmap!=null)dc.DrawImage(bitmap,new Rect(-15,-15,OrbArt.CanvasSize,OrbArt.CanvasSize));
        }
    }
}
