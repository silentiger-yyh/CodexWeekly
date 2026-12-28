using System;
using System.Drawing;

namespace CodexWeekly
{
    internal interface IDesktopView
    {
        bool ShownNow { get; }
        bool Tucked { get; }
        bool Interacting { get; }
        Rectangle Box { get; }
        double Scale { get; }
        void MoveTo(Rectangle box);
        void Prepare(WidgetMode mode, double left, double top, bool pin, bool motion);
        void Pin(bool value);
        void Animate(bool value);
        void SetTheme(OrbTheme theme);
        void SetOrbSize(int percent);
        void Tuck(DockSide side);
        void Expand(bool animate);
        void Reveal();
        void Hide();
        void Finish();
        string Draw(Quota q, DateTimeOffset now, bool busy, string error, bool expired);
    }
}
