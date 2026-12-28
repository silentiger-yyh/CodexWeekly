using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;

namespace CodexWeekly
{
    // The same time-based spring runs at any desktop refresh rate.
    internal sealed class OrbMotion
    {
        internal double Phase, X, Y, Tilt, Hover;
        private double px, py, velocity, entered = -10;
        internal bool Inside;
        public double Entry { get { return Phase - entered; } }
        public void Pointer(bool inside, double x, double y)
        {
            if (inside && !Inside && Entry > 1.05) entered = Phase;
            Inside = inside;
            px = inside ? x : 0;
            py = inside ? y : 0;
        }
        public void Reset(bool restart)
        {
            if (restart) Phase = 0;
            entered = -10;
            Inside = false;
            Hover = X = Y = Tilt = velocity = px = py = 0;
        }
        public void Step(double dt)
        {
            dt = Math.Min(.05, Math.Max(0,dt));
            Phase += dt;
            const double decay = 4.6, omega = 7.6707235643;
            double target = px*3.6, offset = Tilt-target;
            double a = Math.Exp(-decay*dt), c = a*Math.Cos(omega*dt), s = a*Math.Sin(omega*dt)/omega;
            Tilt = target + offset*c + (velocity+decay*offset)*s;
            velocity = velocity*c - (decay*velocity+80*offset)*s;
            double k = 1-Math.Exp(-8*dt);
            X += (px-X)*k;
            Y += (py-Y)*k;
            Hover += ((Inside ? 1 : 0)-Hover)*k;
        }
    }

    // Both Windows hosts use this compositor. Theme code supplies only the
    // animated face. Quota geometry and its slow-changing overlay stay here.
    internal sealed class OrbArt : OrbRaster
    {
        const double Track = RingRadius / Zoom, HalfWidth = RingWidth / (2 * Zoom), HalfTrack = TrackWidth / (2 * Zoom);
        public readonly int Side;
        public readonly int[] Pixels;
        internal readonly OrbTheme Theme;
        readonly OrbFace face;
        readonly int[] overlay;
        readonly double[] coord;
        readonly double scale;
        double fraction;

        public OrbArt(int side, OrbTheme theme = null)
        {
            Theme = theme ?? OrbThemes.Default;
            face = Theme.Create(side);
            Side = side;
            Pixels = face.Pixels;
            coord = face.coord;
            scale = face.scale;
            overlay = new int[Pixels.Length];
        }

        int ArcTint(double angle, double remaining)
        {
            int a = Theme.Start, b = Theme.Middle, c = Theme.End;
            if (remaining <= 25) { a = 0xff9500; b = 0xff2d55; c = 0xff3b30; }
            double stop = angle * 3 / Tau;
            return stop < 1 ? Mix(a, b, (int)(256 * stop)) :
                   stop < 2 ? Mix(b, c, (int)(256 * (stop - 1))) : Mix(c, a, (int)(256 * (stop - 2)));
        }

