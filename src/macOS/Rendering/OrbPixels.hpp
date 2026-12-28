#pragma once

#include <algorithm>
#include <cstdint>

namespace orb {
constexpr double Pi = 3.14159265358979323846;
using Pixel = uint32_t;
constexpr double Tau = 2 * Pi;
static constexpr Pixel Opaque = 0xff000000u;
inline double Sat(double a) { return std::clamp(a, 0.0, 1.0); }
inline Pixel Mix(Pixel a, Pixel b, int k) {
    if (k <= 0)
        return a;
    if (k >= 256)
        return b;
    Pixel rb = (a & 0xff00ff) * (256 - k) + (b & 0xff00ff) * k;
    Pixel g = (a & 0xff00) * (256 - k) + (b & 0xff00) * k;
    return Opaque | ((rb >> 8) & 0xff00ff) | ((g >> 8) & 0xff00);
}
// The opaque lens blends many layers per pixel. Keep RGB in separate
// 16-bit lanes so a single weighted sum interpolates all three. With
// weights in [0,256] no channel can overflow before the shift by eight.
struct LensColor {
    static constexpr uint64_t Mask = 0xff00ff00ff;
    uint64_t lanes;
    constexpr LensColor(Pixel p = 0) : lanes((uint64_t(p & 0xff0000) << 16) | ((p & 0xff00) << 8) | (p & 0xff)) {}
    void blend(LensColor tint, int k) { lanes = ((lanes * (256 - k) + tint.lanes * k) >> 8) & Mask; }
    void applyGlass(Pixel glass) {
        // As in Composite(), the foreground is already premultiplied.
        lanes = (((lanes * (256 - (glass >> 24))) >> 8) & Mask) + LensColor(glass).lanes;
    }
    Pixel pixel() const {
        return Opaque | Pixel(((lanes >> 16) & 0xff0000) | ((lanes >> 8) & 0xff00) | (lanes & 0xff));
    }
};
inline Pixel Grad(Pixel a, Pixel b, Pixel c, double t) {
    return t < .52 ? Mix(a, b, int(t * 492.31)) : Mix(b, c, int((t - .52) * 533.33));
}
inline void Over(Pixel &p, int &alpha, Pixel color, int amount) {
    p = Mix(p, color, amount);
    alpha += ((256 - alpha) * amount) >> 8;
}
inline Pixel Composite(Pixel p, Pixel src, int remain) {
    Pixel under = (((p & 0xff00ff) * remain >> 8) & 0xff00ff) | (((p & 0xff00) * remain >> 8) & 0xff00);
    return Opaque | (under + (src & 0xffffff));
}
inline double Sq(double v) { return v * v; }
inline double Bell(double x) { return 1 / (1 + x * x); }
inline double Glow(double x, double y) { return 1 / Sq(1 + x * x + y * y); }
inline double S(double a, double b, double v) {
    double k = Sat((v - a) / (b - a));
    return k * k * (3 - 2 * k);
}
inline uint8_t Alpha(double v) { return (uint8_t)(255 * Sat(v) + .5); }
inline Pixel OverPixel(Pixel p, Pixel color, int a) {
    if (a <= 0)
        return p;
    if (a >= 256)
        return Opaque | color;
    int alpha = (int)((uint32_t)p >> 24);
    int outAlpha = alpha + (((255 - alpha) * a + 127) >> 8);
    return (Pixel(outAlpha) << 24) | (Mix(p, color, a) & 0xffffff);
}
} // namespace orb
