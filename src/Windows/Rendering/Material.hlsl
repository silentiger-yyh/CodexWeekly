Texture3D<float4> noiseField : register(t0);
Texture2D<float4> atlas : register(t1);
SamplerState wrapSampler : register(s0);
SamplerState edgeSampler : register(s1);
RWTexture2D<float4> image : register(u0);

cbuffer Parameters : register(b0) {
    float4 frame;
    float4 pointer;
};

struct Noise {
    uint unused;
};

#define mix lerp
#define fract frac
#define UNIFORM static const
#define ATLAS_FIELD
#define ATLAS_PARAM
#define SET_ATLAS(w)
#define SAMPLE_VOLUME(f, uv) noiseField.SampleLevel(wrapSampler, uv, 0)
#define SAMPLE_ATLAS(w, uv) atlas.SampleLevel(edgeSampler, uv, 0)

#include "Scene.inc"

#ifdef BAKE
[numthreads(8, 8, 1)]
void bake(uint3 gid : SV_DispatchThreadID) {
    uint width, height;
    image.GetDimensions(width, height);
    if (gid.x >= width || gid.y >= height) return;
    float2 p = ((float2(gid.xy) + .5) / float2(width, height) - .5) * (1280. / 1536.) * 2.6;
    image[gid.xy] = back((Noise)0, p);
}
#endif

[numthreads(8, 8, 1)]
void draw(uint3 gid : SV_DispatchThreadID) {
    uint width, height;
    image.GetDimensions(width, height);
    if (gid.x >= width || gid.y >= height) return;
    // The staging surface is RGBA8. The layered window consumes premultiplied BGRA.
    image[gid.xy] = renderPixel((Noise)0, float2(gid.xy), float(width), frame, pointer).bgra;
}
