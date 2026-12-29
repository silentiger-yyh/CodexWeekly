#define SECOND_CHANNEL 1
#define HUE_A float3(.566, .966, .965)
#define HUE_B float3(.101, .731, .778)
#define EDGE float3(.337, .761, .78)
#define GLASS .85
#define LABEL .45
#define REFRACT .059

float scales(float2 q) {
    float2 g = q * float2(40., 52.);
    g.x += .5 * floor(g.y);
    float2 sx = fract(g) - .5;
    float d = length(sx * float2(.86, .69) + float2(.144, 0.));
    return .76 * bell(d - .487, .086) - .59 * bell(d - .36, .067) + .45 * ss(-.3, .5, sx.x);
}

float4 mergeTail(float4 c, float4 d) {
    return float4(mix(c.rgb, d.rgb, d.a), c.a + (1. - c.a) * d.a);
}

float4 koi(Scene w, float2 p, float offset, float seed) {
    float a = w.a;
    float travel = a + offset + .159 * sin(2. * a + seed);
    float theta = atan2(p.y, p.x);
    float delta = fract((theta + travel) / tau + .18) * tau - .18 * tau;
    float ring = .578 + .051 * cos(3. * theta + a + seed) + .019 * sin(2. * a + seed);
    float s = delta * .59;
    if (s < -.06 || s > 1.145)
        return 0.;
    float wag = 5. * a + seed;
    float f = sin(wag - 7.9 * s);
    float pen = .034 * sin(2. * a + seed + s * 4.) + .103 * sq(s) * f + .033 * sq(s) * sin(2. * wag - 9. * s);
    float x = length(p) - ring - pen;
    if (abs(x) > .29)
        return 0.;
    float side = x <= 0. ? -1. : 1.;
    float2 q = float2(s, x);
    float surf = fractal(w.f, q * 29. + seed * 7., 4, .54);
    float w1 = .125 * sqrt(saturate(1. - sq((s - .143) / .142)));
    float w2 = .131 - .111 * ss(.22, .786, s);
    float width = mix(w1, w2, ss(.091, .224, s)) + .0031 * surf;
    float3 fin = float3(.982, .89, .746);
    float4 fg = 0.;
    for (int i = 0; i < 2; i++) {
        float posi = i == 1 ? .485 : .201;
        float size = i == 1 ? .62 : 1.;
        float2 v = float2(s - posi, abs(x) - .086 * size) / size;
        float phase = .177 * sin(wag + seed + side + i * 3.4);
        v = turn(v, -.63 - phase - .04 * side);
        float wv = sqrt(pos(1. - sq((v.x - .107) / .107))) * (.039 + .184 * v.x);
        float angle = atan2(v.y, v.x);
        float ribs = cos(63. * angle);
        float m = ss(wv + .002, wv - .003, abs(v.y) + .002 * ribs) * ss(.217, .201, v.x) * ss(.001, .031, v.x);
        if (m > .01) {
            float3 color = fin * (.815 + .122 * ribs - .13 * surf + .33 * bell(abs(v.y) - wv, .009));
            color *= 1. - .44 * bell(v.x, .105);
            fg = float4(color, .641 * m);
        }
    }
    if (s > .695) {
        float y = s - .69;
        float F = saturate(y / .315);
        float u = abs(x) - .043 * side * y;
        float phi = atan2(u, y + .041);
        float filaments = sin(phi * 80. + .24 * surf);
        float wide = .012 + .148 * sp(F, 1.72);
        float limit = .29 + .068 * sin(phi * 4.7) - .064 * bell(phi, .103) + .021 * surf;
        float far = ss(limit + .007, limit - .024, y);
        float cover = ss(wide + .005, wide - .004, u + .003 * filaments) * far;
        float3 color = fin * (.84 + .144 * filaments + .19 * bell(phi - .344, .036) - .115 * surf);
        if (seed < 1.)
            color = mix(color, float3(.91, .359, .122), .46 * bell(y - .111, .061));
        fg = mergeTail(fg, float4(color, cover * (.91 - .33 * F)));
    }
    if (s < .0 || s > .806 || abs(x) > width + .005)
        return fg;
    float u = x / max(.002, width);
    float lit = sqrt(pos(1. - u * u));
    float3 silver = mix(float3(.42, .584, .602), float3(1., .949, .855), lit);
    float3 red = mix(float3(.638, .028, .016), float3(1., .304, .101), lit);
    float2 coord = q * float2(6.2, 6.82) + float2(.4, 2.7) * seed;
    float sumi = fractal(w.f, coord * 1.6 + .481, 5, .62);
    float hi = fractal(w.f, coord + .89, 5, .57);
    float marks = .85 * hi + .28 * cos(22.1 * s + 4.1 * seed - 1.26 * u) + .28 * surf +
                  .68 * bell(s - .083, .058) * bell(u, .72);
    if (seed > 1.)
        marks = mix(marks, 1.015 * bell(s - .115, .062) * bell(u, .56) - .12 + .096 * surf, ss(.281, .134, s));
    else
        marks += .22 * bell(s - .20, .29);
    float3 skin = mix(silver, red, ss(.034, .148, marks));
    skin = mix(skin, float3(.072, .054, .052) * (.89 + .43 * surf),
               ss(.534, .740, sumi) * ss(.11, .18, s) * (.62 + .38 * ss(1., 3., seed)));
    skin += float3(.17, .181, .173) * scales(float2(s + .052 * sq(u), x)) * ss(.146, .269, s);
    skin *= .79 + .16 * lit + .123 * sin(2.36 * u + .57 * seed) + .05 * surf;
    skin += paper * .16 * bell(u + .32, .27);
    float dorsal = bell(x - .003 * sin(s * 74.), .013) * ss(.258, .353, s) * ss(.686, .593, s);
    skin += .29 * fin * dorsal * (.64 + .46 * cos(189. * s));
    skin *= 1. - .234 * bell(s - .164 + .047 * sq(u), .005) * ss(.61, .81, abs(u));
    if (s < .12) {
        float2 eye = float2(s - .091, abs(x) - .096);
        float e = length(eye);
        skin = mix(skin, float3(.68, .434, .117), ss(.018, .015, e));
        skin = mix(skin, float3(.022, .026, .023), ss(.014, .010, e));
        skin += float3(.983, .961, .904) * bell(length(eye - float2(-.003, .003)), .0039);
        skin *= 1. - .327 * bell(s - .016, .003) * bell(x, .038);
    }
    float alpha = ss(width + .003, width - .003, abs(x)) * ss(.806, .766, s);
    return mergeTail(fg, float4(skin, alpha));
}

