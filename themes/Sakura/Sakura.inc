#define HUE_A float3(1., .823, .811)
#define HUE_B float3(.98, .39, .61)
#define EDGE float3(.91, .56, .71)
#define GLASS .62
#define BAKE
#define TOP
#define LABEL .66
UNIFORM float3 sakura = float3(.975, .551, .639);

float4 petal(Noise f, float2 v, float seed, float blur) {
    float y = v.y;
    float w = max(.002, .476 * sqrt(pos(1. - sq((y - .52) / .52))) * (.63 + .52 * y));
    float x = v.x / w;
    float notched = ss(.72, 1., y) * bell(x - .11 * sin(seed), .19) * .071;
    float d = max(abs(v.x) - w, max(y - 1. + notched, -y));
    float coverage = ss(blur, -blur, d);
    float base = ss(-.11, .82, y + .062 * sin(seed * 41.));
    float veins = (sin(21. * x + seed) + .64 * cos(46. * x)) * .02;
    float folds = .11 * sin(4.1 * x + .9 * y + seed * .13) + .055 * sin(x * 9. + seed + y * 4.);
    float grain = .054 * fractal(f, v * 29. + seed, 3, .72);
    float3 c = mix(float3(.62, .096, .231), float3(.98, .795, .812), base);
    c += float3(.21, .194, .172) * ss(.68, .97, y);
    c += float3(.73, 1., .81) * (veins + folds + grain);
    c += .20 * bell(d, .023);
    c *= .87 + .108 * sin(3.6 * seed) + .10 * y;
    return float4(c, coverage);
}

float4 merge(float4 b, float4 t) {
    return float4(mix(b.rgb, t.rgb, t.a), b.a + (1. - b.a) * t.a);
}

float4 blossom(Noise f, float2 p, float rot, float ax, float seed) {
    p = turn(p, rot);
    p.y /= ax;
    float r = length(p);
    if (r > 1.23)
        return 0.;
    float4 c = 0.;
    for (int k = 0; k < 5; k++) {
        float m = seed + float(k);
        float2 v = turn(p, k * tau * .2 + .15 * sin(13. * m) + seed * 2.);
        v.x += .075 * sin(3. * v.y + seed) * v.y;
        v *= 1. + .095 * sin(5. * seed + 17. * m);
        if (v.y >= -.066 && abs(v.x) < .59) {
            float4 flower = petal(f, v + float2(0., .042), 4.1 * m, .014);
            c = merge(c, flower);
        }
    }
    if (r < .53) {
        for (int k = 0; k < 18; k++) {
            float3 h = h3(float2(k, seed * 2.43));
            float2 t = polar((k + h.x) * tau / 18.) * (.19 + .26 * h.y);
            float d = sdist(p, float2(0., 0.), t);
            c = merge(c, float4(float3(.94, .71, .56), ss(.013, .002, d)));
            c = merge(c,
                      float4(mix(float3(.95, .52, .16), float3(1., .94, .62), h.z), ss(.034, .019, length(p - t))));
        }
    }
    return c;
}

float twig(float2 p, float2 u, float2 v, float2 x, float width) {
    float k = saturate(dot(p - u, x - u) / len2(x - u));
    float2 q = mix(mix(u, v, k), mix(v, x, k), k);
    return length(p - q) - width * (1.0 - .65 * k);
}

float4 branch(Noise f, float2 p) {
    float4 c = 0.;
    float bark = fractal(f, p * 114., 4, .74);
    float d = twig(p, float2(-.948, .238), float2(-.737, .795), float2(-.18, .91), .032);
    d = min(d, twig(p, float2(-.776, .56), float2(-.46, .526), float2(-.31, .66), .019));
    d = min(d, twig(p, float2(-.865, .39), float2(-.56, .424), float2(-.57, .256), .015));
    d = min(d, twig(p, float2(-.526, .76), float2(-.32, .947), float2(-.44, .99), .012));
    d = min(d, twig(p, float2(-.71, .63), float2(-.72, .80), float2(-.80, .804), .015));
    d = min(d, sdist(p, float2(-.423, .531), float2(-.233, .753)) - .005);
    d = min(d, sdist(p, float2(-.564, .282), float2(-.554, .206)) - .006);
    d = min(d, sdist(p, float2(-.413, .583), float2(-.315, .648)) - .005);
    d = min(d, sdist(p, float2(-.416, .92), float2(-.453, .983)) - .007);
    d += .002 * bark;
    if (d < .002) {
        c = float4(float3(.23, .076, .079) * (.82 + .43 * bark) + .106 * bell(d, .004), ss(.002, 0., d));
    }
    const float4 flowers[11] = {
        float4(-.765, .60, .127, 1.3),  float4(-.422, .73, .161, 2.1), float4(-.272, .89, .096, 1.82),
        float4(-.658, .404, .106, .1),  float4(-.551, .29, .07, 3.1),  float4(-.90, .41, .137, 1.499),
        float4(-.565, .825, .136, 5.),  float4(-.48, .531, .134, 3.4), float4(-.693, .672, .196, .72),
        float4(-.837, .324, .094, 4.2), float4(-.527, .633, .068, .13)};
    for (int i = 0; i < 11; i++) {
        float4 t = flowers[i];
        if (length(p - t.xy) < 1.14 * t.z)
            c = merge(c, blossom(f, (p - t.xy) / t.z, t.w, .72 + .25 * cos(3. * t.w), 1.7 + i * 1.48));
    }
    const float4 buds[6] = {float4(-.795, .804, .034, 1.),  float4(-.453, .983, .030, .48),
                            float4(-.315, .648, .030, -.4), float4(-.233, .753, .022, -.9),
                            float4(-.554, .206, .027, 3.),  float4(-.344, .628, .022, -1.)};
    for (int bud = 0; bud < 6; bud++) {
        float4 b = buds[bud];
        float2 q = turn(p - b.xy, b.w) / b.z;
        float r = length(q * float2(1., .617));
        if (r < 1.)
            c = merge(c, float4(mix(float3(.6, .04, .11), sakura, ss(-1.6, 1., q.y)) + .16 * bell(q.x - .35, .30),
                                ss(1., .86, r)));
    }
    return c;
}

