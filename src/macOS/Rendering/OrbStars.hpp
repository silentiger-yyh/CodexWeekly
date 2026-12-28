#pragma once

#include "OrbPixels.hpp"
#include <cmath>
#include <cstdlib>

namespace orb {
struct StarField {
    // Keep size and pulse cadence independent of position and color.
    struct Star {
        double Phase, Speed, Radius, Sin, Cos;
        Star(double size, double phase, double period) {
            Radius = size;
            Phase = phase;
            Speed = 2 * Pi / period;
            Cos = std::cos(.27 * std::sin(phase * 7));
            Sin = std::sin(.27 * std::sin(phase * 7));
        }
    };
    static constexpr double StarScale = 1.5;
    static constexpr int StarCount = 13;
    inline static const Star StarsOnRim[StarCount] = {
        Star(3.65, .18, 3.68),  Star(1.14, 2.48, 2.31), Star(1.47, 4.9, 3.24),  Star(3.2, 2.89, 4.13),
        Star(1.13, .21, 2.9),   Star(2.05, 4.8, 3.73),  Star(1.15, 1.42, 2.65), Star(3.18, .95, 3.01),
        Star(1.36, 4.37, 2.53), Star(1.54, 1.3, 3.43),  Star(2.77, 4.25, 4.24), Star(1.18, .8, 2.35),
        Star(1.81, 2.53, 3.36)};
    static constexpr Pixel StarPalette[] = {0x00daff, 0x217bff, 0x784cff, 0xc345ff,
                                            0xff38bb, 0x944aff, 0x4190ff, 0x00e1d4};
    // Seed once. Use animation time rather than random values per frame:
    // a hidden or paused widget resumes exactly where it stopped.
    const double SkyOffset = arc4random() * (Tau / 4294967296.0);
    void SampleStar(int index, double seconds, double &x, double &y, Pixel &color, double &visibility) const {
        const auto &star = StarsOnRim[index];
        double life = (seconds * 2.28 + index + .22 * std::sin(star.Phase + SkyOffset)) / StarCount;
        double cycle = std::floor(life), age = life - cycle;
        visibility = S(0, .115, age) * S(1, .87, age);

        // Spread simultaneous births around the entire dial. A new position
        // is chosen only at zero opacity, never during visible movement.
        double serial = cycle * StarCount - index;
        double seed = SkyOffset + serial * 2.173 + star.Phase;
        double angle = SkyOffset + serial * (Tau * 7 / 17 + .006) + .081 * std::cos(seed) +
                       .149 * std::sin(age * 4.12 + seed) + .072 * std::sin(seconds * .81 + index * .73);
        double distance = 40.9 + 1.31 * std::sin(seed + age * 5.7) + .57 * std::cos(seconds * 1.36 + seed);
        x = distance * std::sin(angle);
        y = -distance * std::cos(angle);

        double hue = seed * 1.63 + age * (3.71 + .88 * std::sin(seed)) + .19 * std::sin(seconds * 1.4 + seed);
        double segment = std::floor(hue);
        int first = (int)(segment - 8 * std::floor(segment / 8));
        color = Mix(StarPalette[first], StarPalette[(first + 1) % 8], (int)(256 * S(0, 1, hue - segment)));
    }
};
} // namespace orb
