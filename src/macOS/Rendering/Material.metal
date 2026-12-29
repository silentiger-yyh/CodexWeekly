#include <metal_stdlib>
using namespace metal;

struct Noise {
    texture3d<float> field;
};

constexpr sampler tile(coord::normalized, address::repeat, filter::linear);
constexpr sampler hold(coord::normalized, address::clamp_to_edge, filter::linear);
#define UNIFORM constant
#define ATLAS_FIELD texture2d<float> atlas;
#define ATLAS_PARAM texture2d<float> atlas,
#define SET_ATLAS(w) w.atlas = atlas;
#define SAMPLE_VOLUME(f, uv) f.field.sample(tile, uv)
#define SAMPLE_ATLAS(w, uv) w.atlas.sample(hold, uv)

#include "Scene.inc"

#ifdef BAKE
kernel void bake(texture3d<float> field [[texture(0)]], texture2d<float, access::write> atlas [[texture(1)]],
                 uint2 gid [[thread_position_in_grid]]) {
    if (gid.x >= atlas.get_width() || gid.y >= atlas.get_height()) return;
    float2 p = ((float2(gid) + 128.5) / 1536. - .5) * 2.6;
    atlas.write(back(Noise{field}, p), gid);
}
#endif

kernel void draw(texture3d<float> field [[texture(0)]], texture2d<float> atlas [[texture(1)]],
                 texture2d<float, access::write> image [[texture(2)]], constant float4* params [[buffer(0)]],
                 uint2 gid [[thread_position_in_grid]]) {
    if (gid.x >= image.get_width() || gid.y >= image.get_height()) return;
    image.write(renderPixel(Noise{field}, atlas, float2(gid), image.get_width(), params[0], params[1]), gid);
}
