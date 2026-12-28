using System;
using System.IO;
using System.Diagnostics;
using System.Linq;
using System.Runtime.InteropServices;
using CodexWeekly;

internal static partial class Tests
{
    static bool MovingBand(int[] before,OrbArt art,double inner,double outer)
    {
        int changed=0,total=0;
        double dip=112.0/art.Side;
        for(int i=0;i<before.Length;i++)
        {
            double x=(i%art.Side+.5)*dip-56,y=(i/art.Side+.5)*dip-56;
            double r2=x*x+y*y;
            if(r2<inner*inner*OrbArt.Zoom*OrbArt.Zoom || r2>outer*outer*OrbArt.Zoom*OrbArt.Zoom)continue;
            total++;
            int a=before[i],b=art.Pixels[i];
            if(Math.Abs((a&255)-(b&255))>12 || Math.Abs((a>>8&255)-(b>>8&255))>12 ||
               Math.Abs((a>>16&255)-(b>>16&255))>12)changed++;
        }
        return changed>total*.025;
    }

    static int RimLight(int pixel)
    {
        return Math.Max(pixel&255,Math.Max((pixel>>8)&255,(pixel>>16)&255));
    }

    static void TestOppositeTrails(NeonFace art)
    {
        // A half-turn maps i to length-1-i. Compare intensities, allowing the
        // two colors to differ, then sample the common profile in 5 degree bins.
        var m=new OrbMotion();
        foreach(double phase in new[]{0,.91,2.75,5.18})
        {
            m.Phase=phase;
            if(phase>5){m.Pointer(true,.74,-.55);for(int i=0;i<30;i++)m.Step(1.0/60);}
            var frame=art.Pixels;
            for(int i=0;i<frame.Length;i++)frame[i]=unchecked((int)0xff000000);
            art.Illuminate(m);
            int[] profile=new int[36];
            int difference=0,energy=0;
            for(int i=0;i<frame.Length/2;i++)
            {
                double x=(i%art.Side+.5)*112/art.Side-56,y=56-(i/art.Side+.5)*112/art.Side;
                double r2=x*x+y*y;
                if(r2<31.6*31.6*OrbArt.Zoom*OrbArt.Zoom || r2>35.7*35.7*OrbArt.Zoom*OrbArt.Zoom)continue;
                int a=RimLight(frame[i]),b=RimLight(frame[frame.Length-1-i]);
                difference+=Math.Abs(a-b);energy+=Math.Max(a,b);
                int bin=(int)(Math.Atan2(y,x)*36/Math.PI);
                profile[bin]=Math.Max(profile[bin],Math.Min(a,b));
            }
            int peak=profile.Max(),floor=profile.Min();
            int span=profile.Count(v=>v>floor+.07*(peak-floor))*5;
            int core=profile.Count(v=>v>floor+.75*(peak-floor))*5;
            int across=profile[(Array.IndexOf(profile,peak)+18)%36];
            Check(difference<energy*.07 && peak>160 && peak-floor>100 &&
                  span>=75 && span<=150 && core<span*.75 && across<floor+.7*(peak-floor),
                  "opposite bright heads and matching tapered tails at phase "+phase);
        }
    }

