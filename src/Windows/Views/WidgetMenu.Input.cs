using System.Windows.Forms;

namespace CodexWeekly
{
    internal sealed partial class WidgetMenu
    {
        // ToolStrip forwards pointer events to the item under the cursor. Capture
        // the entire gesture so releasing over another row cannot activate it.
        protected override void OnMouseDown(MouseEventArgs e)
        {
            if (e.Button == MouseButtons.Left && size.Begin(e.Location))
                Capture = true;
            else
                base.OnMouseDown(e);
        }

        protected override void OnMouseMove(MouseEventArgs e)
        {
            if (size.Dragging) size.Drag(e.X);
            else base.OnMouseMove(e);
        }

        protected override void OnMouseUp(MouseEventArgs e)
        {
            if (!size.Dragging)
            {
                base.OnMouseUp(e);
                return;
            }
            size.Drag(e.X);
            size.Finish();
            Capture = false;
        }

        protected override bool ProcessCmdKey(ref Message message, Keys keyData)
        {
            return Navigate(keyData) || base.ProcessCmdKey(ref message, keyData);
        }

        protected override bool ProcessDialogKey(Keys keyData)
        {
            return Navigate(keyData) || base.ProcessDialogKey(keyData);
        }

        internal bool Navigate(Keys key)
        {
            if (gallery && (key == Keys.Escape || key == Keys.Back))
            {
                ChangePage(false);
                themes.Select();
                return true;
            }
            if (!gallery && size.HandleKey(key)) return true;
            if (key != Keys.Up && key != Keys.Down && key != Keys.Left && key != Keys.Right) return false;
            int start = gallery ? mainCount : 0;
            int end = gallery ? Items.Count - 1 : mainCount - 1;
            int current = start;
            while (current <= end && !Items[current].Selected) current++;
            int step = key == Keys.Left || key == Keys.Up ? -1 : 1;
            if (!gallery && current < end && Items[current] == themes && key == Keys.Right)
            {
                ChangePage(true);
                Items[mainCount + 1 + OrbThemes.All.IndexOf(settings.Theme)].Select();
                return true;
            }
            int stride = gallery && (key == Keys.Up || key == Keys.Down) ? PanelWidth / TileWidth : 1;
            int next = current + step * stride;
            if (gallery && current == start && step > 0) next = start + 1;
            else if (gallery && next < start && current > start) next = start;
            if (next > end) next = start;
            else if (next < start) next = end;
            if (!Items[next].Enabled) next = step > 0 ? start + 1 : end;
            Items[next].Select();
            if (gallery) HoverTheme(next == start ? null : OrbThemes.All[next - start - 1]);
            return true;
        }
    }
}
