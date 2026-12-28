using System;
using System.Drawing;
using System.Windows.Forms;
using System.Windows.Forms.Layout;

namespace CodexWeekly
{
    // Keep native menu selection, keyboard activation and accessibility. Each page
    // lays its items out in DIPs instead of using the system check/image gutters.
    internal class MenuButton : ToolStripButton
    {
        internal sealed class PageLayout : LayoutEngine
        {
            public override bool Layout(object container, LayoutEventArgs args)
            {
                var menu = (WidgetMenu)container;
                foreach (MenuButton button in menu.Items)
                    if (button.Available)
                        button.Place(menu.Zoom);
                return false;
            }
        }

        readonly Rectangle rect;
        readonly Action<Graphics, bool> draw;
        internal readonly bool CloseOnClick;
        internal float Zoom { get; private set; }

        internal MenuButton(string title, Rectangle rect, Action<Graphics, bool> draw, bool close = false)
        {
            this.rect = rect;
            this.draw = draw;
            CloseOnClick = close;
            Text = AccessibleName = title;
            AutoSize = AutoToolTip = false;
            Overflow = ToolStripItemOverflow.Never;
            Margin = Padding.Empty;
        }

        internal void Place(float scale)
        {
            Zoom = scale;
            SetBounds(Rectangle.FromLTRB((int)Math.Round(rect.Left * scale), (int)Math.Round(rect.Top * scale),
                                          (int)Math.Round(rect.Right * scale), (int)Math.Round(rect.Bottom * scale)));
        }

        protected override bool DismissWhenClicked { get { return CloseOnClick; } }

        protected override void OnPaint(PaintEventArgs e)
        {
            var g = e.Graphics;
            var state = g.Save();
            MenuInk.Prepare(g, Zoom);
            draw(g, Enabled && (Selected || Pressed));
            g.Restore(state);
        }
    }
}
