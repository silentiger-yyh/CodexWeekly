using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;

namespace CodexWeekly
{
    // Both Windows hosts use this compositor. Theme code supplies only the
    // animated face. Quota geometry and its slow-changing overlay stay here.
    internal sealed class OrbArt : OrbRaster, IDisposable
    {
        const double Track = RingRadius / Zoom, HalfWidth = RingWidth / (2 * Zoom), HalfTrack = TrackWidth / (2 * Zoom);
        public readonly int Side;
        public int[] Pixels { get; private set; }
        internal readonly OrbTheme Theme;
        OrbFace face;
        MaterialRenderer material;
        internal bool UsesMaterial { get { return material != null; } }
        // Only a small fraction of the 112 DIP surface has text or scale ink.
        // Store those pixels directly, with the reusable label at the front.
        struct Ink
        {
            internal int Index, Color;
        }
        Ink[] overlay;
        int labelCount, inkCount;
        readonly double[] coord;
        readonly double scale;
        double fraction;

        // Thumbnail fallbacks and the original software checks do not open a device.
        public OrbArt(int side, OrbTheme theme = null) : this(side, theme, null) { }

        OrbArt(int side, OrbTheme theme, MaterialRenderer renderer)
        {
            Theme = theme ?? OrbThemes.Default;
            Side = side;
            material = renderer;
            if (material == null)
            {
                face = Theme.Create(side);
                Pixels = face.Pixels;
                coord = face.coord;
                scale = face.scale;
            }
            else
            {
                Pixels = new int[side * side];
                scale = side * Zoom / CanvasSize;
                coord = new double[side];
                for (int i = 0; i < side; ++i) coord[i] = (i + .5) / scale - Padding;
            }
        }

        internal static OrbArt Replace(OrbArt previous, int side, OrbTheme theme)
        {
            // Acquire first so the next surface can reuse the device and volume.
            var reusable = previous != null && previous.Theme == theme ? previous.material : null;
            var renderer = MaterialRenderer.TryCreate(side, theme, reusable);
            var next = new OrbArt(side, theme, renderer);
            if (previous != null)
            {
                if (renderer == previous.material) previous.material = null;
                previous.Dispose();
            }
            return next;
        }

        public void Dispose()
        {
            if (material != null) material.Dispose();
            material = null;
        }

        int Unscaled(double logical) { return (int)Math.Round((logical + Padding) * scale - .5); }

        void AddInk(int index, int color)
        {
            if (color == 0) return;
            if (overlay == null) overlay = new Ink[Pixels.Length / 8];
            if (inkCount == overlay.Length) Array.Resize(ref overlay, overlay.Length * 2);
            overlay[inkCount++] = new Ink { Index = index, Color = color };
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
            inkCount=labelCount;
            if (material != null) return;
            bool valid=actual>=0;
            bool classic=Theme.LiquidDial;
            double a=actual*Pi/50, b=expected*Pi/50;
            double ex=Track*Math.Sin(a),ey=-Track*Math.Cos(a);
            double mx=Track*Math.Sin(b),my=-Track*Math.Cos(b);
            int first=Unscaled(C-36), last=Unscaled(C+36);
            for(int y=first;y<=last;y++)
            {
                double dy=coord[y]-C;
                int ring=Grad(Theme.Start,Theme.Middle,Theme.End,(coord[y]-6)/60);
                for(int x=first;x<=last;x++)
                {
                    int i=y*Side+x;
                    double dx=coord[x]-C;
                    double r2=dx*dx+dy*dy;
                    // Keep the wider readout intact when repainting the progress ring.
                    if(r2<26*26 || r2>35.4*35.4) continue;
                    double r=Math.Sqrt(r2);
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
                    AddInk(i,(Math.Min(255,alpha)<<24)|(p&0xffffff));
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
            // Crop at whole pixels to preserve the glyphs' subpixel alignment.
            int left=Unscaled(C-26), top=Unscaled(C-15);
            int width=Side-2*left,height=Side-2*top;
            using(var bmp=new Bitmap(width,height,PixelFormat.Format32bppPArgb))
            using(var g=Graphics.FromImage(bmp))
            using(var brush=new SolidBrush(warn?Color.FromArgb(255,202,112):Color.White))
            using(var font=ReadoutFont())
            using(var path=new GraphicsPath())
            using(var percent=new GraphicsPath())
            using(var fmt=(StringFormat)StringFormat.GenericTypographic.Clone())
            {
                g.SmoothingMode=SmoothingMode.AntiAlias;
                path.AddString(value,font,0,UsesMaterial ? 21.8f : 23.75f*1.09f,PointF.Empty,fmt);
                percent.AddString("%",font,0,UsesMaterial ? 10.6f : 14f,PointF.Empty,fmt);
                RectangleF a=path.GetBounds(), b=percent.GetBounds();
                using(var adjust=new Matrix())
                {
                    adjust.Translate(a.Right + (UsesMaterial ? 2.52f : 1.65f) - b.Left,
                                     a.Bottom - b.Bottom - (UsesMaterial ? .216f : 2f));
                    percent.Transform(adjust);
                }
                if (value != "–") path.AddPath(percent,false);
                var bounds=path.GetBounds();
                float fit=Math.Min(1f,48f/bounds.Width);
                g.TranslateTransform(-left,-top);
                g.ScaleTransform((float)scale,(float)scale);
                g.TranslateTransform((float)(C+Padding),(float)(C+Padding-.1));
                g.ScaleTransform(fit,fit);
                g.TranslateTransform(-bounds.Left-bounds.Width*.5f,-bounds.Top-bounds.Height*.5f);
                // Cache a soft shadow with the digits so bright themes stay readable.
                var state = g.Save();
                g.TranslateTransform(0, .75f);
                using (var shade = new SolidBrush(Color.FromArgb(60, 3, 12, 35)))
                using (var pen = new Pen(Color.FromArgb(38, 3, 12, 35), 1.55f) { LineJoin = LineJoin.Round })
                {
                    g.DrawPath(pen, path);
                    g.FillPath(shade, path);
                }
                g.Restore(state);
                g.FillPath(brush,path);
                var data=bmp.LockBits(new Rectangle(0,0,width,height),ImageLockMode.ReadOnly,PixelFormat.Format32bppPArgb);
                try
                {
                    inkCount=0;
                    var row=new int[width];
                    for(int y=0;y<height;y++)
                    {
                        Marshal.Copy(IntPtr.Add(data.Scan0,y*data.Stride),row,0,width);
                        for(int x=0;x<width;x++)
                            if(row[x]!=0 && Sq(coord[x+left]-C)+Sq(coord[y+top]-C)<26*26)
                                AddInk((y+top)*Side+x+left,row[x]);
                    }
                    labelCount=inkCount;
                }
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
            if (material != null)
            {
                try
                {
                    if (!material.Render(Pixels, motion, lastArc, lastExpected)) return;
                }
                catch (ExternalException)
                {
                    // Device loss (e.g. a graphics-driver reset): rebuild the
                    // original software scene with the same reading and theme.
                    Dispose();
                    face = Theme.Create(Side);
                    Pixels = face.Pixels;
                    double actual = lastArc;
                    lastArc = -2;
                    SetDial(actual, lastExpected);
                }
            }
            if (material == null) face.Render(motion, fraction);
            for(int j=0;j<inkCount;j++)
            {
                int i=overlay[j].Index, src=overlay[j].Color;
                int remain=255-(int)((uint)src>>24);
                Pixels[i]=Composite(Pixels[i],src,remain);
            }
        }
    }
}
