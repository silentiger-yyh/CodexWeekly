using System;

namespace CodexWeekly
{
    // Shared, allocation-free color and layout math. Geometry is in logical
    // pixels; Zoom maps the original 72-unit glass artwork to the 82 DIP face.
    internal abstract class OrbRaster
    {
        protected const double C = 36, Pi = Math.PI, Tau = 2 * Pi;
        protected const int Opaque = unchecked((int)0xff000000);
        internal const int Diameter = 82, CanvasSize = Diameter + 30;
        internal const double Radius = Diameter / 2.0, RingRadius = 33.5;
        internal const double Zoom = Diameter / 72.0, Padding = 15 / Zoom;
        internal const double RingWidth = 2.8, TrackWidth = 2.5;

        protected static double Sq(double v) { return v * v; }
        protected static double Sat(double a) { return a<0 ? 0 : (a>1 ? 1 : a); }
        // Packed integer interpolation of red/blue and green in two lanes.
        [System.Runtime.CompilerServices.MethodImpl(System.Runtime.CompilerServices.MethodImplOptions.AggressiveInlining)]
        protected static int Mix(int a,int b,int k)
        {
            if (k<=0) return a;
            if (k>=256) return b;
            int rb = (a & 0xff00ff)*(256-k)+(b & 0xff00ff)*k;
            int g = (a & 0xff00)*(256-k)+(b & 0xff00)*k;
            return Opaque | ((rb>>8)&0xff00ff) | ((g>>8)&0xff00);
        }
        protected static int Grad(int a,int b,int c,double t)
        {
            return t<.52 ? Mix(a,b,(int)(t*492.31)) : Mix(b,c,(int)((t-.52)*533.33));
        }
        protected static void Over(ref int p,ref int alpha,int color,int amount)
        {
            p=Mix(p,color,amount);
            alpha+=((256-alpha)*amount)>>8;
        }
        [System.Runtime.CompilerServices.MethodImpl(System.Runtime.CompilerServices.MethodImplOptions.AggressiveInlining)]
        protected static int Composite(int p,int src,int remain)
        {
            int under=(((p&0xff00ff)*remain>>8)&0xff00ff) | (((p&0xff00)*remain>>8)&0xff00);
            return Opaque | (under+(src&0xffffff));
        }
    }

    // A theme owns one cached background and one reusable output buffer.
    // The compositor draws progress, the reference marker and text last.
    internal abstract class OrbFace : OrbRaster
    {
        internal readonly int Side;
        internal readonly int[] Pixels;
        internal readonly double[] coord;
        internal readonly double scale;
        protected readonly int[] dial;
        protected readonly double unit, dpi;

        protected OrbFace(int side)
        {
            Side = side;
            dpi = side / (double)CanvasSize;
            scale = side * Zoom / CanvasSize;
            unit = 1 / scale;
            Pixels = new int[side * side];
            dial = new int[Pixels.Length];
            coord = new double[side];
            for (int i = 0; i < side; i++) coord[i] = (i + .5) * unit - Padding;
        }

        internal int unscaled(double logical) { return (int)Math.Round((logical + Padding) * scale - .5); }

        internal void Render(OrbMotion motion, double amount)
        {
            Array.Copy(dial, Pixels, dial.Length);
            Animate(motion, amount);
        }

        protected abstract void Animate(OrbMotion motion, double amount);
    }
}
