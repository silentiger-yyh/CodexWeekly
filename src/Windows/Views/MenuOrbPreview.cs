using System;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Imaging;
using System.Windows.Forms;

namespace CodexWeekly
{
    // A menu item, never another desktop window or quota monitor.
    internal sealed class MenuOrbPreview : ToolStripLabel
    {
        readonly Timer timer = new Timer { Interval = 32 };
        readonly OrbMotion motion = new OrbMotion();
        readonly Stopwatch clock = new Stopwatch();
        OrbArt art;
        Bitmap frame;

        internal MenuOrbPreview()
        {
            AccessibleName = "悬浮球主题预览";
            AutoSize = false;
            timer.Tick += delegate
            {
                motion.Step(clock.Elapsed.TotalSeconds);
                clock.Restart();
                DrawFrame();
            };
        }

        internal void Display(OrbTheme theme, Quota quota, bool animate)
        {
            timer.Stop();
            int side = (int)Math.Round(Height * OrbArt.CanvasSize / 96.0);
            if (art == null || art.Theme != theme || art.Side != side)
            {
                if (frame != null && frame.Width != side)
                    Clear();
                art = new OrbArt(side, theme);
                if (frame == null)
                    frame = new Bitmap(side, side, PixelFormat.Format32bppPArgb);
                motion.Reset(true);
            }
            var now = DateTimeOffset.UtcNow;
            bool valid = quota != null && quota.Current(now);
            art.Set(valid ? quota.Remaining : 0, valid ? quota.TargetAt(now) : 0, valid, false);
            DrawFrame();
            if (animate && valid)
            {
                clock.Restart();
                timer.Start();
            }
        }

        void DrawFrame()
        {
            art.Render(motion);
            ThemeMenu.CopyPixels(art, frame);
            Invalidate();
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            if (frame != null)
                e.Graphics.DrawImageUnscaled(frame, (Width - frame.Width) / 2, (Height - frame.Height) / 2);
        }

        internal void Clear()
        {
            timer.Stop();
            clock.Reset();
            art = null;
            if (frame != null)
                frame.Dispose();
            frame = null;
        }

        protected override void Dispose(bool disposing)
        {
            if (disposing)
            {
                Clear();
                timer.Dispose();
            }
            base.Dispose(disposing);
        }
    }
}
