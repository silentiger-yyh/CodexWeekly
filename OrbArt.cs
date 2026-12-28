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

    // Small premultiplied BGRA surface. No per-frame bitmaps, paths, brushes or
    // unmanaged graphics objects. All coordinates below use the 72 DIP dial.
    internal sealed partial class OrbArt
    {
        const double C=36, R=26.5, Pi=Math.PI;
        const int Opaque=unchecked((int)0xff000000);
        public readonly int Side;
        public readonly int[] Pixels;
        readonly double scale, unit;
        readonly double[] coord, front;
        readonly int[] overlay, dial;
        readonly byte[] mask;
        internal const int Diameter=82, CanvasSize=Diameter+30;
        internal const double Radius=Diameter/2.0, RingRadius=33.5;
        // Scale the 72-unit artwork, leaving stroke and dot sizes in desktop DIPs.
        internal const double Zoom=Diameter/72.0;
        const double Padding=15/Zoom, Track=RingRadius/Zoom, HalfWidth=4.5/(2*Zoom);
        double fraction;
        int unscaled(double logical) { return (int)Math.Round((logical+Padding)*scale-.5); }
        static double Sat(double a) { return a<0 ? 0 : (a>1 ? 1 : a); }
        // Packed integer interpolation of red/blue and green in two lanes.
        [System.Runtime.CompilerServices.MethodImpl(System.Runtime.CompilerServices.MethodImplOptions.AggressiveInlining)]
        static int Mix(int a,int b,int k)
        {
            if (k<=0) return a;
            if (k>=256) return b;
            int rb = (a & 0xff00ff)*(256-k)+(b & 0xff00ff)*k;
            int g = (a & 0xff00)*(256-k)+(b & 0xff00)*k;
            return Opaque | ((rb>>8)&0xff00ff) | ((g>>8)&0xff00);
        }
        static int Grad(int a,int b,int c,double t)
        {
            return t<.52 ? Mix(a,b,(int)(t*492.31)) : Mix(b,c,(int)((t-.52)*533.33));
        }
        public OrbArt(int side,OrbTheme theme=OrbTheme.Neon)
        {
            Theme=theme;
            Side=side; scale=side*Zoom/CanvasSize; unit=1/scale;
            Pixels=new int[side*side];
            dial=new int[Pixels.Length]; overlay=new int[Pixels.Length];
            mask=new byte[Pixels.Length];
            coord=new double[side]; front=new double[side];
            for(int i=0;i<side;i++) coord[i]=(i+.5)*unit-Padding;
            if(theme!=OrbTheme.Neon){BuildThemedShell();return;}
            int lensSize=0,rimSize=0;
            for(int y=0;y<Side;y++) for(int x=0;x<Side;x++)
            {
                double r=Math.Sqrt(Sq(coord[x]-C)+Sq(coord[y]-C));
                if (r<R+unit) lensSize++;
                if (y*Side+x<Pixels.Length/2 && r>=RimStart && r<=RimEnd) rimSize++;
            }
            lens=new LensPoint[lensSize]; rim=new RimPoint[rimSize];
            BuildShell();
        }
        void BuildShell()
        {
            for (int y=0;y<Side;y++)
            {
                double dy=coord[y]-C;
                int glass=Grad(0x1b2953,0x0a102a,0x18284b,coord[y]/72.0);
                int border=Grad(0x93b9ff,0x424a96,0x68a0eb,coord[y]/72.0);
                for (int x=0;x<Side;x++)
                {
                    int i=y*Side+x;
                    double dx=coord[x]-C, r=Math.Sqrt(dx*dx+dy*dy);
                    double distance=Math.Sqrt(dx*dx+(dy-2.4)*(dy-2.4))-33;
                    int alpha=(int)(117*Math.Exp(-.017*Math.Max(0,distance)*Math.Max(0,distance)));
                    int color=(alpha<<24)|((18*alpha>>8)<<8)|(37*alpha>>8);
                    if (r<36+unit)
                    {
                        // Fixed glass bevel, lit from the upper left. The inner
                        // recess separates the scale from the rotating light.
                        double light=(-.53*dx-.848*dy)/36.0;
                        double hi=S(.48,.99,light);
                        int baseColor=Mix(glass,0x020726,(int)(177*Bell((r-30)*.85)));
                        baseColor=Mix(baseColor,0x8cb1ed,(int)(68*hi*Bell((r-32.7)*.86)));
                        baseColor=Mix(baseColor,0xf2fcff,(int)(57*hi*Bell((r-34.45)*2.5)));
                        baseColor=Mix(baseColor,0x6999ff,(int)(59*S(-.28,-.92,light)*Bell((r-34.8)*1.91)));
                        baseColor=Mix(baseColor,border,(int)(215*Sat((r-35.21)*scale+.5)*Sat((35.92-r)*scale+.5)));
                        baseColor=Mix(baseColor,0xdaedff,(int)(141*hi*Bell((r-35.51)*3)));
                        baseColor=Mix(baseColor,0xb3e5ff,(int)(131*S(.29,.78,light)*Bell((r-27.45)*1.75)));
                        baseColor=Mix(baseColor,0x030617,(int)(172*S(.21,-.72,light)*Bell((r-27.5)*1.63)));
                        int edge=(int)(255*Sat((36-r)*scale+.5));
                        int mixed=Mix(0x011225,baseColor,edge);
                        int a=edge+((255-edge)*alpha>>8);
                        color=(a<<24) | (Mix(0,mixed,a)&0xffffff);
                        if (r<R+unit)
                        {
                            mask[i]=(byte)(255*Sat((R-r)*scale+.5));
                            AddLensPoint(i,x,dx/R,dy/R,r/R);
                            color=Mix(color,0x061637,(int)(84*Sat(1-Math.Abs(r-R))));
                        }
                    }
                    if(r>=RimStart && r<=RimEnd) AddRimPoint(i,dx,dy,r);
                    dial[i]=color;
                }
            }
        }

        // Cache the slow-changing arc, time marker and anti-aliased glyphs.
        double lastArc=-1,lastExpected=-1;
        string lastText;
        bool lastWarning;
        public void Set(double percent,double expected,bool valid,bool warning)
        {
            double actual = valid ? percent : -1;
            fraction=Sat(actual*.01);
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
            if(actual==lastArc && expected==lastExpected) return;
            lastArc=actual; lastExpected=expected;
            bool valid=actual>=0;
            bool classic=Theme==OrbTheme.Neon;
            double width=classic?HalfWidth:1.4/Zoom;
            double a=actual*Pi/50, b=expected*Pi/50;
            double ex=Track*Math.Sin(a),ey=-Track*Math.Cos(a);
            double mx=Track*Math.Sin(b),my=-Track*Math.Cos(b);
            for(int y=0;y<Side;y++)
            {
                double dy=coord[y]-C;
                int ring=Grad(0xb5ffe0,0x44f9c0,0x13d6c4,(coord[y]-6)/60);
                for(int x=0;x<Side;x++)
                {
                    int i=y*Side+x;
                    double dx=coord[x]-C;
                    double r=Math.Sqrt(dx*dx+dy*dy);
                    // Keep the wider readout intact when repainting the progress ring.
                    if(r<26 || r>35.4) continue;
                    int alpha=(int)((classic?144:36)*Sat((width-Math.Abs(r-Track))*scale+.5));
                    int p=Mix(0,classic?0x486393:0xffffff,alpha);
                    if(actual>0)
                    {
                        double angle=Math.Atan2(dx,-dy);
                        if(angle<0) angle+=2*Pi;
                        double distance=Math.Abs(r-Track);
                        if(angle>a) distance=Math.Sqrt(Math.Min(dx*dx+(dy+Track)*(dy+Track),(dx-ex)*(dx-ex)+(dy-ey)*(dy-ey)));
                        if(classic) Over(ref p,ref alpha,0x00ffc8,(int)(45*Sat((width+.35-distance)/.65)));
                        int paint=classic ? ring : ArcTint(angle,actual);
                        Over(ref p,ref alpha,paint,(int)(256*Sat((width-distance)*scale+.5)));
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
        static void Over(ref int p,ref int alpha,int color,int amount)
        {
            p=Mix(p,color,amount);
            alpha+=((256-alpha)*amount)>>8;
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

        // Moving reflections and bubbles touch only their own small bounding boxes.
        void Spot(double x,double y,double rx,double ry,int tint,int alpha,bool hollow=false)
        {
            int left=Math.Max(0,unscaled(x-rx)), right=Math.Min(Side-1,unscaled(x+rx));
            int from=Math.Max(0,unscaled(y-ry)), to=Math.Min(Side-1,unscaled(y+ry));
            for(int j=from;j<=to;j++)
            {
                double dy=(coord[j]-y)/ry;
                for(int z=left,i=j*Side+left;z<=right;z++,i++)
                {
                    double dx=(coord[z]-x)/rx,d=dx*dx+dy*dy;
                    if(d>=1 || mask[i]<200)continue;
                    double power=hollow? Sat(1-Math.Abs(d-.58)*2.45) : (1-d)*(1-d);
                    Pixels[i]=Mix(Pixels[i],tint,(int)(alpha*power));
                }
            }
        }
        public void Render(OrbMotion m)
        {
            if(Theme==OrbTheme.Neon)RenderFace(m,fraction);
            else RenderTheme(m);
            int left=unscaled(1), right=unscaled(71);
            for(int y=left;y<=right;y++)
            for(int i=y*Side+left,end=y*Side+right;i<=end;i++)
            {
                int src=overlay[i]; if(src==0) continue;
                int remain=255-(int)((uint)src>>24);
                if(remain==0) { Pixels[i]=src; continue; }
                Pixels[i]=Composite(Pixels[i],src,remain);
            }
        }
        [System.Runtime.CompilerServices.MethodImpl(System.Runtime.CompilerServices.MethodImplOptions.AggressiveInlining)]
        static int Composite(int p,int src,int remain)
        {
            int under=(((p&0xff00ff)*remain>>8)&0xff00ff) | (((p&0xff00)*remain>>8)&0xff00);
            return Opaque | (under+(src&0xffffff));
        }
    }
}
