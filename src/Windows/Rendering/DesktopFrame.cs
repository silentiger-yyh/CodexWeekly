using System;
using System.ComponentModel;
using System.Drawing;
using System.Runtime.InteropServices;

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
}
