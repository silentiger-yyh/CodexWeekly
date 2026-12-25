using System;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Media.Animation;
using RectPx = System.Drawing.Rectangle;

namespace CodexWeekly
{
    internal enum DockSide { None, Left, Top, Right, Bottom }

    internal static class DockGeometry
    {
        // All screen coordinates use physical pixels. The panel has 15 DIPs of shadow
        // inside the outer window. A further 9 DIPs give a 24-DIP snap distance.
        public static DockSide Nearest(RectPx box, RectPx area, double dpi)
        {
            if (!box.IntersectsWith(area)) return DockSide.None;
            int[] gaps = { box.Left - area.Left, box.Top - area.Top,
                           area.Right - box.Right, area.Bottom - box.Bottom };
            double best = 9 * dpi;
            DockSide result = DockSide.None;
            for (int i = 0; i < gaps.Length; ++i)
            {
                if (gaps[i] > best || (result != DockSide.None && gaps[i] == best)) continue;
                result = (DockSide)(i + 1);
                best = gaps[i];
            }
            return result;
        }

        public static RectPx Place(RectPx box, RectPx area, DockSide side)
        {
            int right = Math.Max(area.Left, area.Right - box.Width);
            int bottom = Math.Max(area.Top, area.Bottom - box.Height);
            int x = side == DockSide.Left ? area.Left : side == DockSide.Right ? right :
                Math.Max(area.Left, Math.Min(box.X, right));
            int y = side == DockSide.Top ? area.Top : side == DockSide.Bottom ? bottom :
                Math.Max(area.Top, Math.Min(box.Y, bottom));
            return new RectPx(x, y, box.Width, box.Height);
        }

        public static RectPx Resize(RectPx old, RectPx current, RectPx area, DockSide side)
        {
            int dx = old.Width - current.Width, dy = old.Height - current.Height;
            bool onVertical = side == DockSide.Left || side == DockSide.Right;
            bool onHorizontal = side == DockSide.Top || side == DockSide.Bottom;
            // Preserve the handle's centre along the edge. Away from edges, keep the
            // heading still, with room to expand towards the interior of the screen.
            int x = old.X + (onHorizontal ? dx / 2 :
                old.Left - area.Left > area.Right - old.Right ? dx : 0);
            int y = old.Y + (onVertical ? dy / 2 : 0);
            return Place(new RectPx(x, y, current.Width, current.Height), area, side);
        }
    }

    internal sealed class HideDelay
    {
        public const int DelayMs = 650;
        private long outside = -1, earliest;
        public void Reset(long now, int graceMs)
        {
            outside = -1;
            earliest = now + graceMs;
        }
        public bool Due(long now, bool pointerInside, bool interacting)
        {
            if (pointerInside || interacting) { outside = -1; return false; }
            if (outside < 0) outside = now;
            return now >= earliest && now - outside >= DelayMs;
        }
    }

    // The window stays on its own monitor. When collapsed, the native input region
    // is only the narrow handle, so it cannot intercept clicks on the desktop behind it.
    internal static class WindowFrame
    {
        [StructLayout(LayoutKind.Sequential)]
        private struct Edges { public int Left, Top, Right, Bottom; }
        [DllImport("user32.dll")] private static extern bool GetWindowRect(IntPtr h, out Edges r);
        [DllImport("user32.dll")] private static extern bool SetWindowPos(IntPtr h, IntPtr after,
            int x, int y, int w, int height, uint flags);
        [DllImport("gdi32.dll")] private static extern IntPtr CreateRectRgn(int l, int t, int r, int b);
        [DllImport("gdi32.dll")] private static extern bool DeleteObject(IntPtr region);
        [DllImport("user32.dll")] private static extern int SetWindowRgn(IntPtr h, IntPtr region, bool redraw);

        private static IntPtr Handle(Window w) { return new WindowInteropHelper(w).Handle; }
        public static RectPx Bounds(Window w)
        {
            Edges r;
            return GetWindowRect(Handle(w), out r) ? RectPx.FromLTRB(r.Left, r.Top, r.Right, r.Bottom) : RectPx.Empty;
        }
        public static double Scale(Visual w)
        {
            var source = PresentationSource.FromVisual(w);
            return source == null || source.CompositionTarget == null ? 1 : source.CompositionTarget.TransformToDevice.M11;
        }
        public static void Position(Window w, RectPx target)
        {
            if (target.IsEmpty) return;
            // Retain size, z-order, owner, and focus.
            SetWindowPos(Handle(w), IntPtr.Zero, target.X, target.Y, 0, 0, 0x0001 | 0x0004 | 0x0010 | 0x0200);
        }
        public static void LimitTo(Window w, FrameworkElement tab)
        {
            if (w == null) return;
            IntPtr handle = Handle(w);
            if (handle == IntPtr.Zero) return;
            if (tab == null) { SetWindowRgn(handle, IntPtr.Zero, true); return; }
            if (!tab.IsVisible || tab.ActualWidth <= 0 || tab.ActualHeight <= 0) return;
            var origin = tab.PointToScreen(new Point());
            var end = tab.PointToScreen(new Point(tab.ActualWidth, tab.ActualHeight));
            RectPx box = Bounds(w);
            IntPtr r = CreateRectRgn((int)Math.Floor(origin.X) - box.X, (int)Math.Floor(origin.Y) - box.Y,
                (int)Math.Ceiling(end.X) - box.X, (int)Math.Ceiling(end.Y) - box.Y);
            // Windows owns the region only upon a successful call.
            if (r != IntPtr.Zero && SetWindowRgn(handle, r, true) == 0) DeleteObject(r);
        }
    }