    static void TestNeonRing()
    {
        // Sample a horizontal radius at 3x. Subtract the empty track so the
        // width is measured at half peak intensity, excluding the faint glow.
        const int scale=3,size=112*scale,mid=size/2,origin=mid*size+mid;
        const int atThree=origin+(int)(33.5*scale),atNine=2*origin-atThree-1;
        const int atSix=origin+(int)(33.5*scale)*size;
        var art=new OrbArt(size);
        TestOppositeTrails(new NeonFace(size));
        var still = new OrbMotion();
        art.Set(25,50,true,false); art.Render(still);
        const int atTwelve=origin-(int)(33.5*scale)*size-size;
        Check((art.Pixels[atThree]&0xffffff)==0xffffff && (art.Pixels[atTwelve]&0xffffff)!=0xffffff,
            "white dot at clockwise end only, not at twelve");
        art.Set(75,50,true,false); art.Render(still);
        Check((art.Pixels[atNine]&0xffffff)==0xffffff && (art.Pixels[atThree]&0xffffff)!=0xffffff &&
            (art.Pixels[atSix]&0xffffff)==0xffca61 && (art.Pixels[atSix+12]&0xffffff)!=0x101c31,
            "white tip moves to nine, time marker remains gold without outline");
        art.Set(50,50,true,false); art.Render(still);
        Check((art.Pixels[atSix]&0xffffff)==0xffffff && (art.Pixels[atSix+7]&0xffffff)==0xffca61,
            "coincident markers both visible");
        var idle=new OrbMotion();
        art.Set(0,50,true,false);art.Render(idle);
        int[] empty=(int[])art.Pixels.Clone();
        Func<int,int> gain=i=>((art.Pixels[i]>>8)&255)-((empty[i]>>8)&255);
        art.Set(40,50,true,false);art.Render(idle);
        int[] start=(int[])art.Pixels.Clone();
        int peak=gain(atThree);
        Check(peak>60 && Math.Abs(gain(atNine))<20,"40% arc crosses three o'clock but not nine");
        int width=0;
        double sum=0;
        for(int x=29*scale;x<38*scale;x++)
            if(gain(origin+x)>peak*.5){width++;sum+=(x+.5)/scale;}
        Check(Math.Abs(width/(double)scale-2.8)<.35 && Math.Abs(sum/width-33.5)<.4,
            "2.8 DIP quota stroke centered on the 33.5 DIP scale");

        var hover=new OrbMotion();
        hover.Pointer(true,.78,-.32);
        for(int n=0;n<32;n++){idle.Step(1.0/60);hover.Step(1.0/60);}
        art.Render(idle);
        Check(MovingBand(start,art,14,25),"inner neon ring moves at rest");
        Check(MovingBand(start,art,31.7,35.6),"outer lights move independently of the quota");
        int[] resting=(int[])art.Pixels.Clone();
        art.Render(hover);
        Check(MovingBand(start,art,37.6,43.9),"star glints flicker beyond the 41 DIP hit area");
        Check(MovingBand(resting,art,14,25) && MovingBand(resting,art,31.7,35.6),
            "hover changes both light layers at the same animation time");
        Check(resting[atSix]==start[atSix] && art.Pixels[atSix]==start[atSix],
            "time marker stays fixed through both light layers and hover");

        idle.Reset(true);
        art.Set(100,50,true,false);art.Render(idle);
        Check(gain(atNine)>60 && gain(atThree)>60,"100% ring fills both sides");
        art.Set(0,50,false,false);art.Render(idle);
        Check(Math.Abs(gain(atNine))<20 && Math.Abs(gain(atThree))<20 && art.Pixels[atSix]!=start[atSix],
            "missing data removes the previous full ring and time marker");
    }

    // Discount equal shifts in all three channels: brightness alone is not a new tint.
    static int TintChange(int a,int b)
    {
        int r=((a>>16)&255)-((b>>16)&255),g=((a>>8)&255)-((b>>8)&255),blue=(a&255)-(b&255);
        return Math.Max(r,Math.Max(g,blue))-Math.Min(r,Math.Min(g,blue));
    }

    static void TestStarMotion()
    {
        for(int i=0;i<NeonFace.StarCount;i++)
        {
            double x0=0,y0=0,prevX=0,prevY=0,prevLight=0;
            int tint0=0,prevTint=0;
            bool seen=false,moved=false,changed=false,outside=true,smooth=true;
            for(int frame=0;frame<=24*60;frame++)
            {
                double x,y,light;int tint;
                NeonFace.SampleStar(i,frame/60.0,out x,out y,out tint,out light);
                double r2=x*x+y*y;
                outside&=r2>36*36 && r2<46*46 && light>=0 && light<=1;
                // A new location and color are allowed while the star is faded out.
                if(light>.12 && prevLight>.12)
                    smooth&=(x-prevX)*(x-prevX)+(y-prevY)*(y-prevY)<4 && TintChange(tint,prevTint)<55;
                if(light>.3)
                {
                    if(!seen){x0=x;y0=y;tint0=tint;seen=true;}
                    moved|=(x-x0)*(x-x0)+(y-y0)*(y-y0)>4;
                    changed|=TintChange(tint,tint0)>40;
                }
                prevX=x;prevY=y;prevLight=light;prevTint=tint;
            }
            Check(outside && smooth && moved && changed,"star "+i+" stays outside, moves and changes tint without visible jumps");
        }
    }

