#define HUE_A float3(.69, .978, .481)
#define HUE_B float3(.236, .915, .479)
#define EDGE float3(.423, .781, .51)
#define GLASS .91
#define LABEL .75
#define REFRACT .079
UNIFORM float3 green = float3(.229, .955, .484);
UNIFORM uint digits[70] = {14, 17, 19, 21, 25, 17, 14, 4,  12, 4,  4,  4,  4,  14, 14, 17, 1, 2,
                           4,  8,  31, 30, 1,  1,  14, 1,  1,  30, 2,  6,  10, 18, 31, 2,  2, 31,
                           16, 16, 30, 1,  1,  30, 14, 16, 16, 30, 17, 17, 14, 31, 1,  2,  4, 8,
                           8,  8,  14, 17, 17, 14, 17, 17, 14, 14, 17, 17, 15, 1,  1,  14};

float pixel(float2 p, int digit, float soft) {
    int2 g = int2(floor(p));
    if (g.x < 0 || g.x > 4 || g.y < 0 || g.y > 6)
        return 0.;
    uint stripe = digits[digit * 7 + g.y];
    float on = (stripe >> (4 - g.x)) & 1;
    float2 u = fract(p) - .5;
    float r = length(u);
    return on * ss(.543 + soft, .239 - soft, r);
}

float3 waterfall(Scene w, float2 p, float index0) {
    float scale = 1. + index0 * .526;
    float2 q = p * float2(10.9, 7.35) * scale + .571 * index0;
    float id = floor(q.x);
    float portion = fract(q.x);
    float3 h = h3(float2(id + 15.38, index0 + 2.2));
    float speed = 1. + floor(2.33 * h.y);
    float shift = fract(w.t * speed + h.x);
    float rain = shift * 2.93 - 1.49;
    float delta = p.y + rain;
    float tail = delta - 2.93 * floor((delta + .154) / 2.93);
    float pulse = bell(tail, .068);
    float trail = exp(-pos(tail) * 2.11) * ss(-.071, .029, tail);
    float slide = 0.;
    if (index0 > .5)
        slide = shift * 16.;
    float y = q.y + slide;
    float row = floor(y) - 16. * floor(floor(y) / 16.);
    float3 rand = h3(float2(id, row) + 3.98 * index0);
    float emissive = (.065 + .131 * h.z + .94 * trail + .49 * pulse) * (.42 + .58 * rand.z);
    float2 local = float2(portion, 1. - fract(y)) * float2(7., 9.) - 1.;
    float trans = fract(w.t * 3. + rand.y);
    int digit = int(uint(floor(rand.x * 10.)) % 10u);
    float core = pixel(local, digit, .085);
    float third = pixel(local, int((uint(digit) + 7u) % 10u), .112);
    core = mix(core, third, .5 + .5 * cos(tau * trans));
    float3 tint = mix(float3(.062, .68, .27), float3(.62, .964, .35), .21 + .43 * h.x);
    float3 glow = tint * bell(portion - .5, .39) * (.512 * trail + .294 * pulse);
    float3 c = (tint + paper * .731 * pulse) * core * emissive * 1.93 + glow;
    c += tint * (.044 + .111 * trail) * bell(portion - .5, .027);
    c += float3(.181, .621, .21) * bell(portion - .063, .021) * .227 * trail;
    return c;
}

float3 art(Scene w, float2 p) {
    float r = length(p);
    float3 c = float3(.009, .044, .031) + green * .091 * r * r;
    float2 q = p;
    c += waterfall(w, q, 2.) * .117;
    c += waterfall(w, q, 1.) * .289;
    c += waterfall(w, q, .0) * 1.016;
    float g = fract(10.9 * p.x);
    c += float3(.343, .713, .391) * bell(g - .046, .022) * .103;
    c += green * bell(p.y - (1.41 - 2.82 * fract(w.t * 2.)), .11) * .086;
    c *= .893 + .113 * cos(724. * p.y);
    float a = atan2(p.y, p.x);
    float tick = abs(fract(a / tau * 120. + .5) - .5);
    c = mix(c, green * .188 + float3(.014, .017, .012), .69 * ss(.868, .89, r));
    c += green * .41 * ss(.17, .063, tick) * ss(.9, .916, r) * ss(.948, .939, r);
    c += green * .52 * bell(r - .884, .002);
    return c;
}
