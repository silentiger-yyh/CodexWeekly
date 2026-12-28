using System;

namespace CodexWeekly
{
    // The same time-based spring runs at any desktop refresh rate.
    internal sealed class OrbMotion
    {
        internal double Phase, X, Y, Tilt, Hover;
        private double px, py, velocity, entered = -10;
        internal bool Inside;
        public double Entry
        {
            get {
                return Phase - entered;
            }
        }
        public void Pointer(bool inside, double x, double y)
        {
            if (inside && !Inside && Entry > 1.05)
                entered = Phase;
            Inside = inside;
            px = inside ? x : 0;
            py = inside ? y : 0;
        }
        public void Reset(bool restart)
        {
            if (restart)
                Phase = 0;
            entered = -10;
            Inside = false;
            Hover = X = Y = Tilt = velocity = px = py = 0;
        }
        public void Step(double dt)
        {
            dt = Math.Min(.05, Math.Max(0, dt));
            Phase += dt;
            const double decay = 4.6, omega = 7.6707235643;
            double target = px * 3.6, offset = Tilt - target;
            double a = Math.Exp(-decay * dt), c = a * Math.Cos(omega * dt), s = a * Math.Sin(omega * dt) / omega;
            Tilt = target + offset * c + (velocity + decay * offset) * s;
            velocity = velocity * c - (decay * velocity + 80 * offset) * s;
            double k = 1 - Math.Exp(-8 * dt);
            X += (px - X) * k;
            Y += (py - Y) * k;
            Hover += ((Inside ? 1 : 0) - Hover) * k;
        }
    }
}