    static void TestRaster()
    {
        TestStarMotion();
        TestNeonRing();
        TestThemes();
        Check(FramePacer.Rate(165,false)==55000 && FramePacer.Rate(165,true)==165000 &&
            FramePacer.Rate(60,false)==60000 && FramePacer.Rate(120,false)==60000,
            "use whole display refreshes and speed up on interaction");
        var m=new OrbMotion();
        m.Pointer(true,.8,-.55);
        m.Step(.1);
        Check(Near(m.Phase,.05) && m.Tilt>0 && m.Hover>0,"smooth spring with bounded resume");
        m.Reset(true);
        foreach(int size in new[]{112,140,168,196,224,336})
        {
            var art=new OrbArt(size);
            var frame=art.Pixels;
            int marker=(int)Math.Floor(89.5*size/112.0)*size+size/2;
            art.Set(25,50,true,false);
            art.Render(m);
            int[] before=(int[])frame.Clone();
            Check(frame[0]==0 && (frame[marker]&0xffffff)==0xffca61 && (frame[(size/2)*size+size/2]>>24)==-1,
                size+" transparent edges, opaque dial, time marker at six");
            m.Pointer(true,.5,.3);
            for(int i=0;i<36;i++)m.Step(1.0/60);
            art.Render(m);
            Check(Object.ReferenceEquals(frame,art.Pixels) && frame[marker]==before[marker] &&
                Enumerable.Range(0,frame.Length).Count(z=>before[z]!=frame[z])>size*size*.09,
                size+" moving water uses the same buffer, fixed reference point");
            art.Set(100,50,true,false);art.Render(m);
            Check(frame[marker]==before[marker],"full ring leaves marker in place");
            art.Set(0,50,true,false);art.Render(m);
            Check(frame[marker]==before[marker],"empty ring leaves marker in place");
            art.Set(0,0,false,false);art.Render(m);
            Check(frame[marker]!=before[marker],"missing data clears indicator");
            m.Reset(true);
            art.Set(99.9,80,true,true);art.Render(m);
            art.Set(25,95,true,false);art.Render(m);
            art.Set(25,50,true,false);art.Render(m);
            Check(frame.SequenceEqual(before),size+" changing labels and moving only the reference leaves no stale ink");
        }
    }
    static void TestThemes()
    {
        Check(OrbThemes.Restore(null).Id=="Neon" && OrbThemes.Restore("missing").Id=="Neon",
            "existing settings default to the neon orb");
        var themes = OrbThemes.All;
        Check(themes.Select(t => t.Id).Distinct(StringComparer.OrdinalIgnoreCase).Count() == themes.Count &&
              themes.Select(t => t.Title).Distinct().Count() == themes.Count, "unique theme identifiers and titles");
        foreach (var theme in themes)
        {
            Check(OrbThemes.Restore(theme.Id) == theme && OrbThemes.Restore(theme.Id.ToLowerInvariant()) == theme,
                  theme.Id + " setting round trip");
            if (theme.LiquidDial) continue; // See TestNeonRing for its liquid dial.

            foreach(int size in new[]{112,168,224,336})
            {
                var art=new OrbArt(size,theme);
                int marker=(int)(89.5*size/112.0)*size+size/2;
                int tip=size*size/2+(int)(89.5*size/112.0);
                var motion=new OrbMotion();
                art.SetDial(25,50);
                art.Render(motion);
                var before=(int[])art.Pixels.Clone();
                Check(before[0]==0 && (before[marker]&0xffffff)==0xffab14 && before[tip]==-1,
                    theme.Id+" fixed dial, tip and transparent margin");
                motion.Phase=1.35;
                art.Render(motion);
                Check(art.Pixels[marker] == before[marker] && art.Pixels[tip] == before[tip] &&
                      Enumerable.Range(0, before.Length).Count(i => art.Pixels[i] != before[i]) > before.Length / 800,
                      theme.Id + " animation stays behind the scale");
                if (theme == OrbThemes.Restore("Aurora") || theme == OrbThemes.Restore("Solar"))
                    Check(MovingBand(before,art,18,26), "animated ribbon band");
                Check(art.Pixels.All(pixel => RimLight(pixel) <= (int)((uint)pixel >> 24)),
                      theme.Id + " premultiplied color components");
                art.SetDial(-1,0);
                art.Render(motion);
                Check(art.Pixels[marker]!=before[marker] && art.Pixels[tip]!=before[tip],"clear themed markers");
            }
        }
    }
    [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] static extern IntPtr GetWindow(IntPtr h,uint relation);
    [DllImport("user32.dll")] static extern int GetWindowLong(IntPtr h,int index);
    static bool Above(IntPtr upper,IntPtr lower)
    {
        // GW_HWNDPREV walks toward the top of the desktop stack.
        for(int i=0;i<1024 && lower!=IntPtr.Zero;i++)
            if((lower=GetWindow(lower,3))==upper)return true;
        return false;
    }
    static void TestPinning(BallWindow ball)
    {
        Check(ball.WatchingForeground && (GetWindowLong(ball.Handle,-20)&8)!=0,"foreground watcher and native topmost style");
        using(var peer=new BallWindow(null,0))
        {
            peer.Prepare(WidgetMode.Ball,ball.Left/ball.Scale,ball.Top/ball.Scale,true,false);
            peer.Reveal();
            Check(Above(peer.Handle,ball.Handle),"another topmost window can cover the orb");
            var focus=GetForegroundWindow();
            var bounds=ball.Box;
            ball.Reveal();
            Check(Above(ball.Handle,peer.Handle) && ball.Box==bounds && GetForegroundWindow()==focus,
                "raise over topmost peer without moving or taking focus");
            ball.Pin(false);
            Check(!ball.WatchingForeground && (GetWindowLong(ball.Handle,-20)&8)==0 &&
                Above(peer.Handle,ball.Handle),"unpin releases the watcher and respects normal z-order");
            ball.Pin(true);
            Check(ball.WatchingForeground && Above(ball.Handle,peer.Handle),"re-pin returns the orb to the front");
        }
    }
    private static int TestBallWindow()
    {
        System.Windows.Forms.Application.EnableVisualStyles();
        foreach (var theme in OrbThemes.All)
        foreach (int size in new[] { 22, 44 })
        using (var icon = ThemeMenu.Thumbnail(theme, size))
        {
            Check(icon.Width == size && icon.Height == size && icon.GetPixel(0, 0).A == 0 &&
                icon.GetPixel(size / 2, size / 2).A > 230, theme.Id + " menu image and transparent margins");
        }
        string path=Path.Combine(AppDomain.CurrentDomain.BaseDirectory,"widget-"+Guid.NewGuid().ToString("N")+".txt");
        try
        {
            using(var app=new Widget(path){Preview=true})
            {
                app.Start(true);
                var ball=app.PreviewWindow as BallWindow;
                Check(ball!=null && ball.Presented,"native layered window created");
                TestPinning(ball);
                var now=DateTimeOffset.UtcNow;
                var sample=new Quota(60,now.AddHours(84),now,false);
                Check(ball.Draw(sample,now,false,null,false)=="Codex 周额度剩余40%","native ball title");
                int frames=0;
                ball.FramePresented+=delegate{frames++;};
                Pump(500);
                Check(ball.Running && frames>5 && ball.Presented,"continuous live frames");
                Check(Math.Abs(ball.Width-112*ball.Scale)<1 && ball.ContainsPoint(ball.Width/2+(int)(40*ball.Scale),ball.Height/2) && !ball.ContainsPoint(ball.Width/2+(int)(43*ball.Scale),ball.Height/2),"82 DIP ball and 15 DIP click-through padding");
                Check(!ball.ContainsPoint((int)(ball.Width*.9),ball.Height/2),"exterior light cannot capture a click");
                Check(ball.ContainsPoint(ball.Width/2,ball.Height/2) && !ball.ContainsPoint(4,3),"round hit testing");
                foreach (int percent in new[] { 50, 147, 200, 100 })
                {
                    app.PreviewOrbSize(percent);
                    int side = OrbSize.Pixels(percent, ball.Scale);
                    Check(ball.Width == side && ball.Height == side && ball.Art.Side == side && ball.Presented,
                          "resize native orb in place");
                    Check(ball.ContainsPoint((int)(side * .8), side / 2) &&
                              !ball.ContainsPoint((int)(side * .92), side / 2), "resize the input area with artwork");
                }
                app.FinishOrbResize();
                ball.PointAt(true,.3,.4);
                Pump(320);
                Check(ball.Motion.Hover>.55,"hover response");
                ball.PointAt(false,0,0);
                ball.Animate(false);
                Pump(100);
                int stop=frames;
                Pump(160);
                Check(!ball.Running && stop==frames,"no frames when disabled");
                ball.Animate(true);
                Pump(125);
                Check(ball.Running && frames>stop,"resume without restarting app");
                var alternate=new Quota(20,now.AddHours(84),now,false);
                bool showMore=false;
                // 9 o'clock is filled at 80% and empty at 40%, away from the 50% marker.
                int size=ball.Art.Side;
                int track=(size/2)*size+(int)((.5-OrbArt.RingRadius/OrbArt.CanvasSize)*size);
                ball.SetDisplayOff(true);
                stop=frames;
                double darkPhase=ball.Motion.Phase;
                var darkPixels=(int[])ball.Art.Pixels.Clone();
                ball.Draw(alternate,now,false,null,false);
                Pump(120);
                Check(!ball.Running && frames==stop && ball.Motion.Phase==darkPhase &&
                      darkPixels.SequenceEqual(ball.Art.Pixels),"screen off pauses rendering even during sync");
                ball.SetDisplayOff(false);
                Pump(120);
                Check(ball.Running && frames>stop && ball.Motion.Phase>darkPhase &&
                      darkPixels[track]!=ball.Art.Pixels[track],"screen on presents the newest quota and resumes");
                ball.Draw(sample,now,false,null,false);
                foreach(DockSide side in new[]{DockSide.Left,DockSide.Right,DockSide.Top,DockSide.Bottom})
                {
                    ball.Tuck(side);Pump(250);
                    double phase=ball.Motion.Phase;
                    var pixels=(int[])ball.Art.Pixels.Clone();
                    showMore=!showMore;
                    ball.Draw(showMore?alternate:sample,now,false,null,false);
                    stop=frames;Pump(130);
                    Check(ball.Motion.Phase==phase && pixels.SequenceEqual(ball.Art.Pixels),
                        "quota updates leave hidden pixels and phase untouched "+side);
                    int mid=ball.Width/2;
                    int x=side==DockSide.Left?1:side==DockSide.Right?ball.Width-2:mid;
                    int y=side==DockSide.Top?1:side==DockSide.Bottom?ball.Height-2:mid;
                    Check(!ball.Running && ball.Tucked && frames==stop && ball.Presented &&
                        !ball.ContainsPoint(mid,mid) && ball.ContainsPoint(x,y),"only handle remains active "+side);
                    ball.SetDisplayOff(true);
                    ball.SetDisplayOff(false);
                    Check(!ball.Running && ball.Tucked && ball.ContainsPoint(x,y) &&
                          !ball.ContainsPoint(0,0),"screen wake keeps edge handle and paused state "+side);
                    ball.Expand(true);Pump(260);
                    Check(ball.Presented && ball.Running && frames>stop && !ball.Tucked,"resume from "+side);
                    Check(ball.Motion.Phase>phase && pixels[track]!=ball.Art.Pixels[track],
                        "reveal advances phase and paints updated quota "+side);
                }
                ball.Hide();
                Check(!ball.WatchingForeground,"no foreground watcher while hidden in tray");
                Pump(65);
                double trayPhase=ball.Motion.Phase;
                var trayPixels=(int[])ball.Art.Pixels.Clone();
                ball.Draw(alternate,now,false,null,false);
                stop=frames;Pump(180);
                Check(!ball.Running && stop==frames,"no frames in tray");
                Check(ball.Motion.Phase==trayPhase && trayPixels.SequenceEqual(ball.Art.Pixels),
                    "tray quota update leaves phase and pixels untouched");
                ball.Show();Pump(120);
                Check(ball.WatchingForeground,"resume foreground watcher after tray restore");
                Check(ball.Presented && ball.Running && frames>stop,"resume from tray");
                Check(ball.Motion.Phase>trayPhase && trayPixels[track]!=ball.Art.Pixels[track],
                    "tray reveal advances phase and paints updated quota");
                ball.Draw(null,now,false,null,true);Pump(80);
                Check(!ball.Running && ball.Presented,"new week waiting suppresses animation");
                for(int cycle=0;cycle<2;cycle++)
                {
                    app.SetMode(WidgetMode.Card);
                    Pump(240);
                    Check(ball.IsDisposed && app.PreviewWindow is PanelWindow && app.PreviewWindow.ShownNow,"open card on demand and free native surface");
                    Check(Math.Abs(app.PreviewWindow.Box.Width-Card.WidthFor(WidgetMode.Card)*app.PreviewWindow.Scale)<1.1,
                        "card width after switch");
                    app.SetMode(WidgetMode.Ball);
                    Pump(200);
                    ball=app.PreviewWindow as BallWindow;
                    Check(ball!=null && ball.Presented && ball.ShownNow && !ball.IsDisposed,"return to small native window");
                    ball.Draw(sample,now,false,null,false);
                }
                Check(File.ReadAllLines(path)[3]=="2","persisted ball mode");
                var box=ball.Box;
                var saved=File.ReadAllText(path);
                var active=ball.Art.Theme;
                app.PreviewTheme(OrbThemes.Restore("Aurora"));
                Check(ball.Art.Theme.Id=="Aurora" && ball.Box==box && ball.Running &&
                      File.ReadAllText(path)==saved,"hover replaces only the visible scene");
                app.PreviewTheme(OrbThemes.Restore("Pulse"));
                app.PreviewTheme(null);
                Check(ball.Art.Theme==active && ball.Box==box && File.ReadAllText(path)==saved,
                      "cancel hover restores the saved theme without moving the ball");
                app.SelectTheme(OrbThemes.Restore("Aurora"));
                Check(ball.Art.Theme==OrbThemes.Restore("Aurora") && ball.Box==box && ball.Running,
                    "theme changes in place");
                app.SetMode(WidgetMode.Card);
                var card=app.PreviewWindow;
                app.PreviewTheme(OrbThemes.Restore("Solar"));
                Check(app.PreviewWindow==card && File.ReadAllLines(path)[7]=="Aurora",
                      "hover cannot switch a card into a ball");
                app.SelectTheme(OrbThemes.Restore("Solar"));
                Pump(180);
                ball=app.PreviewWindow as BallWindow;
                Check(ball!=null && ball.Art.Theme==OrbThemes.Restore("Solar") && File.ReadAllLines(path)[7]=="Solar",
                    "selecting a theme from card mode opens and saves the ball");
            }
            using(var again=new Widget(path){Preview=true})
            {
                again.Start(false);
                var restored=again.PreviewWindow as BallWindow;
                Check(restored!=null && restored.Art.Theme==OrbThemes.Restore("Solar"),"restore saved ball theme");
            }
        }
        finally{if(File.Exists(path))File.Delete(path);}
        Console.WriteLine("{0} native desktop checks passed",count);
        return 0;
    }
}