float3 art(Scene w, float2 p) {
    float a = w.a;
    float2 uv = p + .073 * sampleNoise(w.f, float3(p * 5. + polar(a), .5 * sin(a))).xy;
    float m = fractal(w.f, float3(uv * 4. + polar(a) * .26, 2. + .22 * sin(a)), 5);
    float3 c = mix(float3(.005, .052, .081), float3(.011, .337, .313), .22 + .62 * len2(p) + .152 * m);
    c += float3(.01, .132, .156) * ss(-.5, .95, p.y) * (.78 + .64 * m);
    float2 wave = sampleNoise(w.f, float3(p * 8. + polar(a), cos(2. * a))).xy;
    float2 q = p + .0038 * wave;
    float2 b = uv * float2(4.3, 3.92) + .345 * polar(2. * a);
    float2 k = sampleNoise(w.f, float3(b, .6 * cos(a))).xy;
    float caustic = bell(k.x, .163) + .72 * bell(k.y, .09);
    c += float3(.068, .33, .258) * caustic * .49 * ss(.18, .98, length(p));
    for (int i = 0; i < 2; i++) {
        float phase = .23 + pi * i;
        float seed = .625 + 3.125 * i;
        c *= 1. - koi(w, q + float2(-.023, .071), phase, seed).a * .24;
        float4 f = koi(w, q, phase, seed);
        c = mix(c, f.rgb, f.a * .962);
    }
    c += float3(.44, .82, .76) * .146 * caustic;
    c += float3(.28, .692, .681) * ss(.47, .81, wave.x) * ss(.46, .82, wave.y) * .24;
    c += .45 * paper * motes(p, w.t, float2(2., 4.), 8., .005, .67, .12).x;
    return c;
}
