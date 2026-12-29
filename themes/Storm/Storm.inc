#define HAS_TRAIL

#define HUE_A float3(.843, .799, 1.)
#define HUE_B float3(.698, .401, 1.)
#define EDGE float3(.711, .571, .983)
#define GLASS .53
#define LABEL .56
#define BAKE
UNIFORM float3 plume = float3(.537, .234, 1.);
UNIFORM float3 iceblue = float3(.432, .601, .959);

float4 back(Noise f, float2 p) {
    float k = fractal(f, p * float2(3., 24.), 6, .61);
    float coast = -.519 + .087 * abs(p.x) + .063 * fractal(f, float2(p.x * 4.7, 6.), 7, .673);
    float shadow = ss(coast + .01, coast - .003, p.y);
    return float4(coast, shadow, k, 1.);
}

float path(Noise f, float y, float seed) {
    float n = fractal(f, float2(y * 5.31, seed), 7, .578);
    float e = valueNoise(f, float2(y * 41.1, seed + .371));
    return n * .118 + e * .021;
}

float bolt(Scene w, float2 p, float seed, float time) {
    float3 u = h3(float2(seed, 171.));
    float src = mix(-.57, .54, u.x);
    float xend = src * .68 + .279 * (u.z - .5);
    float y = .691 + .167 * u.y - p.y;
    if (y < -.15 || p.y < -.978)
        return 0.;
    float top = path(w.f, y, seed);
    float x = src + (xend - src) * y * .814 + top;
    float d = abs(p.x - x);
    float light = (bell(d, .0046) + .519 * bell(d, .013) + .176 * bell(d, .049) + .116 * bell(d, .127));
    for (int j = 0; j < 9; j++) {
        float3 v = h3(float2(float(j) + .41, seed + .536));
        float start = .913 * v.x + .025;
        float L = .09 + .53 * v.z;
        float h = y - start;
        if (h < 0. || h > L)
            continue;
        float ox = src + (xend - src) * start * .814 + path(w.f, start, seed);
        float drift = (v.y > .5 ? 1. : -1.) * (.33 + .89 * abs(v.y - .5));
        float u = seed + float(j) * 2.154;
        float nx = ox + h * drift + (path(w.f, h * 1.42, u) - path(w.f, .0, u)) * .371;
        float dist = abs(p.x - nx);
        float br = (bell(dist, .00252) + .36 * bell(dist, .008)) * .61 * ss(L, .015, h);
        light += br;
        if (h > .157) {
            float off = nx - drift * (h - .157) * 1.62 + .048 * fractal(w.f, float2(h * 11., u), 5, .59);
            light += bell(p.x - off, .0022) * .24 * ss(L, .157, h);
        }
    }
    float envelope = ss(-.021, .12, y) * ss(-.693, -.268, p.y);
    float rise = ss(1.34, .41, y - time * 2.79);
    return light * envelope * rise;
}

float3 clouds(Scene w, float2 p) {
    float a = w.a;
    float2 q = p * float2(2.4, 3.6) + .281 * polar(a);
    float3 L = normalize(float3(.55, .63, -.51));
    float transmission = 1.;
    float3 color = 0.;
    float osc = sin(a);
    float warp = fractal(w.f, float3(q * 1.6, 4.1 + .37 * osc), 5, .64);
    for (int j = 0; j < 14; j++) {
        float z = float(j) * .148;
        float3 v = float3(q + float2(.38, -.16) * z, z + .34 * osc);
        v += .27 * warp;
        float m = fractal(w.f, v, 5, .57);
        float den = ss(-.54, .56, m + .716 * p.y - .116);
        float occl = fractal(w.f, v + L * .174, 3, .55);
        float diff = saturate(.28 + .937 * (m - occl));
        float3 shade = mix(float3(.049, .038, .118), float3(.594, .487, .856), diff * diff);
        shade *= .67 + .57 * ss(-.31, .71, p.y);
        float scatter = den * .472;
        color += shade * scatter * transmission;
        transmission *= 1. - scatter;
    }
    float3 sky = mix(float3(.60, .314, .742), float3(.092, .104, .241), ss(-.53, .79, p.y));
    return color + transmission * sky;
}

