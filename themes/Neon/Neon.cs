using System;
using System.Runtime.CompilerServices;

namespace CodexWeekly
{
    internal sealed class NeonFace : OrbFace
    {
        internal static OrbTheme Define(string id, string title)
        {
            return new OrbTheme(id, title, 0xbdffea, 0x54edd1, 0x65b7ff, side => new NeonFace(side), liquidDial: true);
        }

        const double R = 26.5, RimStart = 31.55, RimEnd = 38.5;
        readonly double[] front;
        readonly float[] axis;
        readonly LensRow[] rows;

        internal NeonFace(int side) : base(side)
        {
            front = new double[side];
            rows = new LensRow[side];
            axis = new float[side];
            for(int i=0;i<side;i++)axis[i]=(float)((coord[i]-C)/R);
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
                var row=new LensRow{First=Side,SpotFirst=Side};
                double dy=coord[y]-C;
                int glass=Grad(0x244569,0x101630,0x272855,coord[y]/72.0);
                int border=Grad(0xa9eafc,0x5361b9,0x83aeff,coord[y]/72.0);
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
                            byte mask=(byte)(255*Sat((R-r)*scale+.5));
                            row.First=Math.Min(row.First,x);
                            row.End=x+1;
                            if(mask>=200)
                            {
                                row.SpotFirst=Math.Min(row.SpotFirst,x);
                                row.SpotEnd=x+1;
                            }
                            AddLensPoint(mask,dx/R,dy/R,r/R);
                            color=Mix(color,0x061637,(int)(84*Sat(1-Math.Abs(r-R))));
                        }
                    }
                    if(r>=RimStart && r<=RimEnd) AddRimPoint(i,dx,dy,r);
                    dial[i]=color;
                }
                rows[y]=row;
            }
        }

        // Moving reflections and bubbles touch only their own small bounding boxes.
        void Spot(double x,double y,double rx,double ry,int tint,int alpha,bool hollow=false)
        {
            int left=Math.Max(0,unscaled(x-rx)), right=Math.Min(Side-1,unscaled(x+rx));
            int from=Math.Max(0,unscaled(y-ry)), to=Math.Min(Side-1,unscaled(y+ry));
            for(int j=from;j<=to;j++)
            {
                double dy=(coord[j]-y)/ry;
                int start=Math.Max(left,rows[j].SpotFirst),end=Math.Min(right+1,rows[j].SpotEnd);
                for(int z=start,i=j*Side+start;z<end;z++,i++)
                {
                    double dx=(coord[z]-x)/rx,d=dx*dx+dy*dy;
                    if(d>=1)continue;
                    double power=hollow? Sat(1-Math.Abs(d-.58)*2.45) : (1-d)*(1-d);
                    Pixels[i]=Mix(Pixels[i],tint,(int)(alpha*power));
                }
            }
        }

        const double TrailRadius=33.68, TrailLength=2*Pi/3;
        struct RimPoint
        {
            public int Index;
            public float Angle, Distance;
            public byte Glow;
        }
        // The glass and its opaque interior each form one span per row.
        // Position comes from the span and shared axes, not each sample.
        struct LensRow
        {
            public int First,End,SpotFirst,SpotEnd;
        }
        struct LensPoint
        {
            public float Zoom;
            public int Glass;
            public byte Water,Mist,Mask;
        }
        readonly RimPoint[] rim;
        readonly LensPoint[] lens;
        readonly long[] spectrum=new long[257], pale=new long[257], flare=new long[257];
        int rimCount,lensCount;

        // Opaque lens layers have weights in [0,256]. Leaving 8 spare bits
        // between channels lets one pair of multiplies interpolate all three
        // channels with the same per-layer rounding as OrbRaster.Mix.
        [MethodImpl(MethodImplOptions.AggressiveInlining)]
        static long Pack(int rgb)
        {
            return ((rgb&0xff0000L)<<16)|((rgb&0xff00L)<<8)|(rgb&0xffL);
        }
        [MethodImpl(MethodImplOptions.AggressiveInlining)]
        static long Shade(long a,long b,int k)
        {
            return ((a*(256-k)+b*k)>>8)&0xff00ff00ffL;
        }
        [MethodImpl(MethodImplOptions.AggressiveInlining)]
        static int Unpack(long rgb)
        {
            return (int)(((rgb>>16)&0xff0000)|((rgb>>8)&0xff00)|(rgb&0xff));
        }

        static double Bell(double x) {return 1/(1+x*x);}
        static double Glow(double x,double y) {return 1/Sq(1+x*x+y*y);}
        static double S(double a,double b,double v)
        {
            double k=Sat((v-a)/(b-a));
            return k*k*(3-2*k);
        }
        static byte Alpha(double v){return (byte)(255*Sat(v)+.5);}

        void AddLensPoint(byte mask,double x,double y,double r)
        {
            if(lensCount==0)
            {
                for(int j=0;j<=256;j++)
                {
                    double s=j/256.0;
                    spectrum[j]=Pack(Grad(0xbd43ff,0x364dff,0x13e7ef,s));
                    pale[j]=Pack(Grad(0xffbfec,0xb4baff,0x93ffec,s));
                    flare[j]=Pack(Grad(0x53ffcd,0xcd62ff,0x31ccff,1-s));
                }
            }
            double lift=1-Math.Sqrt(Math.Max(0,1-r*r)), hi=-.62*x-.785*y;
            // Precompose the six stationary glass layers once per DPI change.
            int glass=0;
            double transmission=1;
            Coat(ref glass,ref transmission,0x193467,.64*S(1.11,.33,Sq(x/.922)+Sq(y/.497)));
            Coat(ref glass,ref transmission,0x050818,.67*S(.59,.99,r)*S(.2,-.84,hi)+.16*S(.45,1,r));
            Coat(ref glass,ref transmission,0x9eccff,.31*S(.32,1,hi)*S(1,.46,r)+.12*Glow((x+.34)*1.64,(y+.59)*2.1));
            Coat(ref glass,ref transmission,0x111251,.43*Bell((r-.99)*35));
            Coat(ref glass,ref transmission,0xb7eeff,(.10+.15*hi*hi)*Bell((r-.925)*19));
            Coat(ref glass,ref transmission,0xffffff,(.24+.67*hi*hi)*Bell((r-.975)*87));
            lens[lensCount++]=new LensPoint{
                Mask=mask, Zoom=(float)(.27*lift*lift),
                Glass=(glass&0xffffff)|((int)(256*(1-transmission))<<24),
                Water=Alpha(.42*S(.88,.53,r)), Mist=Alpha(S(.81,.47,r))
            };
        }

        static void Coat(ref int glass,ref double transmission,int tint,double opacity)
        {
            int alpha=Alpha(opacity);
            glass=Mix(glass,tint,alpha);
            transmission*=1-alpha/256.0;
        }

        void AddRimPoint(int i,double dx,double dy,double r)
        {
            // The raster is centered at the intersection of opposing pixel pairs.
            // Cache one semicircle. The other half is its exact 180 degree image.
            if(i>=Pixels.Length/2)return;
            double d=Math.Abs(r-TrailRadius);
            rim[rimCount++]=new RimPoint{
                Index=i,Angle=(float)Math.Atan2(dx,-dy),Distance=(float)d,
                Glow=Alpha(Bell(d*.85)*S(RimStart,32.35,r)*S(RimEnd,35.12,r))
            };
        }

        // Only hue differs between the two strokes. A shared head, circular cap,
        // width profile and envelope keep the tips diametrically opposite during
        // pointer movement and phase wrap.
        internal void Illuminate(OrbMotion motion)
        {
            double head=(motion.Phase*Tau/7.5+.50+.19*motion.X)%Tau;
            double gain=1+.13*motion.Hover;
            double radius=1.06+.07*motion.Hover;
            for(int j=0;j<rimCount;j++)
            {
                var pt=rim[j];
                double a=head-pt.Angle;
                if(a<0)a+=Tau;
                if(a>=Tau)a-=Tau;
                bool swap=a>=Pi;
                if(swap)a-=Pi;
                if(a>Pi-.17){a-=Pi;swap=!swap;}
                if(a>TrailLength)continue;
                double f=1-Math.Max(0,a)/TrailLength;
                double d=pt.Distance;
                double along=a*TrailRadius;
                double cap=along<0?Math.Sqrt(d*d+along*along):d;
                // Taper the actual stroke as well as its opacity. The long,
                // cool-colored tail stays legible at 100% Windows scaling.
                double width=.09+(radius-.09)*f;
                double cut=Sat((width-cap)*scale+.5);
                double taper=f*(1.76-.76*f);
                double bloom=taper*(a<0?Bell(along*.61):1);
                double headLight=Bell(along*.48)*S(-4.2,-.65,along)*S(TrailLength,.6,a);
                int halo=(int)(pt.Glow*(.65*bloom+.54*headLight)*gain);
                int body=(int)(256*cut*taper*gain);
                int hot=(int)(256*cut*Sat(1-a*2.38)*(.85+.15*motion.Hover)+124*headLight*Bell(d*1.05)*S(2.45,1.25,d));
                if(halo+body+hot==0)continue;
                int ice=Grad(0x1556ff,0x1ed3ff,0x96ffff,f*f);
                int lilac=Grad(0x4523ff,0x9a6dff,0xf3c2ff,f*f);
                int i=pt.Index,k=Pixels.Length-1-i;
                int blue=swap?k:i, purple=swap?i:k;
                Pixels[blue]=PaintTrail(Pixels[blue],0x00c1ff,ice,halo,body,hot);
                Pixels[purple]=PaintTrail(Pixels[purple],0x9c4fff,lilac,halo,body,hot);
            }
        }
        static int PaintTrail(int p,int haloColor,int stroke,int glow,int opacity,int highlight)
        {
            p=OverPixel(p,haloColor,glow);
            p=OverPixel(p,stroke,opacity);
            return OverPixel(p,0xffffff,highlight);
        }

        // Keep size and pulse cadence independent of position and color.
        struct Star
        {
            public readonly double Phase,Speed,Radius,Sin,Cos;
            public Star(double size,double phase,double period)
            {
                Radius=size;
                Phase=phase;
                Speed=2*Pi/period;
                Cos=Math.Cos(.27*Math.Sin(phase*7));
                Sin=Math.Sin(.27*Math.Sin(phase*7));
            }
        }
        const double StarScale=1.5;
        internal const int StarCount=13;
        static readonly Star[] StarsOnRim=new Star[StarCount]{
            new Star(3.65,.18,3.68), new Star(1.14,2.48,2.31),
            new Star(1.47,4.9,3.24),new Star(3.2,2.89,4.13),
            new Star(1.13,.21,2.9),new Star(2.05,4.8,3.73),
            new Star(1.15,1.42,2.65),new Star(3.18,.95,3.01),
            new Star(1.36,4.37,2.53),new Star(1.54,1.3,3.43),
            new Star(2.77,4.25,4.24),new Star(1.18,.8,2.35),
            new Star(1.81,2.53,3.36)
        };
        static readonly int[] StarPalette={
            0x00daff,0x217bff,0x784cff,0xc345ff,0xff38bb,0x944aff,0x4190ff,0x00e1d4
        };
        // Seed once. Use animation time rather than random values per frame:
        // a hidden or paused widget resumes exactly where it stopped.
        static readonly double SkyOffset=new Random().NextDouble()*Tau;
        internal static void SampleStar(int index,double seconds,out double x,out double y,
            out int color,out double visibility)
        {
            var star=StarsOnRim[index];
            double life=(seconds*2.28+index+.22*Math.Sin(star.Phase+SkyOffset))/StarCount;
            double cycle=Math.Floor(life), age=life-cycle;
            visibility=S(0,.115,age)*S(1,.87,age);

            // Spread simultaneous births around the entire dial. A new position
            // is chosen only at zero opacity, never during visible movement.
            double serial=cycle*StarCount-index;
            double seed=SkyOffset+serial*2.173+star.Phase;
            double angle=SkyOffset+serial*(Tau*7/17+.006)
                +.081*Math.Cos(seed)+.149*Math.Sin(age*4.12+seed)
                +.072*Math.Sin(seconds*.81+index*.73);
            double distance=40.9+1.31*Math.Sin(seed+age*5.7)+.57*Math.Cos(seconds*1.36+seed);
            x=distance*Math.Sin(angle);
            y=-distance*Math.Cos(angle);

            double hue=seed*1.63+age*(3.71+.88*Math.Sin(seed))+.19*Math.Sin(seconds*1.4+seed);
            double segment=Math.Floor(hue);
            int first=(int)(segment-StarPalette.Length*Math.Floor(segment/StarPalette.Length));
            color=Mix(StarPalette[first],StarPalette[(first+1)%StarPalette.Length],
                (int)(256*S(0,1,hue-segment)));
        }
        static int OverPixel(int p,int color,int a)
        {
            if(a<=0)return p;
            if(a>=256)return Opaque|color;
            int alpha=(int)((uint)p>>24);
            int outAlpha=alpha+(((255-alpha)*a+127)>>8);
            return (outAlpha<<24)|(Mix(p,color,a)&0xffffff);
        }
        void Twinkle(OrbMotion motion)
        {
            double entry=motion.Entry<1.2 ? Math.Sin(motion.Entry*Pi/1.2) : 0;
            for(int index=0;index<StarCount;index++)
            {
                var star=StarsOnRim[index];
                double rx,ry,visibility;
                int tint;
                SampleStar(index,motion.Phase,out rx,out ry,out tint,out visibility);
                if(visibility<=.001)continue;
                double clock=motion.Phase*star.Speed+star.Phase;
                double pulse=Sq(.5+.5*Math.Cos(clock+.28*Math.Sin(.71*clock)));
                double light=visibility*(.33+.83*pulse+.13*motion.Hover+.17*entry);
                double length=StarScale*star.Radius*(.67+.52*pulse+.12*motion.Hover+.11*entry);
                double width=Math.Max(.39*unit,.12*length);
                double spot=Math.Max(.54*unit,.23*length);
                double reach=1.65*length+unit;
                double sx=C+rx,sy=C+ry;
                int first=Math.Max(0,unscaled(sx-reach)),last=Math.Min(Side-1,unscaled(sx+reach));
                int start=Math.Max(0,unscaled(sy-reach)),stop=Math.Min(Side-1,unscaled(sy+reach));
                for(int y=start;y<=stop;y++)
                {
                    double dy=coord[y]-sy;
                    for(int x=first,i=y*Side+x;x<=last;x++,i++)
                    {
                        double dx=coord[x]-sx,d2=dx*dx+dy*dy;
                        if(d2>=reach*reach)continue;
                        double envelope=S(36.4*36.4,38.4*38.4,Sq(rx+dx)+Sq(ry+dy));
                        if(envelope<=0)continue;
                        double u=Math.Abs(dx*star.Cos+dy*star.Sin),v=Math.Abs(dy*star.Cos-dx*star.Sin);
                        double cross=0;
                        if(star.Radius>1.6)
                        {
                            double q=Math.Max(u,v)/length;
                            double thin=Math.Min(u,v)/(width*(1-.54*Sat(q)));
                            cross=Bell(thin*1.24)*S(1.16,.02,q);
                        }
                        double margin=Math.Min(Math.Min(x,Side-1-x),Math.Min(y,Side-1-y))*unit;
                        double power=light*envelope*S(0,1.5,margin);
                        double glow=S(reach*reach,.47*reach*reach,d2)/Sq(1+d2/Sq(length*.69));
                        double point=1/Sq(1+d2/Sq(spot));
                        int p=OverPixel(Pixels[i],tint,(int)(power*(244*glow+205*cross)));
                        Pixels[i]=OverPixel(p,0xffffff,(int)(power*(374*point+211*cross)));
                    }
                }
            }
        }

        internal static double LevelY(double amount){return C+R-2*R*amount;}
        protected override void Animate(OrbMotion m,double amount)
        {
            Illuminate(m);
            Twinkle(m);
            double t=m.Phase, px=m.X, py=m.Y;
            double level=(LevelY(amount)-C)/R;
            double amp=Math.Min(1,Math.Min(amount,1-amount)*14)*(1+m.Hover*.45);
            for(int x=unscaled(8);x<=unscaled(64);x++)
            {
                double u=(coord[x]-C)/R;
                front[x]=level+amp*(.071*Math.Sin(u*3.35+t*1.7)+.023*Math.Sin(u*6-t*1.16)+m.Tilt*u/R);
            }

            // Compute harmonics via angle addition. There are no trigonometric
            // calls in the inner loop, including during the pointer sweep.
            double a0=Math.Sin(.94*t),a1=Math.Cos(1.01*t),a2=Math.Sin(.73*t+.2),a3=Math.Cos(1.26*t+.45);
            double m11=1-.065*a1,m12=.21*a2,m21=.18*a0,m22=1+.053*a3;
            double w1=Math.Sin(1.51*t),w2=Math.Cos(1.51*t);
            double b1=.116*Math.Sin(.81*t),b2=.116*Math.Cos(.81*t);
            double c1=.102*Math.Cos(1.19*t),c2=.102*Math.Sin(1.19*t);
            double h1=.126*Math.Cos(.5-1.08*t),h2=.126*Math.Sin(.5-1.08*t);
            double s1=128*Math.Cos(.3-.83*t),s2=128*Math.Sin(.3-.83*t);
            double shift=.05*a0+.094*px;
            double pulse=m.Entry<1.12 ? 97*Math.Sin(m.Entry*Pi/1.12) : 0;
            double scan=pulse>0 ? 1.6*Math.Cos(m.Entry*Pi/1.12) : 0;
            for(int row=0,sample=0;row<Side;row++)
            for(int col=rows[row].First,end=rows[row].End,i=row*Side+col;col<end;col++,sample++,i++)
            {
                var pt=lens[sample];
                double x=axis[col],y=axis[row];
                double X=x*(1+pt.Zoom)-px*.075*(1-pt.Zoom*3.7);
                double Y=y*(1+pt.Zoom)-py*.082*(1-pt.Zoom*3.7);
                double u=X*m11+Y*m12, v=Y*m22+X*m21;
                double r=Math.Sqrt(u*u+v*v);
                if(r<.000001){u=1;v=0;}else{double inv=1/r;u*=inv;v*=inv;}
                double cos2=u*u-v*v,sin2=2*u*v;
                double cos3=cos2*u-sin2*v,sin3=sin2*u+cos2*v;
                double w=sin3*w2+cos3*w1;
                double a=r-.78+sin2*b2-cos2*b1+.05*w;
                double c=r-.794-cos2*c1+sin2*c2-.052*w;
                double h=r-.725+cos3*h1-sin3*h2;
                int s=(int)(128.5+v*s1+u*s2);
                long rgb=Shade(Pack(0x0a0a2c),Pack(0x170562),(int)(154*Bell((X*X+Y*Y-.66)*3.7)));
                rgb=Shade(rgb,Pack(0x3728bd),(int)(95*Glow((X+.57)*1.8,(Y+.55)*2.35)));
                rgb=Shade(rgb,spectrum[s],(int)(233*Bell(6.6*a)));
                rgb=Shade(rgb,spectrum[s],(int)(225*Bell(14*a)));
                rgb=Shade(rgb,pale[s],(int)(241*Bell(34*a)));
                rgb=Shade(rgb,Pack(0xffffff),(int)(220*Bell(100*a)));
                rgb=Shade(rgb,flare[s],(int)(159*Bell(9.7*c)));
                rgb=Shade(rgb,flare[s],(int)(223*Bell(27*c)));
                rgb=Shade(rgb,Pack(0xfff9ff),(int)(230*Bell(109*c)));
                rgb=Shade(rgb,Pack(0xa685ff),(int)(100*Bell(20*h)));
                rgb=Shade(rgb,Pack(0xfff7ff),(int)(189*Bell(135*h)));
                rgb=Shade(rgb,Pack(0x4d22ff),(int)(108*Glow(5*(X+.48+.22*a1),4*(Y-.62))));
                if(amount>0 && pt.Water>0)
                {
                    double f=y-front[col];
                    rgb=Shade(rgb,Pack(0x0065d6),(int)(pt.Water*S(-.03,.035,f)));
                    rgb=Shade(rgb,Pack(0x78caff),(int)(pt.Mist*.5*Bell(f*18)));
                    rgb=Shade(rgb,Pack(0xb5feff),(int)(pt.Mist*.48*Bell(f*74)));
                }
                int p=Composite(Unpack(rgb),pt.Glass,256-(int)((uint)pt.Glass>>24));
                if (y<-.23)
                {
                    double gx=.87*x-.49*y,gy=.49*x+.87*y;
                    // A foreshortened reflection follows the convex surface.
                    double ax=gx-shift+.045, ay=gy+.74-.04*py;
                    double cap=Sq(ax/.506)+Sq((ay-.495*ax*ax)/.137);
                    p=Mix(p,0xe5f5ff,(int)((60*S(1.4,.18,cap)+53*S(1.04,.92,cap))*S(-.25,-.48,y)));
                    p=Mix(p,0xffffff,(int)(255*Glow((ax+.113)*5.1,(ay-.495*ax*ax+.061)*26)));
                    double lineTop=ay-.495*ax*ax+.057;
                    p=Mix(p,0xffffff,(int)(232*Bell(lineTop*55)*Glow((ax+.055)*3.61,0)));
                    p=Mix(p,0xffffff,(int)(136*Glow((gx-shift)*1.61,(gy+.83-.058*py)*6.3)));
                    double spec=Bell((gy+.835-.56*Sq(gx-.02)-py*.052)*64);
                    p=Mix(p,0xffffff,(int)(233*spec*Glow((gx-shift)*2.15,0)));
                    p=Mix(p,0xffffff,(int)(187*Glow((gx-.024-shift)*8.3,(gy+.834-.052*py)*21)));
                }
                if(y>.2)
                {
                    double line=y-.881+.61*x*x-.016*a2;
                    p=Mix(p,0x3bb7ff,(int)(122*Bell(line*17)*Glow((x-.24)*1.9,0)));
                    p=Mix(p,0xf3feff,(int)(233*Bell(line*64)*Glow((x-.35+.12*a3)*2.49,0)));
                }
                if(x>.48)
                {
                    double rimLine=x-.908+.57*y*y+.013*py;
                    p=Mix(p,0xb7eeff,(int)(182*Glow(rimLine*16,(y+.13+.09*a2)*2.92)));
                    p=Mix(p,0xeeffff,(int)(197*Glow(rimLine*45,(y+.195+.04*a2)*6.1)));
                }
                if(pulse>0)p=Mix(p,0xe3feff,(int)(pulse*Bell((x+.28*y+scan)*6)*S(.08,.85,x*x+y*y)));
                Pixels[i]=Mix(Pixels[i],p|Opaque,pt.Mask+1);
            }
            for(int j=0;j<16;j++)
            {
                double angle=2.4*j+t*(.11+.04*(j%3));
                double r=R*(.78+.129*Math.Sin(j*4.7+1.41*t));
                double s=.6+.37*Math.Sin(j*9.2+2.48*t);
                double x=C+r*Math.Cos(angle),y=C+r*Math.Sin(angle);
                Spot(x,y,3.6*s,3.6*s,0xc9d5ff,147);
                Spot(x,y,1.02*s,1.02*s,0xffffff,242);
            }
        }
    }
}
