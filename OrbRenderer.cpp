// Native macOS port of the Windows OrbArt.cs and Neon.cs pixel renderer.
// Coordinates in the renderer are y-down. A 72-unit dial scales to 82 points
// inside a transparent 112-point square. AppKit draws the readout separately.
#include "OrbRenderer.h"
#include <algorithm>
#include <cmath>
#include <cstdlib>
#include <vector>

namespace {
constexpr double Pi = 3.14159265358979323846;
using Pixel = uint32_t;
using std::min;
using std::max;
using std::abs;
using std::sin;
using std::cos;
using std::exp;
using std::sqrt;
using std::floor;
using std::atan2;
// The same time-based spring runs at any desktop refresh rate.
struct OrbMotion
{
    double Phase=0, X=0, Y=0, Tilt=0, Hover=0;
    double px=0, py=0, velocity=0, entered = -10;
    bool Inside=false;
    double Entry() const { return Phase-entered; }
    void Pointer(bool inside, double x, double y)
    {
        if (inside && !Inside && Entry() > 1.05) entered = Phase;
        Inside = inside;
        px = inside ? x : 0;
        py = inside ? y : 0;
    }
    void Reset(bool restart)
    {
        if (restart) Phase = 0;
        entered = -10;
        Inside = false;
        Hover = X = Y = Tilt = velocity = px = py = 0;
    }
    void Step(double dt)
    {
        dt = min(.05, max(0.0,dt));
        Phase += dt;
        constexpr double decay = 4.6, omega = 7.6707235643;
        double target = px*3.6, offset = Tilt-target;
        double a = exp(-decay*dt), c = a*cos(omega*dt), s = a*sin(omega*dt)/omega;
        Tilt = target + offset*c + (velocity+decay*offset)*s;
        velocity = velocity*c - (decay*velocity+80*offset)*s;
        double k = 1-exp(-8*dt);
        X += (px-X)*k;
        Y += (py-Y)*k;
        Hover += ((Inside ? 1 : 0)-Hover)*k;
    }
};
} // namespace

