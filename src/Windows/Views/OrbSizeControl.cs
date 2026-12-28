using System;
using System.Drawing;
using Forms = System.Windows.Forms;

namespace CodexWeekly
{
    internal sealed class OrbSizeControl : Forms.UserControl
    {
        readonly Forms.TrackBar slider;
        readonly Forms.Button value;
        readonly Forms.Timer previewTimer = new Forms.Timer { Interval = 24 };
        readonly Action<int> preview;
        readonly Action finish;

        internal OrbSizeControl(int percent, Font font, Action<int> preview, Action finish)
        {
            this.preview = preview;
            this.finish = finish;
            AutoScaleMode = Forms.AutoScaleMode.None;
            Font = font;
            BackColor = SystemColors.Menu;
            var title = new Forms.Label { Text = "悬浮球大小", TextAlign = ContentAlignment.MiddleLeft,
                                          ForeColor = SystemColors.MenuText };
            value = new Forms.Button { AccessibleName = "恢复悬浮球原始大小", FlatStyle = Forms.FlatStyle.Flat,
                                       TextAlign = ContentAlignment.MiddleRight, Cursor = Forms.Cursors.Hand };
            value.FlatAppearance.BorderSize = 0;
            slider = new Forms.TrackBar { AccessibleName = title.Text,
                                          AutoSize = false,
                                          TickStyle = Forms.TickStyle.None,
                                          Minimum = OrbSize.Minimum,
                                          Maximum = OrbSize.Maximum,
                                          Value = percent,
                                          LargeChange = 10 };
            Controls.AddRange(new Forms.Control[] { title, value, slider });
            Size = new Size(184, 50);
            title.SetBounds(4, 0, 118, 23);
            value.SetBounds(122, 0, 57, 23);
            slider.SetBounds(0, 23, 184, 26);
            float dpi = (float)BallWindow.SystemScale();
            Scale(new SizeF(dpi, dpi));
            SetCaption();

            // Coalesce high-frequency drag events before rebuilding the pixel surface.
            previewTimer.Tick += delegate
            {
                FlushPreview();
            };
            slider.ValueChanged += delegate
            {
                SetCaption();
                previewTimer.Start();
            };
            slider.MouseUp += delegate
            {
                Finish();
            };
            slider.KeyUp += delegate
            {
                Finish();
            };
            value.Click += delegate
            {
                slider.Value = OrbSize.Standard;
                Finish();
            };
        }

        void SetCaption()
        {
            value.Text = slider.Value + "%";
            value.ForeColor = slider.Value == OrbSize.Standard ? SystemColors.MenuText : SystemColors.HotTrack;
        }

        void FlushPreview()
        {
            if (!previewTimer.Enabled)
                return;
            previewTimer.Stop();
            preview(slider.Value);
        }

        internal void Finish()
        {
            FlushPreview();
            finish();
        }

        protected override void Dispose(bool disposing)
        {
            if (disposing)
                previewTimer.Dispose();
            base.Dispose(disposing);
        }
    }
}
