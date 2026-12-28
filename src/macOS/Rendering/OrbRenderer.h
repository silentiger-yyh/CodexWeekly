#pragma once
#include <stdint.h>

// Shared with the Core Animation themes via the Swift bridging header.
#define WEEKLY_RING_WIDTH 2.8
#define WEEKLY_TRACK_WIDTH 2.5

#ifdef __cplusplus
extern "C" {
#endif
typedef struct OrbRenderer OrbRenderer;
OrbRenderer *orbCreate(int side);
void orbDestroy(OrbRenderer *art);
void orbPointer(OrbRenderer *art, int inside, double x, double y);
void orbPause(OrbRenderer *art);
void orbQuota(OrbRenderer *art, double left, double goal, int valid);
// Returned BGRA8 pixels stay valid until the next draw or destruction.
const uint32_t *orbDraw(OrbRenderer *art, double seconds);
#ifdef __cplusplus
}
#endif