struct OrbRenderer {
    static constexpr double C=36, R=26.5;
    static constexpr Pixel Opaque=0xff000000u;
    static constexpr double Zoom=82.0/72.0, Padding=15/Zoom;
    static constexpr double Track=33.5/Zoom, HalfWidth=WEEKLY_RING_WIDTH/(2*Zoom);
    static constexpr double HalfTrack=WEEKLY_TRACK_WIDTH/(2*Zoom);
    const int Side;
    const double scale, unit;
    struct OverlayPixel { int index; Pixel color; };
    std::vector<Pixel> Pixels, dial;
    std::vector<OverlayPixel> overlay;
    std::vector<float> axis;
    std::vector<double> coord, front;
    struct Span { int first, last; };
    std::vector<Span> spotBounds;
    OrbMotion motion;
    double fraction=0;
    int unscaled(double logical) const { return int(std::nearbyint((logical+Padding)*scale-.5)); }
    static double Sat(double a) {return std::clamp(a,0.0,1.0);}
    static Pixel Mix(Pixel a, Pixel b, int k) {
        if (k <= 0) return a;
        if (k >= 256) return b;
        Pixel rb=(a&0xff00ff)*(256-k)+(b&0xff00ff)*k;
        Pixel g=(a&0xff00)*(256-k)+(b&0xff00)*k;
        return Opaque | ((rb>>8)&0xff00ff) | ((g>>8)&0xff00);
    }
    // The opaque lens blends many layers per pixel. Keep RGB in separate
    // 16-bit lanes so a single weighted sum interpolates all three. With
    // weights in [0,256] no channel can overflow before the shift by eight.
    struct LensColor {
        static constexpr uint64_t Mask=0xff00ff00ff;
        uint64_t lanes;
        constexpr LensColor(Pixel p=0)
            : lanes((uint64_t(p&0xff0000)<<16) | ((p&0xff00)<<8) | (p&0xff)) {}
        void blend(LensColor tint,int k) {
            lanes=((lanes*(256-k)+tint.lanes*k)>>8)&Mask;
        }
        void applyGlass(Pixel glass) {
            // As in Composite(), the foreground is already premultiplied.
            lanes=(((lanes*(256-(glass>>24)))>>8)&Mask)+LensColor(glass).lanes;
        }
        Pixel pixel() const {
            return Opaque | Pixel(((lanes>>16)&0xff0000) | ((lanes>>8)&0xff00) | (lanes&0xff));
        }
    };
    static Pixel Grad(Pixel a,Pixel b,Pixel c,double t) {
        return t<.52 ? Mix(a,b,int(t*492.31)) : Mix(b,c,int((t-.52)*533.33));
    }
    explicit OrbRenderer(int side)
        : Side(side), scale(side*Zoom/112), unit(1/scale), Pixels(side*side),
          dial(side*side), axis(side), coord(side), front(side), spotBounds(side,{side,-1}) {
        for(int i=0;i<Side;i++) {
            coord[i]=(i+.5)*unit-Padding;
            axis[i]=float((coord[i]-C)/R);
        }
        // A pixel spans <0.8px from center to corner. Bound the expanded
        // lens and half-rim by area to avoid oversized per-pixel tables.
        lens.reserve(size_t(Pi*Sq(R*scale+1.8)));
        rows.reserve(side);
        rim.reserve(size_t(.5*Pi*(Sq(RimEnd*scale+.8)-Sq(RimStart*scale-.8))));
        overlay.reserve(size_t(2*Pi*Track*scale*(2*HalfWidth*scale+1.6)));
        BuildShell();
    }
    void BuildShell()
    {
        for (int y=0;y<Side;y++)
        {
            double dy=coord[y]-C;
            double sideWeight=S(.68,.17,abs(dy/R));
            int first=Side,last=-1;
            Pixel glass=Grad(0x1b2953,0x0a102a,0x18284b,coord[y]/72.0);
            Pixel border=Grad(0x93b9ff,0x424a96,0x68a0eb,coord[y]/72.0);
            for (int x=0;x<Side;x++)
            {
                int i=y*Side+x;
                double dx=coord[x]-C, r=sqrt(dx*dx+dy*dy);
                double distance=sqrt(dx*dx+(dy-2.4)*(dy-2.4))-33;
                int alpha=(int)(117*exp(-.017*max(0.0,distance)*max(0.0,distance)));
                Pixel color=(Pixel(alpha)<<24)|((18*alpha>>8)<<8)|(37*alpha>>8);
                if (r<36+unit)
                {
                    // Fixed glass bevel, lit from the upper left. The inner
                    // recess separates the scale from the rotating light.
                    double light=(-.53*dx-.848*dy)/36.0;
                    double hi=S(.48,.99,light);
                    Pixel baseColor=Mix(glass,0x020726,(int)(177*Bell((r-30)*.85)));
                    baseColor=Mix(baseColor,0x8cb1ed,(int)(68*hi*Bell((r-32.7)*.86)));
                    baseColor=Mix(baseColor,0xf2fcff,(int)(57*hi*Bell((r-34.45)*2.5)));
                    baseColor=Mix(baseColor,0x6999ff,(int)(59*S(-.28,-.92,light)*Bell((r-34.8)*1.91)));
                    baseColor=Mix(baseColor,border,(int)(215*Sat((r-35.21)*scale+.5)*Sat((35.92-r)*scale+.5)));
                    baseColor=Mix(baseColor,0xdaedff,(int)(141*hi*Bell((r-35.51)*3)));
                    baseColor=Mix(baseColor,0xb3e5ff,(int)(131*S(.29,.78,light)*Bell((r-27.45)*1.75)));
                    baseColor=Mix(baseColor,0x030617,(int)(172*S(.21,-.72,light)*Bell((r-27.5)*1.63)));
                    int edge=(int)(255*Sat((36-r)*scale+.5));
                    Pixel mixed=Mix(0x011225,baseColor,edge);
                    int a=edge+((255-edge)*alpha>>8);
                    color=(Pixel(a)<<24) | (Mix(0,mixed,a)&0xffffff);
                    if (r<R+unit)
                    {
                        uint8_t coverage=uint8_t(255*Sat((R-r)*scale+.5));
                        if(coverage>=200) {
                            auto &span=spotBounds[y];
                            span.first=min(span.first,x);
                            span.last=x;
                        }
                        first=min(first,x);
                        last=x;
                        AddLensPoint(dx/R,dy/R,r/R,sideWeight,coverage);
                        color=Mix(color,0x061637,(int)(84*Sat(1-abs(r-R))));
                    }
                }
                if(r>=RimStart && r<=RimEnd) AddRimPoint(i,dx,dy,r);
                dial[i]=color;
            }
            if(first<=last) rows.push_back({y,first,last,float(1-.71*sideWeight)});
        }
    }

