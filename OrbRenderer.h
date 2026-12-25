#pragma once
#include <stdint.h>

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