float3 art(Scene w, float2 p) {
    float3 c = 0.;
    float a = w.a;
    bool ocean = p.y < -.57;
    float2 uv = p;
    float ripples = 0.;
    if (ocean) {
        ripples = fractal(w.f, float3(p * float2(7., 178.) + polar(3. * a), cos(2. * a)), 4, .62);
        uv = float2(p.x + .087 * ripples, -1.14 - p.y + .179 * ripples);
    }
    float4 terrain = backgroundAt(w, uv);
    c = clouds(w, uv);
    float intensity = 0.;
    for (int i = 0; i < 3; i++) {
        float offset = float(i) * .33333333;
        float total = w.t * 3. + offset;
        float k = floor(total);
        float t = fract(total);
        float seed = (k - 3. * floor(k / 3.)) + i * 14.213 + 3.278;
        float phase = sin(pi * t);
        float flash = sp(phase, 5.) * (.87 + .11 * cos(14. * t + .67 * seed));
        if (flash < .001)
            continue;
        float discharge = bolt(w, uv, seed, t);
        float x = mix(-.57, .54, h3(float2(seed, 171.)).x);
        float diffusion = bell(length((uv - float2(x, .484)) * float2(1.28, .92)), .471);
        float3 tint = mix(iceblue, plume, .7 + .27 * sin(seed));
        c += tint * flash * diffusion * (.44 + .141 * terrain.b);
        c += tint * flash * discharge * 1.56;
        c += paper * flash * sp(discharge, 2.) * .73;
        intensity += flash * discharge;
    }
    c += float3(.304, .098, .282) * bell(uv.y + .422, .089);
    c = mix(c, float3(.027, .017, .057) + .123 * c, terrain.g);
    if (ocean)
        c = c * .53 + float3(.042, .034, .096) + iceblue * .221 * ss(.287, 1.39, ripples);
    for (int rain = 0; rain < 2; rain++) {
        float2 q = turn(p, -.282);
        float2 v = q * float2(47. + rain * 7., 5.4 + 2. * rain);
        float speed = 24. + float(rain) * 8.;
        v.y += w.t * speed;
        float2 id = floor(v);
        id.y -= floor(id.y / speed) * speed;
        float3 h = h3(id + rain * .573);
        float2 g = fract(v) - .5 - (h.xy - .5) * .57;
        c += iceblue * bell(g.x, .039) * bell(g.y, .137) * ss(.57, .997, h.z) * .29;
    }
    return c;
}

float3 flight(Scene w, float2 p, float3 c, float r, float theta) {
    if (r < .879 || r > 1.263)
        return c;
    float3 signal = 0.;
    for (int i = 0; i < 3; i++) {
        float total = w.t * 3. + float(i) / 3.;
        float k = floor(total);
        float t = fract(total);
        float seed = (k - 3. * floor(k / 3.)) + i * 14.213 + 3.278;
        float3 v = h3(float2(seed, 171.));
        float fade = ss(.234, .448, t) * ss(.986, .569, t);
        if (fade < .001)
            continue;
        float x = mix(-.57, .54, v.x);
        float origin = acos(x);
        float dir = v.y < .496 ? -1. : 1.;
        float reach = (2.67 + .63 * v.z) * ss(.264, 1., t);
        float angle = origin - dir * reach;
        float d = tailAngle(theta * dir, angle * dir);
        if (d < -.263 || d > 2.11 || d > reach + .24)
            continue;
        float along = reach - d;
        float k0 = fractal(w.f, float2(along * 15.3, seed + .411), 5, .547);
        float k1 = fractal(w.f, float2(along * 23.6, seed + .948), 4, .57);
        float f = .013 + .042 * ss(.0, 1.32, d);
        float middle = .999 + .014 * sin(8.2 * along + seed) + f * k0;
        float dv = r - middle;
        float slope = .613 + .351 * ss(.9, .0, d);
        float env = ss(1.73, -.159, d) * ss(-.027, .014, d) * ss(-.071, .039, along);
        float3 tint = mix(float3(.327, .245, 1.), float3(.733, .332, 1.), v.z);
        float3 stroke = tint * (.316 * bell(dv, .054) + .541 * bell(dv, .021));
        stroke += .914 * paper * bell(dv, .009 * slope);
        float fork = dv - .054 * (.56 + k1) * ss(.026, .387, d);
        stroke += tint * .79 * bell(fork, .0061) + .33 * paper * bell(fork, .0039);
        for (int j = 0; j < 3; j++) {
            float s = along - .51 * j - .241 * v.y;
            float branch = dv - .43 * s - .018 * k1;
            stroke += .69 * mix(tint, paper, .37) * ss(.33, .06, s) * ss(.0, .041, s) * bell(branch, .0056);
        }
        float front =
            .999 + .014 * sin(8.2 * reach + seed) + .013 * fractal(w.f, float2(reach * 15.3, seed + .411), 5, .547);
        float2 head = p - polar(angle) * front;
        float3 flare = accent(head, tint, .836, .019) + .27 * tint * bell(length(head), .087);
        signal += fade * (env * stroke + flare);
    }
    return c + signal * ss(.887, .946, r) * ss(1.231, 1.136, r);
}
