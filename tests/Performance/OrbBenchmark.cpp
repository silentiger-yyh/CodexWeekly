#include "OrbRenderer.h"
#include <algorithm>
#include <array>
#include <chrono>
#include <cstdio>
#include <malloc/malloc.h>
#include <memory>

static size_t heapBytes() {
    malloc_statistics_t stats{};
    malloc_zone_statistics(nullptr, &stats);
    return stats.size_in_use;
}

static bool measure(int side) {
    using Clock = std::chrono::steady_clock;
    constexpr int frames = 120;
    std::unique_ptr<OrbRenderer, decltype(&orbDestroy)> art(orbCreate(side), orbDestroy);
    if (!art)
        return false;
    orbQuota(art.get(), 41, 50, 1);
    const auto *pixels = orbDraw(art.get(), 0);
    if (!pixels)
        return false;
    for (int i = 0; i < 30; ++i)
        orbDraw(art.get(), 1.0 / 60);

    std::array<double, 5> samples{};
    // Warm up allocator statistics before measuring the render loop.
    heapBytes();
    const auto startHeap = heapBytes();
    for (size_t i = 0; i < samples.size(); ++i) {
        orbPointer(art.get(), i % 2, 0.35, -0.7);
        auto start = Clock::now();
        for (int j = 0; j < frames; ++j) {
            if (orbDraw(art.get(), 1.0 / 60) != pixels) {
                std::fprintf(stderr, "Replaced %d px frame buffer\n", side);
                return false;
            }
        }
        samples[i] = std::chrono::duration<double, std::milli>(Clock::now() - start).count() / frames;
    }
    const auto endHeap = heapBytes();
    std::sort(samples.begin(), samples.end());
    std::printf("Neon %d px, %.3f ms/frame median, heap %zu to %zu bytes\n", side, samples[samples.size() / 2],
                startHeap, endHeap);
    // Leave timing for comparisons on the same machine. CI hosts vary in speed.
    if (endHeap > startHeap + 64 * 1024) {
        std::fprintf(stderr, "Unexpected heap growth for %d px surface\n", side);
        return false;
    }
    return true;
}

int main() {
    for (int side : {112, 224, 336}) {
        if (!measure(side))
            return 1;
    }
    return 0;
}
