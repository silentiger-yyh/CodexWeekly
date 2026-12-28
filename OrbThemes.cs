using System;
using System.Collections.Generic;

namespace CodexWeekly
{
    internal enum OrbTheme { Neon, Aurora, Solar }

    internal static class OrbThemes
    {
        internal static string Title(OrbTheme theme)
        {
            switch(theme)
            {
                case OrbTheme.Aurora:return "极光星轨";
                case OrbTheme.Solar:return "日冕流金";
                default:return "霓虹水球";
            }
        }

        internal static OrbTheme Restore(string name)
        {
            OrbTheme theme;
            return Enum.TryParse(name,out theme) && Enum.IsDefined(typeof(OrbTheme),theme)
                ? theme : OrbTheme.Neon;
        }
    }

    // Both Windows hosts composite the same dial over this animated face.
    // Cache the shell and polar coordinates at the current DPI. Rotation only
    // changes the angular lookup offset; no paths or bitmaps are made per frame.
    internal sealed partial class OrbArt
    {
        internal readonly OrbTheme Theme;
        const int Mint=0x40ffdb, Azure=0x1aa1ff, Violet=0x9e5cff;
        const int Sunlight=0xffecad, Amber=0xffae3a, Ember=0xf25527;
        const int Turn=4096;
        struct Polar
        {
            internal int Index,Angle;
            internal float Radius;
        }
        Polar[] interior,orbit;
        double[] wave;

        int ArcTint(double angle,double remaining)
        {
            bool solar=Theme==OrbTheme.Solar;
            int a=solar?Sunlight:Mint,b=solar?Amber:Azure,c=solar?Ember:Violet;
            if(remaining<=25){a=0xff9500;b=0xff2d55;c=0xff3b30;}
            double stop=angle*3/Tau;
            return stop<1 ? Mix(a,b,(int)(256*stop)) :
                   stop<2 ? Mix(b,c,(int)(256*(stop-1))) : Mix(c,a,(int)(256*(stop-2)));
        }

        void BuildThemedShell()
        {
            wave=new double[Turn];
            for(int i=0;i<Turn;i++)wave[i]=Math.Sin(i*Tau/Turn);
            bool solar=Theme==OrbTheme.Solar;
            double radius=solar?42:36.5, dpi=Side/(double)CanvasSize;
            var inner=new List<Polar>();
            var outer=new List<Polar>();
            for(int y=0;y<Side;y++)for(int x=0;x<Side;x++)
            {
                double dx=(coord[x]-C)*Zoom,dy=(coord[y]-C)*Zoom;
                double r=Math.Sqrt(dx*dx+dy*dy);
                if(r>52)continue;
                double angle=Math.Atan2(dy,dx);
                int i=y*Side+x;
                var point=new Polar{Index=i,Radius=(float)r,Angle=(int)Math.Round(angle*Turn/Tau)};
                if(r>=15 && r<=30)inner.Add(point);
                if(Math.Abs(r-(solar?42:39.5))<1.5)outer.Add(point);
                int face;
                if(solar)
                {
                    face=r<27 ? Grad(0x100d17,0x291321,0x651f12,(r-13)/14)
                              : Grad(0x651f12,0x31171a,0x170f16,(r-27)/15);
                    if(r>36)
                    {
                        double tick=angle*30/Pi;
                        double distance=Math.Abs(tick-Math.Round(tick))*Tau*r/60;
                        bool major=((int)Math.Round(tick))%5==0;
                        double cut=Sat((r-(major?37:38.8))*dpi+.5)*Sat((40.6-r)*dpi+.5);
                        face=Mix(face,Sunlight,(int)((major?230:110)*cut*Sat(((major ? .6 : .34)-distance)*dpi+.5)));
                    }
                }
                else face=Grad(0x060a1f,0x0a1733,0x173352,(r-8)/28.5);
                face=Mix(face,solar?Amber:0xffffff,(int)(106*Sat((.35-Math.Abs(r-radius))*dpi+.5)));
                int alpha=(int)(55*Sat(1-Math.Abs(r-radius)/10));
                int pixel=Mix(0,solar?Ember:Azure,alpha);
                Over(ref pixel,ref alpha,face,(int)(256*Sat((radius-r)*dpi+.5)));
                dial[i]=(Math.Min(255,alpha)<<24)|(pixel&0xffffff);
            }
            interior=inner.ToArray();
            orbit=outer.ToArray();
        }

        double SinAt(int a){return wave[a&(Turn-1)];}
        double CosAt(int a){return SinAt(a+Turn/4);}
        int Ribbon(int pixel,double r,int angle,int direction)
        {
            double d=Math.Abs(r-26-direction*(3*SinAt(3*angle)+2*CosAt(2*angle)));
            if(d>3)return pixel;
            double light=direction*CosAt(angle);
            double opacity=(.12+.24*Sat(1.75-d)+.65*Sat((.4-d)*Side/CanvasSize+.5))*(.1+.9*Math.Abs(light));
            return Mix(pixel,light>=0?Mint:Violet,(int)(opacity*256));
        }

