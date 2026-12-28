using System;
using System.Drawing;
using System.Windows.Forms;

namespace CodexWeekly
{
    internal sealed class OrbSizeControl : IDisposable
    {
        const int Start = 12, Length = 280;
        readonly Timer timer = new Timer { Interval = 24 };
        readonly Action<int> preview;
        readonly Action finish;
        readonly MenuButton reset, slider;
        int percent;
        internal bool Dragging { get; private set; }

        internal OrbSizeControl(WidgetMenu menu, int value, Action<int> preview, Action finish)
        {
            this.preview = preview;
            this.finish = finish;
            percent = value;
            reset = new MenuButton("恢复悬浮球原始大小", new Rectangle(243, 155, 62, 30), DrawSize);
            slider = new MenuButton("悬浮球大小", new Rectangle(10, 185, 304, 28), DrawSlider);
            slider.AccessibleRole = AccessibleRole.Slider;
            menu.Items.Add(reset);
            menu.Items.Add(slider);
            UpdateCaption();
            reset.Click += delegate { Set(OrbSize.Standard); Finish(); };
            // Coalesce drags before the desktop window rebuilds its pixel surface.
            timer.Tick += delegate { Flush(); };
        }

        void DrawSize(Graphics g, bool hot)
        {
            MenuInk.Box(g, hot ? MenuInk.Hover : Color.FromArgb(12, Color.White), 2, 2, 58, 26, 8);
            if (hot && percent != OrbSize.Standard)
                MenuInk.Label(g, "重置", MenuInk.Accent, 31, 15, 12, StringAlignment.Center);
            else
                MenuInk.Label(g, percent + "%", MenuInk.Accent, 31, 14.5f, 14, StringAlignment.Center, true);
        }

        void DrawSlider(Graphics g, bool hot)
        {
            float fraction = (percent - OrbSize.Minimum) / (float)(OrbSize.Maximum - OrbSize.Minimum);
            float x = Start + Length * fraction;
            MenuInk.Box(g, MenuInk.Rgb(0x44536b), Start, 12, Length, 4, 2);
            if (x > Start) MenuInk.Box(g, MenuInk.Accent, Start, 12, Math.Max(4, x - Start), 4, 2);
            if (hot || Dragging) MenuInk.Box(g, Color.FromArgb(53, MenuInk.Accent), x - 11, 3, 22, 22, 11);
            MenuInk.Box(g, MenuInk.Text, x - 7, 7, 14, 14, 7);
        }

        internal bool Begin(Point point)
        {
            if (!slider.Available || !slider.Bounds.Contains(point)) return false;
            slider.Select();
            Dragging = true;
            Drag(point.X);
            return true;
        }

        internal void Drag(int x)
        {
            float t = ((x - slider.Bounds.Left) / slider.Zoom - Start) / Length;
            Set(OrbSize.Minimum + (int)Math.Round((OrbSize.Maximum - OrbSize.Minimum) * t));
        }

        internal bool HandleKey(Keys key)
        {
            if (!slider.Selected) return false;
            if (key == Keys.Left || key == Keys.Right) Set(percent + (key == Keys.Left ? -1 : 1));
            else if (key == Keys.Home || key == Keys.End) Set(key == Keys.Home ? OrbSize.Minimum : OrbSize.Maximum);
            else return false;
            return true;
        }

        void Set(int value)
        {
            value = OrbSize.Clamp(value);
            if (value == percent) return;
            percent = value;
            UpdateCaption();
            timer.Start();
        }

        void UpdateCaption()
        {
            slider.AccessibleName = "悬浮球大小 " + percent + "%";
            slider.Invalidate();
            reset.Invalidate();
        }

        void Flush()
        {
            if (!timer.Enabled) return;
            timer.Stop();
            preview(percent);
        }

        internal void Finish()
        {
            Dragging = false;
            Flush();
            finish();
        }

        public void Dispose() { timer.Dispose(); }
    }
}