    // Cache the slow-changing arc and time marker.
    double lastArc=-2,lastExpected=-2;
    void Set(double percent,double expected,bool valid)
    {
        double actual = valid ? percent : -1;
        fraction=Sat(actual*.01);
        if(actual==lastArc && expected==lastExpected) return;
        lastArc=actual; lastExpected=expected;
        // Only the thin track, arc and two markers cover pixels. Keep
        // their samples rather than an entire transparent second image.
        overlay.clear();
        double a=actual*Pi/50, b=expected*Pi/50;
        double ex=Track*sin(a),ey=-Track*cos(a);
        double mx=Track*sin(b),my=-Track*cos(b);
        for(int y=0;y<Side;y++)
        {
            double dy=coord[y]-C;
            Pixel ring=Grad(0xb5ffe0,0x44f9c0,0x13d6c4,(coord[y]-6)/60);
            for(int x=0;x<Side;x++)
            {
                int i=y*Side+x;
                double dx=coord[x]-C;
                double r=sqrt(dx*dx+dy*dy);
                if(r<23 || r>35.4) continue;
                int alpha=(int)(144*Sat((HalfTrack-abs(r-Track))*scale+.5));
                Pixel p=Mix(0,0x486393,alpha);
                if(actual>0)
                {
                    double angle=atan2(dx,-dy);
                    if(angle<0) angle+=2*Pi;
                    double distance=abs(r-Track);
                    if(angle>a) distance=sqrt(min(dx*dx+(dy+Track)*(dy+Track),(dx-ex)*(dx-ex)+(dy-ey)*(dy-ey)));
                    Over(p,alpha,ring,(int)(256*Sat((HalfWidth-distance)*scale+.5)));
                }
                if(valid)
                {
                    double md=sqrt((dx-mx)*(dx-mx)+(dy-my)*(dy-my));
                    Over(p,alpha,0xffca61,(int)(256*Sat((3.0/Zoom-md)*scale+.5)));
                }
                // The tip belongs to the clockwise end of the actual arc.
                // Paint it last so coincident markers remain distinguishable.
                if(actual>0)
                {
                    double tip=sqrt(Sq(dx-ex)+Sq(dy-ey));
                    Over(p,alpha,0xffffff,(int)(256*Sat((1.8/Zoom-tip)*scale+.5)));
                }
                if(alpha) overlay.push_back({i,(Pixel(min(255,alpha))<<24)|(p&0xffffff)});
            }
        }
    }
    static void Over(Pixel &p,int &alpha,Pixel color,int amount)
    {
        p=Mix(p,color,amount);
        alpha+=((256-alpha)*amount)>>8;
    }
    // Moving reflections and bubbles touch only their own small bounding boxes.
    void Spot(double x,double y,double rx,double ry,int tint,int alpha,bool hollow=false)
    {
        int left=max(0,unscaled(x-rx)), right=min(Side-1,unscaled(x+rx));
        int from=max(0,unscaled(y-ry)), to=min(Side-1,unscaled(y+ry));
        for(int j=from;j<=to;j++)
        {
            double dy=(coord[j]-y)/ry;
            int start=max(left,spotBounds[j].first), stop=min(right,spotBounds[j].last);
            for(int z=start,i=j*Side+start;z<=stop;z++,i++)
            {
                double dx=(coord[z]-x)/rx,d=dx*dx+dy*dy;
                if(d>=1)continue;
                double power=hollow? Sat(1-abs(d-.58)*2.45) : (1-d)*(1-d);
                Pixels[i]=Mix(Pixels[i],tint,(int)(alpha*power));
            }
        }
    }
    void Render(const OrbMotion &m)
    {
        RenderFace(m,fraction);
        for(const auto &sample : overlay)
        {
            int remain=255-int(sample.color>>24);
            Pixel &dest=Pixels[sample.index];
            dest=remain ? Composite(dest,sample.color,remain) : sample.color;
        }
    }