        void RenderTheme(OrbMotion motion)
        {
            Array.Copy(dial,Pixels,dial.Length);
            // Wrap after a whole number of all rotations, including the pulses.
            double t=motion.Phase%1584;
            bool solar=Theme==OrbTheme.Solar;
            int first=(int)(t*Turn/(solar?16:12)),second=(int)(t*Turn/16),glow=(int)(t*Turn/8);
            foreach(var p in interior)
            {
                int c=dial[p.Index];
                double r=p.Radius;
                if(solar)
                {
                    int a=p.Angle-first;
                    double tint=.5+.5*CosAt(a);
                    for(int j=0;j<5;j++)
                    {
                        double d=r-26.6-2.4*SinAt(3*a+j*274)-.75*CosAt(9*a-j*424);
                        c=Mix(c,Grad(Ember,Amber,Sunlight,tint),(int)((j==2?240:92)*Sat((.38-Math.Abs(d))*Side/CanvasSize+.5)));
                    }
                }
                else
                {
                    double k=CosAt(p.Angle-glow);
                    double distance=Sq(r)+841-58*r*Math.Abs(k);
                    double fade=Sat((r-15)/7);
                    c=Mix(c,k>=0?Mint:Violet,(int)(92*fade*Sat(1-distance/(k>0?441:576))));
                    c=Ribbon(c,r,p.Angle+first,1);
                    c=Ribbon(c,r,p.Angle-second,-1);
                }
                Pixels[p.Index]=c;
            }

            // Clockwise from three o'clock. Both aurora heads use exactly the
            // same phase, separated by half a turn, even during pointer motion.
            double head=Tau*t/(solar?9:4);
            int angle=(int)Math.Round(head*Turn/Tau);
            foreach(var p in orbit)
            {
                int a=(angle-p.Angle)&(Turn-1);
                bool opposite=!solar && a>=Turn/2;
                if(opposite)a-=Turn/2;
                double tail=1-a*Tau/Turn/(solar?1.6:1.35);
                if(tail<=0)continue;
                double cut=Sat((.62-Math.Abs(p.Radius-(solar?42:39.5)))*Side/CanvasSize+.5);
                int ink=solar?Mix(Amber,Sunlight,(int)(tail*256)):opposite?Violet:Mint;
                Tint(p.Index,ink,(int)(cut*tail*256));
            }
            if(solar)
            {
                for(int j=0;j<15;j++)
                    Light(26+3*Math.Sin(j*1.8),j*2.4-t*Tau/11,j%3==0 ? .9 : .45,Amber,4,0);
                Light(42,head,2.1,Amber,11,0);
            }
            else
            {
                for(int j=0;j<8;j++)
                    Light(39.5+2.5*Math.Sin(j*7.2),j*2.4-t*Tau/8,.75+.35*Math.Sin(j),j%2==0?Mint:Azure,0,0);
                double flare=3.8-.9*Math.Cos(t*Pi);
                Light(39.5,head,1.35,Mint,5,flare);
                Light(39.5,head+Pi,1.35,Violet,5,flare);
            }
        }

        void Tint(int i,int color,int amount)
        {
            int pixel=Pixels[i],alpha=(int)((uint)pixel>>24);
            Over(ref pixel,ref alpha,color,amount);
            Pixels[i]=(Math.Min(255,alpha)<<24)|(pixel&0xffffff);
        }

        void Light(double r,double angle,double size,int color,double halo,double flare)
        {
            double x=C+r*Math.Cos(angle)/Zoom,y=C+r*Math.Sin(angle)/Zoom;
            double cos=Math.Cos(angle/2),sin=Math.Sin(angle/2);
            double box=(Math.Max(halo,size)+1)/Zoom, dpi=Side/(double)CanvasSize;
            int left=Math.Max(0,unscaled(x-box)),right=Math.Min(Side-1,unscaled(x+box));
            int top=Math.Max(0,unscaled(y-box)),bottom=Math.Min(Side-1,unscaled(y+box));
            for(int row=top;row<=bottom;row++)for(int col=left;col<=right;col++)
            {
                int i=row*Side+col;
                double dx=(coord[col]-x)*Zoom,dy=(coord[row]-y)*Zoom;
                double d=Math.Sqrt(dx*dx+dy*dy);
                if(d<halo)Tint(i,color,(int)(210*(1-d/halo)));
                double light=Sat((size-d)*dpi+.5);
                if(flare>0)
                {
                    double u=Math.Abs(cos*dx+sin*dy),v=Math.Abs(cos*dy-sin*dx);
                    light=Math.Max(light,Sat((flare-Math.Max(u,v)-4*Math.Min(u,v))*dpi+.5));
                }
                if(light>0)Tint(i,halo==0?color:0xffffff,(int)(256*light));
            }
        }
    }
}
