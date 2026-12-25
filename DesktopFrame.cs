using System;
using System.ComponentModel;
using System.Diagnostics;
using System.Drawing;
using System.Runtime.InteropServices;
using System.Threading;

namespace CodexWeekly
{
    // A single persistent top-down DIB. The desktop compositor gets only this
    // small premultiplied surface, with no full-window layout or texture copies.
    internal sealed class DesktopFrame : IDisposable
    {
        [StructLayout(LayoutKind.Sequential)]
        struct Header
        {
            public int Size, Width, Height;
            public short Planes, Bits;
            public int Compression, ImageBytes, Xppm, Yppm, Used, Important;
        }
        [DllImport("gdi32.dll")] static extern IntPtr CreateCompatibleDC(IntPtr src);
        [DllImport("gdi32.dll")] static extern IntPtr CreateDIBSection(IntPtr dc,ref Header header,uint usage,out IntPtr data,IntPtr section,uint offset);
        [DllImport("gdi32.dll")] static extern IntPtr SelectObject(IntPtr dc,IntPtr obj);
        [DllImport("gdi32.dll")] static extern bool DeleteObject(IntPtr obj);
        [DllImport("gdi32.dll")] static extern bool DeleteDC(IntPtr dc);
        [DllImport("user32.dll",SetLastError=true)] static extern bool UpdateLayeredWindow(
            IntPtr window,IntPtr screen,IntPtr at,ref Size size,IntPtr dc,ref Point source,uint key,ref uint blend,uint flags);

        IntPtr dc, bitmap, data, old;
        Size size;
        public DesktopFrame(int side)
        {
            size=new Size(side,side);
            var h=new Header{Size=40,Width=side,Height=-side,Planes=1,Bits=32};
            dc=CreateCompatibleDC(IntPtr.Zero);
            bitmap=CreateDIBSection(dc,ref h,0,out data,IntPtr.Zero,0);
            if(dc==IntPtr.Zero || bitmap==IntPtr.Zero || data==IntPtr.Zero)
            {
                Dispose();
                throw new InvalidOperationException("Cannot create the desktop surface");
            }
            old=SelectObject(dc,bitmap);
        }
        public bool Present(IntPtr window,int[] frame,byte opacity)
        {
            if (frame.Length!=size.Width*size.Height) throw new ArgumentException("Invalid frame size");
            Marshal.Copy(frame,0,data,frame.Length);
            var source=new Point();
            uint blend=0x01000000u|((uint)opacity<<16);
            return UpdateLayeredWindow(window,IntPtr.Zero,IntPtr.Zero,ref size,dc,ref source,0,ref blend,2);
        }
        public void Dispose()
        {
            if(old!=IntPtr.Zero) SelectObject(dc,old);
            if(bitmap!=IntPtr.Zero) DeleteObject(bitmap);
            if(dc!=IntPtr.Zero) DeleteDC(dc);
            dc=bitmap=old=IntPtr.Zero;
        }
    }

    // A private one-shot waitable timer leaves the global Windows timer policy
    // alone. The worker never touches controls and at most one frame is pending.
    internal sealed class FramePacer : IDisposable
    {
        public const int Message=0x8000+73;
        [DllImport("kernel32.dll",CharSet=CharSet.Unicode,SetLastError=true)]
        static extern IntPtr CreateWaitableTimerEx(IntPtr attributes,string name,uint flags,uint access);
        [DllImport("kernel32.dll")] static extern bool SetWaitableTimer(IntPtr timer,ref long time,int period,IntPtr callback,IntPtr arg,bool resume);
        [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr h);
        [DllImport("kernel32.dll")] static extern uint WaitForMultipleObjects(uint count,IntPtr[] handles,bool all,uint milliseconds);
        [DllImport("user32.dll")] static extern bool PostMessage(IntPtr h,int message,IntPtr w,IntPtr l);
        [DllImport("user32.dll")] static extern IntPtr GetDC(IntPtr h);
        [DllImport("user32.dll")] static extern int ReleaseDC(IntPtr h,IntPtr dc);
        [DllImport("gdi32.dll")] static extern int GetDeviceCaps(IntPtr h,int index);
        readonly AutoResetEvent changed=new AutoResetEvent(false);
        readonly Thread worker;
        readonly IntPtr window, timer;
        volatile int rate;
        int pending;
        public FramePacer(IntPtr target)
        {
            window=target;
            timer=CreateWaitableTimerEx(IntPtr.Zero,null,2,0x100002);
            if(timer==IntPtr.Zero) timer=CreateWaitableTimerEx(IntPtr.Zero,null,0,0x100002);
            if(timer==IntPtr.Zero) throw new Win32Exception(Marshal.GetLastWin32Error());
            worker=new Thread(Loop,128*1024){IsBackground=true,Name="Weekly animation"};
            worker.Start();
        }
        public static int Hertz(IntPtr h)
        {
            IntPtr dc=GetDC(h);
            try { int v=GetDeviceCaps(dc,116); return v>23 && v<=600?v:60; }
            finally { if(dc!=IntPtr.Zero)ReleaseDC(h,dc); }
        }
        public static int Rate(int hz,bool active)
        {
            // Keep an integer number of refreshes between frames.
            int n=active ? (hz+179)/180 : Math.Max(1,(int)Math.Round(hz/55.0));
            return (int)Math.Round(hz*1000.0/n);
        }
        public void Set(int milliHertz)
        {
            if(rate==milliHertz)return;
            rate=milliHertz;
            changed.Set();
        }
        public void Accepted() { Interlocked.Exchange(ref pending,0); }
        void Loop()
        {
            var handles=new[]{changed.SafeWaitHandle.DangerousGetHandle(),timer};
            while(true)
            {
                int target=rate;
                if(target<0)return;
                if(target==0) {changed.WaitOne();continue;}
                double step=Stopwatch.Frequency*1000.0/target;
                double next=Stopwatch.GetTimestamp()+step;
                while(target==rate)
                {
                    long delay=-(long)Math.Max(1,(next-Stopwatch.GetTimestamp())*10000000.0/Stopwatch.Frequency);
                    if(!SetWaitableTimer(timer,ref delay,0,IntPtr.Zero,IntPtr.Zero,false))
                    {
                        if(changed.WaitOne(Math.Max(1,1000000/target))) break;
                    }
                    else if(WaitForMultipleObjects(2,handles,false,0xffffffff)!=1)break;
                    if(target!=rate)break;
                    if(Interlocked.Exchange(ref pending,1)==0 && !PostMessage(window,Message,IntPtr.Zero,IntPtr.Zero))Accepted();
                    next+=step;
                    long now=Stopwatch.GetTimestamp();
                    if(next<now+step*.2) next=now+step;
                }
            }
        }
        public void Dispose()
        {
            Set(-1);
            worker.Join();
            CloseHandle(timer);
            changed.Dispose();
        }
    }
}
