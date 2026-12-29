// Shared by Metal and Shader Model 5. Coordinates are in orb radii, with +Y pointing up.
// The platform header supplies the samplers, noise field and optional precomputed scenery.
UNIFORM float pi = 3.14159265358979f, tau = 6.283185307179586f;
UNIFORM float3 paper = float3(0.932f, 0.971f, 1.00f);
UNIFORM float3 plate = float3(11, 14, 20) / 255.;

inline float sq(float x) {
    return x * x;
}

inline float ss(float a, float b, float x) {
    float u = saturate((x - a) / (b - a));
    return u * u * (3. - 2. * u);
}

inline float bell(float r, float rad) {
    return exp(-sq(r / rad));
}

inline float len2(float2 v) {
    return dot(v, v);
}

inline float len2(float3 v) {
    return dot(v, v);
}

inline float2 polar(float a) {
    return float2(cos(a), sin(a));
}

inline float2 perp(float2 p) {
    return float2(-p.y, p.x);
}

inline float2 turn(float2 p, float a) {
    float2 v = polar(a);
    return p * v.x + perp(p) * v.y;
}

inline float pos(float x) {
    return max(0., x);
}

inline float sp(float x, float p) {
    return pow(max(0., x), p);
}

inline float sdist(float2 p, float2 a, float2 b) {
    float2 d = b - a;
    return length(p - a - d * saturate(dot(p - a, d) / dot(d, d)));
}

inline float box(float2 p, float2 b) {
    float2 d = abs(p) - b;
    return length(max(d, 0.)) + min(max(d.x, d.y), 0.);
}

inline float hash(float2 p) {
    float3 p3 = fract(p.xyx * .1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

inline float3 h3(float2 p) {
    float3 k = fract(p.xyx * float3(.1031, .1030, .0973));
    k += dot(k, k.yxz + 33.33);
    return fract((k.xxy + k.yzz) * k.zyx);
}

inline float H(float x) {
    return hash(float2(x + .182, 3.68));
}

inline float3 cold(float x) {
    return mix(float3(.46, .68, 1.), float3(1., .832, .597), x);
}

inline float3 mist(float3 a, float3 b, float x) {
    return mix(a, b, saturate(x));
}

inline float3 film(float3 c) {
    float3 d = max(0., c - .79);
    return clamp(c - d + .21 * (1. - exp(-d / .21)), 0., 1.);
}

inline float voro(float2 p) {
    float2 i = floor(p), q = fract(p);
    float f = 2., s = 3.;
    for (int y = -1; y <= 1; y++)
        for (int x = -1; x <= 1; x++) {
            float2 b = float2(x, y);
            float2 z = b + h3(i + b).xy - q;
            float m = len2(z);
            s = min(s, max(m, f));
            f = min(f, m);
        }
    return sqrt(s) - sqrt(f);
}

struct Scene {
    Noise f;
    ATLAS_FIELD
    float t, a, px;
    float amount, pace;
    float2 pointer;
    float hover, highlight;
};

float4 backgroundAt(Scene w, float2 p) {
    // Preserve the original 1536-sample grid. Skip the unused border outside
    // the sphere and its reflections. Work in texel space to align pixel centers.
    return SAMPLE_ATLAS(w, ((.5 + p / 2.6) * (1536. / 1280.) - .1));
}

float4 sampleNoise(Noise f, float3 p) {
    float3 cell = floor(p), u = p - cell;
    float3 uv = (cell + u * u * (3. - 2. * u) + .5) / 128.;
    return SAMPLE_VOLUME(f, uv) * 2. - 1.;
}

float valueNoise(Noise f, float3 p) {
    return sampleNoise(f, p).x;
}

float valueNoise(Noise f, float2 p) {
    return valueNoise(f, float3(p, 7.));
}

float fractal(Noise f, float3 p, int count = 5, float gain = .5) {
    float r = 0., amp = .94;
    for (int i = 0; i < count; i++) {
        r += valueNoise(f, p) * amp;
        p = p * 2.033 + float3(11.3, -3.5, 8.65);
        amp *= gain;
    }
    return r;
}

float fractal(Noise f, float2 p, int count = 5, float gain = .5) {
    return fractal(f, float3(p, 7.), count, gain);
}

float ridgeNoise(Noise f, float3 p, int count = 5, float gain = .54) {
    float r = 0., amp = .58;
    for (int i = 0; i < count; i++) {
        r += abs(valueNoise(f, p)) * amp;
        p = p * 2.073 + float3(-4.2, 2.8, 7.15);
        amp *= gain;
    }
    return r;
}

float drift(Noise f, float2 p, float2 v, float t, int count = 4) {
    return mix(fractal(f, p - v * t, count), fractal(f, p + v * (1. - t), count), ss(0., 1., t));
}

float3 nebula(Noise f, float2 p, float a, float3 tint) {
    float2 q = turn(p, .43);
    q.y -= .18;
    float r = fractal(f, q * float2(3, 7) + .6, 7, .65);
    float dark = ridgeNoise(f, float3(q * float2(7, 13) + .2, 3.), 6, .59);
    return tint * (.4 + .6 * bell(q.y + r * .10, .35)) * max(.0, (.8 + r * .47) - dark);
}

float3 stars(float2 p, float a, float scale, float sz = 1., float dens = .24) {
    float2 g = p * scale;
    float2 id = floor(g);
    float3 h = h3(id + .348);
    float2 v = fract(g) - .2 - .6 * h.xy;
    float b = ss(1. - dens, 1., h.z);
    float d = length(v) / (sz * (.018 + .036 * b));
    return cold(h.x) * b * (.74 + .26 * sin(2. * a + 25 * h.y)) * (exp(-d * d) + .1 * exp(-.48 * d));
}

float3 motes(float2 p, float t, float2 dir, float amount, float radius, float density = .37, float flutter = .10) {
    float2 g = p * amount, offset = round(dir) * t;
    float2 cell = floor(g - offset);
    float2 tile = cell;
    if (abs(dir.y) > 0.)
        tile = cell - floor(cell.y / dir.y) * dir;
    else if (abs(dir.x) > 0.)
        tile = cell - floor(cell.x / dir.x) * dir;
    float3 v = h3(tile + .17);
    float2 z = fract(g - offset) - .5 - .53 * (v.xy - .5);
    z.x += flutter * sin(tau * t + v.z * 38.);
    float rad = radius * amount * (.37 + .8 * v.y);
    float r = length(z) / rad;
    return float3((bell(r, 1.) + .23 * bell(r, 2.2)) * ss(1. - density, 1., v.z), v.y, r);
}

inline float3 halo(float2 p, float2 sun, float r, float3 c) {
    float d = length(p - sun);
    return c * (ss(r + .004, r - .004, d) + .51 * exp(-abs(d - r) * 9.) + .28 * exp(-d * 2.3));
}