    static Pixel Composite(Pixel p,Pixel src,int remain)
    {
        Pixel under=(((p&0xff00ff)*remain>>8)&0xff00ff) | (((p&0xff00)*remain>>8)&0xff00);
        return Opaque | (under+(src&0xffffff));
    }

    static constexpr double RimStart=31.55, RimEnd=38.5, Tau=2*Pi;
    static constexpr double TrailRadius=33.68, TrailLength=2*Pi/3;
    struct RimPoint { int Index; float Angle,Distance; uint8_t Glow; };
    // Each scanline crosses the round lens just once. Share the y coordinate
    // and side weight instead of storing them at every pixel.
    struct LensRow { int y, first, last; float sideWeight; };
    std::vector<LensRow> rows;
    struct LensPoint {
        float Zoom,RadialOffset;
        Pixel Glass;
        uint8_t Water,Mist,Alpha;
    };
    std::vector<RimPoint> rim;
    std::vector<LensPoint> lens;
    LensColor spectrum[257],pale[257],flare[257];
    static double Sq(double v) {return v*v;}
    static double Bell(double x) {return 1/(1+x*x);}
    static double Glow(double x,double y) {return 1/Sq(1+x*x+y*y);}
    static double S(double a,double b,double v)
    {
        double k=Sat((v-a)/(b-a));
        return k*k*(3-2*k);
    }
    static uint8_t Alpha(double v){return (uint8_t)(255*Sat(v)+.5);}

    void AddLensPoint(double x,double y,double r,double sideWeight,uint8_t alpha)
    {
        if(lens.empty())
        {
            for(int j=0;j<=256;j++)
            {
                double s=j/256.0;
                spectrum[j]=Grad(0xff127f,0x5721ff,0x01cfff,s);
                pale[j]=Grad(0xffad6b,0xd3acff,0x64fff9,s);
                flare[j]=Grad(0xff9222,0xff25c5,0x28edff,1-s);
            }
        }
        double lift=1-sqrt(max(0.0,1-r*r)), hi=-.62*x-.785*y;
        // Precompose the six stationary glass layers once per DPI change.
        Pixel glass=0;
        double transmission=1;
        Coat(glass,transmission,0x1d2f61,.59*S(1.11,.33,Sq(x/.922)+Sq(y/.497)));
        Coat(glass,transmission,0x050818,.67*S(.59,.99,r)*S(.2,-.84,hi)+.16*S(.45,1,r));
        Coat(glass,transmission,0xaccdff,.39*S(.32,1,hi)*S(1,.46,r)+.14*Glow((x+.34)*1.64,(y+.59)*2.1));
        Coat(glass,transmission,0x111251,.43*Bell((r-.99)*35));
        Coat(glass,transmission,0xb7eeff,(.10+.15*hi*hi)*Bell((r-.925)*19));
        Coat(glass,transmission,0xffffff,(.24+.67*hi*hi)*Bell((r-.975)*87));
        // Keep the original vertical folds, compress only the part near the
        // ends of the centered readout. Cache these terms at backing-scale changes.
        lens.push_back({float(.27*lift*lift),float(.99*sideWeight*(r-.901)),
            (glass&0xffffff)|(Pixel(256*(1-transmission))<<24),
            Alpha(.42*S(.88,.53,r)),Alpha(S(.81,.47,r)),alpha});
    }

    static void Coat(Pixel &glass,double &transmission,Pixel tint,double opacity)
    {
        int alpha=Alpha(opacity);
        glass=Mix(glass,tint,alpha);
        transmission*=1-alpha/256.0;
    }