        // Cache the slow-changing arc, time marker and anti-aliased glyphs.
        double lastArc=-1,lastExpected=-1;
        string lastText;
        bool lastWarning;
        public void Set(double percent,double expected,bool valid,bool warning)
        {
            double actual = valid ? percent : -1;
            string text=valid ? Quota.Percent(actual) : "–";
            if(text!=lastText || warning!=lastWarning)
            {
                Label(text,warning);
                lastWarning=warning; lastText=text;
            }
            SetDial(actual,expected);
        }
        internal void SetDial(double actual,double expected)
        {
            // WPF renders its own label and enters directly through SetDial.
            fraction = Sat(actual * .01);
            if(actual==lastArc && expected==lastExpected) return;
            lastArc=actual; lastExpected=expected;
            bool valid=actual>=0;
            bool classic=Theme.LiquidDial;
            double a=actual*Pi/50, b=expected*Pi/50;
            double ex=Track*Math.Sin(a),ey=-Track*Math.Cos(a);
            double mx=Track*Math.Sin(b),my=-Track*Math.Cos(b);
            for(int y=0;y<Side;y++)
            {
                double dy=coord[y]-C;
                int ring=Grad(Theme.Start,Theme.Middle,Theme.End,(coord[y]-6)/60);
                for(int x=0;x<Side;x++)
                {
                    int i=y*Side+x;
                    double dx=coord[x]-C;
                    double r=Math.Sqrt(dx*dx+dy*dy);
                    // Keep the wider readout intact when repainting the progress ring.
                    if(r<26 || r>35.4) continue;
                    int alpha=(int)((classic?144:36)*Sat((HalfTrack-Math.Abs(r-Track))*scale+.5));
                    int p=Mix(0,classic?0x486393:0xffffff,alpha);
                    if(actual>0)
                    {
                        double angle=Math.Atan2(dx,-dy);
                        if(angle<0) angle+=2*Pi;
                        double distance=Math.Abs(r-Track);
                        if(angle>a) distance=Math.Sqrt(Math.Min(dx*dx+(dy+Track)*(dy+Track),(dx-ex)*(dx-ex)+(dy-ey)*(dy-ey)));
                        int paint=classic ? ring : ArcTint(angle,actual);
                        Over(ref p,ref alpha,paint,(int)(256*Sat((HalfWidth-distance)*scale+.5)));
                    }
                    if(valid)
                    {
                        double md=Math.Sqrt((dx-mx)*(dx-mx)+(dy-my)*(dy-my));
                        if(classic) Over(ref p,ref alpha,0xffca61,(int)(256*Sat((3.0/Zoom-md)*scale+.5)));
                        else
                        {
                            Over(ref p,ref alpha,0xffffff,(int)(256*Sat((2.75/Zoom-md)*scale+.5)));
                            Over(ref p,ref alpha,0xffab14,(int)(256*Sat((1.85/Zoom-md)*scale+.5)));
                        }
                    }
                    // The tip belongs to the clockwise end of the actual arc.
                    // Paint it last so coincident markers remain distinguishable.
                    if(actual>0)
                    {
                        double tip=Math.Sqrt(Sq(dx-ex)+Sq(dy-ey));
                        Over(ref p,ref alpha,0xffffff,(int)(256*Sat((1.8/Zoom-tip)*scale+.5)));
                    }
                    overlay[i]=(Math.Min(255,alpha)<<24)|(p&0xffffff);
                }
            }
        }
        static FontFamily ReadoutFont()
        {
            try { return new FontFamily("Segoe UI Variable Display Semib"); }
            catch(ArgumentException) { return new FontFamily("Segoe UI Semibold"); }
        }
        void Label(string value,bool warn)
        {
            using(var bmp=new Bitmap(Side,Side,PixelFormat.Format32bppPArgb))
            using(var g=Graphics.FromImage(bmp))
            using(var brush=new SolidBrush(warn?Color.FromArgb(255,202,112):Color.White))
            using(var face=ReadoutFont())
            using(var path=new GraphicsPath())
            using(var percent=new GraphicsPath())
            using(var fmt=(StringFormat)StringFormat.GenericTypographic.Clone())
            {
                g.SmoothingMode=SmoothingMode.AntiAlias;
                path.AddString(value,face,0,23.75f*1.09f,PointF.Empty,fmt);
                percent.AddString("%",face,0,14f,PointF.Empty,fmt);
                RectangleF a=path.GetBounds(), b=percent.GetBounds();
                using(var adjust=new Matrix())
                {
                    adjust.Translate(a.Right+1.65f-b.Left, a.Bottom-b.Bottom-2.0f);
                    percent.Transform(adjust);
                }
                path.AddPath(percent,false);
                var bounds=path.GetBounds();
                float fit=Math.Min(1f,48f/bounds.Width);
                g.ScaleTransform((float)scale,(float)scale);
                g.TranslateTransform((float)(C+Padding),(float)(C+Padding-.1));
                g.ScaleTransform(fit,fit);
                g.TranslateTransform(-bounds.Left-bounds.Width*.5f,-bounds.Top-bounds.Height*.5f);
                g.FillPath(brush,path);
                var data=bmp.LockBits(new Rectangle(0,0,Side,Side),ImageLockMode.ReadOnly,PixelFormat.Format32bppPArgb);
                try { Marshal.Copy(data.Scan0,overlay,0,overlay.Length); }
                finally {bmp.UnlockBits(data);}
            }
            lastArc=-2;
        }

        internal void RenderFace(OrbMotion motion, double amount)
        {
            face.Render(motion, amount);
        }

        public void Render(OrbMotion motion)
        {
            face.Render(motion, fraction);
            int left=face.unscaled(1), right=face.unscaled(71);
            for(int y=left;y<=right;y++)
            for(int i=y*Side+left,end=y*Side+right;i<=end;i++)
            {
                int src=overlay[i]; if(src==0) continue;
                int remain=255-(int)((uint)src>>24);
                if(remain==0) { Pixels[i]=src; continue; }
                Pixels[i]=Composite(Pixels[i],src,remain);
            }
        }
    }
}
