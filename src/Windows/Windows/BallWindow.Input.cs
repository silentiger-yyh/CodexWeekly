using System;
using System.Drawing;
using System.Runtime.InteropServices;
using System.Windows.Forms;

namespace CodexWeekly
{
    internal sealed partial class BallWindow
    {
        double HitRadius
        {
            get {
                return OrbArt.Radius * art.Side / OrbArt.CanvasSize;
            }
        }
        protected override void OnMouseEnter(EventArgs e)
        {
            base.OnMouseEnter(e);
            if (Tucked && app != null)
                app.ExpandEdge(true, 400);
        }
        protected override void OnMouseDown(MouseEventArgs e)
        {
            base.OnMouseDown(e);
            if (e.Button != MouseButtons.Left || app == null)
                return;
            if (Tucked)
            {
                app.ExpandEdge(true, 900);
                return;
            }
            if (e.Clicks >= 2)
            {
                StopDrag(false);
                app.NextMode();
                return;
            }
            dragging = true;
            moving = false;
            grab = Cursor.Position;
            origin = Location;
            Capture = true;
        }
        protected override void OnMouseMove(MouseEventArgs e)
        {
            base.OnMouseMove(e);
            if (dragging)
            {
                Point p = Cursor.Position;
                if (!moving && (Math.Abs(p.X - grab.X) > 2 || Math.Abs(p.Y - grab.Y) > 2))
                    moving = true;
                if (moving)
                    Location = new Point(origin.X + p.X - grab.X, origin.Y + p.Y - grab.Y);
            }
            if (!moving && art != null)
                PointAt(true, (e.X - art.Side * .5) / HitRadius, (e.Y - art.Side * .5) / HitRadius);
        }
        protected override void OnMouseLeave(EventArgs e)
        {
            base.OnMouseLeave(e);
            PointAt(false, 0, 0);
        }
        protected override void OnMouseUp(MouseEventArgs e)
        {
            base.OnMouseUp(e);
            if (e.Button == MouseButtons.Left)
                StopDrag(true);
            if (e.Button == MouseButtons.Right && app != null)
            {
                Activate();
                app.ContextMenu();
            }
        }
        protected override void OnMouseCaptureChanged(EventArgs e)
        {
            base.OnMouseCaptureChanged(e);
            if (!Capture && dragging)
                StopDrag(true);
        }
        void StopDrag(bool save)
        {
            if (!dragging)
                return;
            bool moved = moving;
            moving = dragging = false;
            Capture = false;
            if (moved && save && app != null && !closing)
                app.FinishedMoving();
        }
        internal bool ContainsPoint(int x, int y)
        {
            if (art == null)
                return false;
            if (Tucked)
                return slide.HitHandle(x, y, art.Side, scale);
            double dx = x - art.Side * .5, dy = y - art.Side * .5;
            return dx * dx + dy * dy <= HitRadius * HitRadius;
        }
        protected override void WndProc(ref Message msg)
        {
            // WM_POWERBROADCAST / PBT_POWERSETTINGCHANGE, with a DWORD payload.
            if (msg.Msg == 0x218 && msg.WParam == new IntPtr(0x8013) && msg.LParam != IntPtr.Zero &&
                (Guid)Marshal.PtrToStructure(msg.LParam, typeof(Guid)) == DisplayStatus &&
                Marshal.ReadInt32(msg.LParam, 16) == sizeof(int))
                SetDisplayOff(Marshal.ReadInt32(msg.LParam, 20) == 0);
            if (msg.Msg == FramePacer.Message)
            {
                if (pacer != null)
                {
                    pacer.Accepted();
                    NextFrame();
                }
                return;
            }
            if (msg.Msg == 0x84 && !dragging && art != null)
            {
                long p = msg.LParam.ToInt64();
                Point local = PointToClient(new Point((short)p, (short)(p >> 16)));
                msg.Result = ContainsPoint(local.X, local.Y) ? new IntPtr(1) : new IntPtr(-1);
                return;
            }
            if (msg.Msg == 0x100 && app != null)
            {
                if (msg.WParam.ToInt32() == (int)Keys.Escape)
                {
                    app.HideToTray();
                    return;
                }
                if (msg.WParam.ToInt32() == (int)Keys.F5)
                {
                    app.Sync();
                    return;
                }
            }
            if (msg.Msg == 0x2e0 && art != null)
            {
                var rect = (NativeRect)Marshal.PtrToStructure(msg.LParam, typeof(NativeRect));
                Location = new Point(rect.Left, rect.Top);
                RecreateSurface((uint)(msg.WParam.ToInt64() & 65535));
                return;
            }
            if (msg.Msg == 0x7e && art != null)
            {
                hertz = FramePacer.Hertz(Handle);
                RefreshPacing();
            }
            base.WndProc(ref msg);
        }
        [StructLayout(LayoutKind.Sequential)]
        struct NativeRect
        {
            public int Left, Top, Right, Bottom;
        }
    }
}