    void AddRimPoint(int i,double dx,double dy,double r)
    {
        // The raster is centered at the intersection of opposing pixel pairs.
        // Cache one semicircle. The other half is its exact 180 degree image.
        if(i>=(Side*Side)/2)return;
        double d=abs(r-TrailRadius);
        rim.push_back({i,float(atan2(dx,-dy)),float(d),
            Alpha(Bell(d*.85)*S(RimStart,32.35,r)*S(RimEnd,35.12,r))});
    }

    // Only hue differs between the two strokes. A shared head, circular cap,
    // width profile and envelope keep the tips diametrically opposite during
    // pointer movement and phase wrap.
    void Illuminate(const OrbMotion &motion)
    {
        double head=std::fmod(motion.Phase*Tau/7.5+.50+.19*motion.X,Tau);
        double gain=1+.13*motion.Hover;
        double radius=1.06+.07*motion.Hover;
        for(const auto &pt : rim)
        {
            double a=head-pt.Angle;
            if(a<0)a+=Tau;
            if(a>=Tau)a-=Tau;
            bool swap=a>=Pi;
            if(swap)a-=Pi;
            if(a>Pi-.17){a-=Pi;swap=!swap;}
            if(a>TrailLength)continue;
            double f=1-max(0.0,a)/TrailLength;
            double d=pt.Distance;
            double along=a*TrailRadius;
            double cap=along<0?sqrt(d*d+along*along):d;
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
            Pixel ice=body?Grad(0x1556ff,0x1ed3ff,0x96ffff,f*f):0;
            Pixel lilac=body?Grad(0x4523ff,0x9a6dff,0xf3c2ff,f*f):0;
            int i=pt.Index,k=(Side*Side)-1-i;
            int blue=swap?k:i, purple=swap?i:k;
            Pixels[blue]=PaintTrail(Pixels[blue],0x00c1ff,ice,halo,body,hot);
            Pixels[purple]=PaintTrail(Pixels[purple],0x9c4fff,lilac,halo,body,hot);
        }
    }
    static Pixel PaintTrail(Pixel p,Pixel haloColor,Pixel stroke,int glow,int opacity,int highlight)
    {
        p=OverPixel(p,haloColor,glow);
        p=OverPixel(p,stroke,opacity);
        return OverPixel(p,0xffffff,highlight);
    }