    internal sealed class EdgePanel
    {
        public readonly Grid Surface = new Grid { ClipToBounds = true, UseLayoutRounding = true };
        public readonly Border Handle;
        private readonly Border stripe;
        private readonly Grid body;
        private int transition;
        private DockSide side;
        public bool Tucked { get; private set; }

        public EdgePanel(Grid body)
        {
            this.body = body;
            stripe = new Border {
                CornerRadius = new CornerRadius(2),
                Background = new SolidColorBrush(Color.FromRgb(112,229,193))
            };
            Handle = new Border {
                Visibility = Visibility.Collapsed, Child = stripe, Cursor = Cursors.Hand,
                Background = new SolidColorBrush(Color.FromRgb(27,35,43)),
                BorderBrush = new SolidColorBrush(Color.FromRgb(62,78,85)), BorderThickness = new Thickness(1)
            };
            AutomationProperties.SetName(Handle, "展开 Codex 周额度");
            Surface.Children.Add(body);
            Surface.Children.Add(Handle);
        }

        private void AlignHandle(DockSide edge)
        {
            bool vertical = edge == DockSide.Left || edge == DockSide.Right;
            Handle.Width = vertical ? 10 : 58;
            Handle.Height = vertical ? 58 : 10;
            stripe.Width = vertical ? 3 : 28;
            stripe.Height = vertical ? 28 : 3;
            Handle.HorizontalAlignment = edge == DockSide.Left ? HorizontalAlignment.Left :
                edge == DockSide.Right ? HorizontalAlignment.Right : HorizontalAlignment.Center;
            Handle.VerticalAlignment = edge == DockSide.Top ? VerticalAlignment.Top :
                edge == DockSide.Bottom ? VerticalAlignment.Bottom : VerticalAlignment.Center;
            Handle.CornerRadius = edge == DockSide.Left ? new CornerRadius(0,5,5,0) :
                edge == DockSide.Right ? new CornerRadius(5,0,0,5) :
                edge == DockSide.Top ? new CornerRadius(0,0,5,5) : new CornerRadius(5,5,0,0);
        }

        public void Tuck(DockSide edge, bool animate)
        {
            if (edge == DockSide.None || Tucked) return;
            side = edge;
            Tucked = true;
            AlignHandle(edge);
            Handle.Visibility = Visibility.Visible;
            body.IsHitTestVisible = false;
            Slide(true, animate);
        }
        public void Expand(bool animate)
        {
            if (!Tucked) return;
            Tucked = false;
            WindowFrame.LimitTo(Window.GetWindow(Surface), null);
            Handle.Visibility = Visibility.Collapsed;
            body.Visibility = Visibility.Visible;
            body.IsHitTestVisible = true;
            Slide(false, animate);
        }
        private void Slide(bool hiding, bool animate)
        {
            int sequence = ++transition;
            bool vertical = side == DockSide.Top || side == DockSide.Bottom;
            double distance = vertical ? Surface.ActualHeight : Surface.ActualWidth;
            if (side == DockSide.Top || side == DockSide.Left) distance = -distance;
            Action finish = delegate {
                if (transition != sequence) return;
                body.RenderTransform = Transform.Identity;
                if (hiding)
                {
                    body.Visibility = Visibility.Hidden;
                    Surface.UpdateLayout();
                    if (Tucked) WindowFrame.LimitTo(Window.GetWindow(Surface), Handle);
                }
            };
            if (!animate || !SystemParameters.ClientAreaAnimation || distance == 0) { finish(); return; }
            var slide = new TranslateTransform();
            var old = body.RenderTransform as TranslateTransform;
            double start = old != null ? (vertical ? old.Y : old.X) : (hiding ? 0 : distance);
            body.RenderTransform = slide;
            var animation = new DoubleAnimation(start, hiding ? distance : 0, TimeSpan.FromMilliseconds(145)) {
                EasingFunction = new QuadraticEase { EasingMode = hiding ? EasingMode.EaseIn : EasingMode.EaseOut }
            };
            animation.Completed += delegate { finish(); };
            slide.BeginAnimation(vertical ? TranslateTransform.YProperty : TranslateTransform.XProperty, animation);
        }
    }
}
