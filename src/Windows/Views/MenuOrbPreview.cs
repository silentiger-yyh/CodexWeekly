using System;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Imaging;
using System.Windows.Forms;

namespace CodexWeekly
{
    // Animate only the header when the desktop orb cannot serve as the preview.
    internal sealed class MenuOrbPreview : IDisposable
    {
        readonly Timer timer = new Timer { Interval = 32 };
        readonly OrbMotion motion = new OrbMotion();
        readonly Stopwatch clock = new Stopwatch();
        OrbArt art;
        readonly Action repaint;
        internal Bitmap Frame { get; private set; }

        internal MenuOrbPreview(Action repaint)
        {
            this.repaint = repaint;
            timer.Tick += delegate
            {
                motion.Step(clock.Elapsed.TotalSeconds);
                clock.Restart();
                DrawFrame();
            };
        }

        internal void Display(OrbTheme theme, Quota quota, bool animate, int side)
        {
            timer.Stop();
            if (art == null || art.Theme != theme || art.Side != side)
            {
                if (Frame != null && Frame.Width != side)
                    Clear();
                art = OrbArt.Replace(art, side, theme);
                if (Frame == null)
                    Frame = new Bitmap(side, side, PixelFormat.Format32bppPArgb);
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
            ThemeMenu.CopyPixels(art, Frame);
            repaint();
        }

        internal void Clear()
        {
            timer.Stop();
            clock.Reset();
            if (art != null) art.Dispose();
            art = null;
            if (Frame != null)
                Frame.Dispose();
            Frame = null;
        }

        public void Dispose()
        {
            Clear();
            timer.Dispose();
        }
    }
}