float4 back(Noise f, float2 p) {
    float4 flowers = 0.;
    if (p.x < -.07 && p.y > .1)
        flowers = branch(f, p);
    else if (p.x > .3 && p.y < -.02)
        flowers = branch(f, -1.24 * turn(p, -.282) + float2(.16, .039));
    return flowers;
}

float3 lake(Scene w, float2 p) {
    float3 c = mix(float3(.13, .048, .122), float3(.538, .209, .32), ss(.85, -.56, p.y));
    float2 sun = float2(.296, .43);
    float k = length(p - sun);
    float surface = ridgeNoise(w.f, float3((p - sun) * 18., sqrt(pos(.041 - k * k)) * 13.), 5, .68);
    c += float3(.49, .27, .223) * exp(-k * 3.3);
    c += float3(1.3, .92, .714) * ss(.194, .189, k) * (.826 - .41 * surface);
    float m = drift(w.f, p * float2(2.8, 16.), float2(.98, 0.), w.t, 6);
    c = mix(c, float3(.595, .313, .438), .39 * ss(-.38, .62, m) * ss(.82, .18, p.y));
    for (int i = 0; i < 4; i++) {
        float y =
            -.27 - i * .078 + .19 * abs(p.x) + .082 * fractal(w.f, float2(p.x * 4.6, 25.72 + 2.7 * i), 6, .58);
        float3 shade = mix(float3(.319, .136, .247), float3(.047, .027, .088), float(i) / 3.);
        c = mix(c, shade, ss(y + .006, y - .004, p.y));
    }
    return c;
}

float3 art(Scene w, float2 p) {
    float3 c = 0.;
    float g = p.y + .447;
    if (g > 0.)
        c = lake(w, p);
    else {
        float m = fractal(w.f, float3(p * float2(9., 158.) + polar(2. * w.a), sin(w.a)), 4);
        c = lake(w, float2(p.x + .028 * m, -g * 2.47 - .448 + .2 * m)) * .55 + float3(.065, .014, .05);
        c += float3(.96, .523, .436) * bell(p.x - .31, .21) * ss(.24, .89, m) * ss(-.04, -.27, g);
    }
    c += sakura * .33 * motes(p, w.t, float2(3., -6.), 9., .010, .65).x;
    for (int i = 0; i < 21; i++) {
        float id = i + .34;
        float3 v = h3(float2(id, 13.31));
        float phase = w.a * (1. + floor(v.y * 3.)) + id * 4.;
        float2 pt =
            float2(2. * v.x - .98 + .16 * sin(phase), 1.22 - 2.5 * fract(w.t * (1. + floor(v.z * 2.)) + v.y));
        if (length(p - pt) > .109)
            continue;
        float2 d = turn(p - pt, phase + .6 * sin(phase * 2.));
        d.x /= max(.16, abs(sin(phase + id)));
        float4 bl = petal(w.f, d / (.038 + .069 * v.z) + float2(.0, .5), id, .02 + .17 * v.z);
        c = mix(c, bl.rgb, bl.a * (.93 - .32 * v.x));
    }
    return c;
}

float3 over(Scene w, float2 p, float3 c) {
    if (length(p) < .27)
        return c;
    float2 q = turn(p, .009 * sin(w.a * 2. + p.y * 2.));
    q += .005 * polar(w.a);
    float4 flowers = backgroundAt(w, q);
    float stop = p.x > 0. ? ss(.025, .17, -p.y) * ss(.39, .48, p.x) : 1.;
    return mix(c, flowers.rgb,
               flowers.a * stop * ss(.071, .116, length(p - .827 * polar(pi * .5 - tau * w.amount))));
}