    // Keep size and pulse cadence independent of position and color.
    struct Star
    {
        double Phase,Speed,Radius,Sin,Cos;
        Star(double size,double phase,double period)
        {
            Radius=size;
            Phase=phase;
            Speed=2*Pi/period;
            Cos=cos(.27*sin(phase*7));
            Sin=sin(.27*sin(phase*7));
        }
    };
    static constexpr double StarScale=1.5;
    static constexpr int StarCount=13;
    inline static const Star StarsOnRim[StarCount]={
        Star(3.65,.18,3.68), Star(1.14,2.48,2.31),
        Star(1.47,4.9,3.24),Star(3.2,2.89,4.13),
        Star(1.13,.21,2.9),Star(2.05,4.8,3.73),
        Star(1.15,1.42,2.65),Star(3.18,.95,3.01),
        Star(1.36,4.37,2.53),Star(1.54,1.3,3.43),
        Star(2.77,4.25,4.24),Star(1.18,.8,2.35),
        Star(1.81,2.53,3.36)
    };
    static constexpr Pixel StarPalette[]={
        0x00daff,0x217bff,0x784cff,0xc345ff,0xff38bb,0x944aff,0x4190ff,0x00e1d4
    };
    // Seed once. Use animation time rather than random values per frame:
    // a hidden or paused widget resumes exactly where it stopped.
    const double SkyOffset=arc4random()*(Tau/4294967296.0);
    void SampleStar(int index,double seconds,double &x,double &y,
        Pixel &color,double &visibility) const
    {
        const auto &star=StarsOnRim[index];
        double life=(seconds*2.28+index+.22*sin(star.Phase+SkyOffset))/StarCount;
        double cycle=floor(life), age=life-cycle;
        visibility=S(0,.115,age)*S(1,.87,age);

        // Spread simultaneous births around the entire dial. A new position
        // is chosen only at zero opacity, never during visible movement.
        double serial=cycle*StarCount-index;
        double seed=SkyOffset+serial*2.173+star.Phase;
        double angle=SkyOffset+serial*(Tau*7/17+.006)
            +.081*cos(seed)+.149*sin(age*4.12+seed)
            +.072*sin(seconds*.81+index*.73);
        double distance=40.9+1.31*sin(seed+age*5.7)+.57*cos(seconds*1.36+seed);
        x=distance*sin(angle);
        y=-distance*cos(angle);

        double hue=seed*1.63+age*(3.71+.88*sin(seed))+.19*sin(seconds*1.4+seed);
        double segment=floor(hue);
        int first=(int)(segment-8*floor(segment/8));
        color=Mix(StarPalette[first],StarPalette[(first+1)%8],
            (int)(256*S(0,1,hue-segment)));
    }
    static Pixel OverPixel(Pixel p,Pixel color,int a)
    {
        if(a<=0)return p;
        if(a>=256)return Opaque|color;
        int alpha=(int)((uint32_t)p>>24);
        int outAlpha=alpha+(((255-alpha)*a+127)>>8);
        return (Pixel(outAlpha)<<24)|(Mix(p,color,a)&0xffffff);
    }
    void Twinkle(const OrbMotion &motion)
    {
        double entry=motion.Entry()<1.2 ? sin(motion.Entry()*Pi/1.2) : 0;
        for(int index=0;index<StarCount;index++)
        {
            const auto &star=StarsOnRim[index];
            double rx,ry,visibility;
            Pixel tint;
            SampleStar(index,motion.Phase,rx,ry,tint,visibility);
            if(visibility<=.001)continue;
            double clock=motion.Phase*star.Speed+star.Phase;
            double pulse=Sq(.5+.5*cos(clock+.28*sin(.71*clock)));
            double light=visibility*(.33+.83*pulse+.13*motion.Hover+.17*entry);
            double length=StarScale*star.Radius*(.67+.52*pulse+.12*motion.Hover+.11*entry);
            double width=max(.39*unit,.12*length);
            double spot=max(.54*unit,.23*length);
            double reach=1.65*length+unit;
            double sx=C+rx,sy=C+ry;
            int first=max(0,unscaled(sx-reach)),last=min(Side-1,unscaled(sx+reach));
            int start=max(0,unscaled(sy-reach)),stop=min(Side-1,unscaled(sy+reach));
            for(int y=start;y<=stop;y++)
            {
                double dy=coord[y]-sy;
                for(int x=first,i=y*Side+x;x<=last;x++,i++)
                {
                    double dx=coord[x]-sx,d2=dx*dx+dy*dy;
                    if(d2>=reach*reach)continue;
                    double envelope=S(36.4*36.4,38.4*38.4,Sq(rx+dx)+Sq(ry+dy));
                    if(envelope<=0)continue;
                    double u=abs(dx*star.Cos+dy*star.Sin),v=abs(dy*star.Cos-dx*star.Sin);
                    double cross=0;
                    if(star.Radius>1.6)
                    {
                        double q=max(u,v)/length;
                        double thin=min(u,v)/(width*(1-.54*Sat(q)));
                        cross=Bell(thin*1.24)*S(1.16,.02,q);
                    }
                    double margin=min(min(x,Side-1-x),min(y,Side-1-y))*unit;
                    double power=light*envelope*S(0,1.5,margin);
                    double glow=S(reach*reach,.47*reach*reach,d2)/Sq(1+d2/Sq(length*.69));
                    double point=1/Sq(1+d2/Sq(spot));
                    Pixel p=OverPixel(Pixels[i],tint,(int)(power*(244*glow+205*cross)));
                    Pixels[i]=OverPixel(p,0xffffff,(int)(power*(374*point+211*cross)));
                }
            }
        }
    }

