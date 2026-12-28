#pragma once

#include <algorithm>
#include <cmath>

namespace orb {
// The same time-based spring runs at any desktop refresh rate.
struct OrbMotion {
    double Phase = 0, X = 0, Y = 0, Tilt = 0, Hover = 0;
    double px = 0, py = 0, velocity = 0, entered = -10;
    bool Inside = false;
    double Entry() const { return Phase - entered; }
    void Pointer(bool inside, double x, double y) {
        if (inside && !Inside && Entry() > 1.05)
            entered = Phase;
        Inside = inside;
        px = inside ? x : 0;
        py = inside ? y : 0;
    }
    void Reset(bool restart) {
        if (restart)
            Phase = 0;
        entered = -10;
        Inside = false;
        Hover = X = Y = Tilt = velocity = px = py = 0;
    }
    void Step(double dt) {
        dt = std::min(.05, std::max(0.0, dt));
        Phase += dt;
        constexpr double decay = 4.6, omega = 7.6707235643;
        double target = px * 3.6, offset = Tilt - target;
        double a = std::exp(-decay * dt), c = a * std::cos(omega * dt), s = a * std::sin(omega * dt) / omega;
        Tilt = target + offset * c + (velocity + decay * offset) * s;
        velocity = velocity * c - (decay * velocity + 80 * offset) * s;
        double k = 1 - std::exp(-8 * dt);
        X += (px - X) * k;
        Y += (py - Y) * k;
        Hover += ((Inside ? 1 : 0) - Hover) * k;
    }
};
} // namespace orb