    static double LevelY(double amount){return C+R-2*R*amount;}
    void RenderFace(const OrbMotion &m,double amount)
    {
        std::copy(dial.begin(),dial.end(),Pixels.begin());
        Illuminate(m);
        Twinkle(m);
        double t=m.Phase, px=m.X, py=m.Y;
        double level=(LevelY(amount)-C)/R;
        double amp=min(1.0,min(amount,1-amount)*14)*(1+m.Hover*.45);
        for(int x=unscaled(8);x<=unscaled(64);x++)
        {
            double u=(coord[x]-C)/R;
            front[x]=level+amp*(.071*sin(u*3.35+t*1.7)+.023*sin(u*6-t*1.16)+m.Tilt*u/R);
        }

        // Compute harmonics via angle addition. There are no trigonometric
        // calls in the inner loop, including during the pointer sweep.
        double a0=sin(.94*t),a1=cos(1.01*t),a2=sin(.73*t+.2),a3=cos(1.26*t+.45);
        double m11=1-.065*a1,m12=.21*a2,m21=.18*a0,m22=1+.053*a3;
        double w1=sin(1.51*t),w2=cos(1.51*t);
        double b1=.116*sin(.81*t),b2=.116*cos(.81*t);
        double c1=.102*cos(1.19*t),c2=.102*sin(1.19*t);
        double h1=.126*cos(.5-1.08*t),h2=.126*sin(.5-1.08*t);
        double s1=128*cos(.3-.83*t),s2=128*sin(.3-.83*t);
        double shift=.05*a0+.094*px;
        double pulse=m.Entry()<1.12 ? 97*sin(m.Entry()*Pi/1.12) : 0;
        double scan=pulse>0 ? 1.6*cos(m.Entry()*Pi/1.12) : 0;
        const LensPoint *points=lens.data();
        for(const auto &row : rows)
        for(int col=row.first,i=row.y*Side+col; col<=row.last; col++,i++)
        {
            const auto &pt=*points++;
            double x=axis[col],y=axis[row.y];
            double X=x*(1+pt.Zoom)-px*.075*(1-pt.Zoom*3.7);
            double Y=y*(1+pt.Zoom)-py*.082*(1-pt.Zoom*3.7);
            double u=X*m11+Y*m12, v=Y*m22+X*m21;
            double r=sqrt(u*u+v*v);
            if(r<.000001){u=1;v=0;}else{double inv=1/r;u*=inv;v*=inv;}
            double cos2=u*u-v*v,sin2=2*u*v;
            double cos3=cos2*u-sin2*v,sin3=sin2*u+cos2*v;
            double w=sin3*w2+cos3*w1;
            double a=(r-.78+sin2*b2-cos2*b1+.05*w)*row.sideWeight+pt.RadialOffset;
            double c=(r-.794-cos2*c1+sin2*c2-.052*w)*row.sideWeight+pt.RadialOffset;
            double h=(r-.725+cos3*h1-sin3*h2)*row.sideWeight+pt.RadialOffset;
            int s=(int)(128.5+v*s1+u*s2);
            LensColor p=0x0a0a2c;
            p.blend(0x170562,(int)(154*Bell((X*X+Y*Y-.66)*3.7)));
            p.blend(0x3728bd,(int)(95*Glow((X+.57)*1.8,(Y+.55)*2.35)));
            p.blend(spectrum[s],(int)(233*Bell(6.6*a)));
            p.blend(spectrum[s],(int)(225*Bell(14*a)));
            p.blend(pale[s],(int)(241*Bell(34*a)));
            p.blend(0xffffff,(int)(220*Bell(100*a)));
            p.blend(flare[s],(int)(159*Bell(9.7*c)));
            p.blend(flare[s],(int)(223*Bell(27*c)));
            p.blend(0xfff9ff,(int)(230*Bell(109*c)));
            p.blend(0xa685ff,(int)(100*Bell(20*h)));
            p.blend(0xfff7ff,(int)(189*Bell(135*h)));
            p.blend(0x4d22ff,(int)(108*Glow(5*(X+.48+.22*a1),4*(Y-.62))));
            if(amount>0 && pt.Water>0)
            {
                double f=y-front[col];
                p.blend(0x0065d6,(int)(pt.Water*S(-.03,.035,f)));
                p.blend(0x78caff,(int)(pt.Mist*.5*Bell(f*18)));
                p.blend(0xb5feff,(int)(pt.Mist*.48*Bell(f*74)));
            }
            p.applyGlass(pt.Glass);
            if (y<-.23)
            {
                double gx=.87*x-.49*y,gy=.49*x+.87*y;
                // A foreshortened reflection follows the convex surface.
                double ax=gx-shift+.045, ay=gy+.74-.04*py;
                double cap=Sq(ax/.506)+Sq((ay-.495*ax*ax)/.137);
                p.blend(0xe5f5ff,(int)((60*S(1.4,.18,cap)+53*S(1.04,.92,cap))*S(-.25,-.48,y)));
                p.blend(0xffffff,(int)(255*Glow((ax+.113)*5.1,(ay-.495*ax*ax+.061)*26)));
                double lineTop=ay-.495*ax*ax+.057;
                p.blend(0xffffff,(int)(232*Bell(lineTop*55)*Glow((ax+.055)*3.61,0)));
                p.blend(0xffffff,(int)(136*Glow((gx-shift)*1.61,(gy+.83-.058*py)*6.3)));
                double spec=Bell((gy+.835-.56*Sq(gx-.02)-py*.052)*64);
                p.blend(0xffffff,(int)(233*spec*Glow((gx-shift)*2.15,0)));
                p.blend(0xffffff,(int)(187*Glow((gx-.024-shift)*8.3,(gy+.834-.052*py)*21)));
            }
            if(y>.2)
            {
                double line=y-.881+.61*x*x-.016*a2;
                p.blend(0x3bb7ff,(int)(122*Bell(line*17)*Glow((x-.24)*1.9,0)));
                p.blend(0xf3feff,(int)(233*Bell(line*64)*Glow((x-.35+.12*a3)*2.49,0)));
            }
            if(x>.48)
            {
                double rimLine=x-.908+.57*y*y+.013*py;
                p.blend(0xb7eeff,(int)(182*Glow(rimLine*16,(y+.13+.09*a2)*2.92)));
                p.blend(0xeeffff,(int)(197*Glow(rimLine*45,(y+.195+.04*a2)*6.1)));
            }
            if(pulse>0)p.blend(0xe3feff,(int)(pulse*Bell((x+.28*y+scan)*6)*S(.08,.85,x*x+y*y)));
            Pixels[i]=Mix(Pixels[i],p.pixel(),pt.Alpha+1);
        }
        for(int j=0;j<16;j++)
        {
            double angle=2.4*j+t*(.11+.04*(j%3));
            double r=R*(.78+.129*sin(j*4.7+1.41*t));
            double s=.6+.37*sin(j*9.2+2.48*t);
            double dx=cos(angle),dy=sin(angle);
            r+=(R*.896-r)*.78*S(.68,.17,abs(r*dy/R));
            double x=C+r*dx,y=C+r*dy;
            Spot(x,y,3.6*s,3.6*s,0xc9d5ff,147);
            Spot(x,y,1.02*s,1.02*s,0xffffff,242);
        }
    }
};

extern "C" OrbRenderer *orbCreate(int side) {
    return (side >= 112 && side <= 672) ? new OrbRenderer(side) : nullptr;
}
extern "C" void orbDestroy(OrbRenderer *art) { delete art; }
extern "C" void orbPointer(OrbRenderer *art,int inside,double x,double y) {
    art->motion.Pointer(inside,x,y);
}
extern "C" void orbPause(OrbRenderer *art) { art->motion.Reset(false); }
extern "C" void orbQuota(OrbRenderer *art, double left, double goal, int valid) {
    art->Set(left,goal,valid);
}
extern "C" const uint32_t *orbDraw(OrbRenderer *art, double seconds) {
    art->motion.Step(seconds);
    art->Render(art->motion);
    return art->Pixels.data();
}
