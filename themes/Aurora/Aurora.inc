#define HAS_TRAIL

#define HUE_A float3(.60, .97, .77)
#define HUE_B float3(.08, .82, .82)
#define EDGE float3(.39, .77, .79)
#define BAKE

float4 back(Noise f, float2 p) {
    float3 c = nebula(f, p - .15, 0., float3(.209, .207, .334));
    for (int i = 0; i < 3; i++)
        c += stars(p + .28 * i, 2., 14. + i * 15., 1.14 + i * .38, .22);
    float mts = fractal(f, float2(p.x * 3.7, 8.), 8, .58) * .066 + ridgeNoise(f, float3(p.x * 7., 4.2, 0.), 6) * .13;
    float y = -.317 + .067 * p.x + .073 * sin(6. * p.x) + mts;
    float mask = ss(y + .002, y - .001, p.y);
    if (mask > 0.) {
        float g = .5 + .5 * fractal(f, float2(p.x, p.y - p.x * .56) * 65., 4, .63);
        float3 m = float3(.013, .033, .065) + float3(.34, .48, .58) * ss(.1, 0., y - p.y) * sp(g, 2.);
        c = mix(c, m, mask);
    }
    return float4(c, 1. - mask);
}

float3 northern(Scene w, float2 p) {
    float a = w.a;
    float3 au = 0.;
    float height = p.y + .15;
    float2 shift = polar(a);
    for (int i = 0; i < 24; i++) {
        float d = (float(i) + .5) / 24. - .5;
        float x = p.x + .20 * height + .18 * d + .27 * d * p.x;
        float z = d * 1.17;
        float warp = valueNoise(w.f, float3(float2(x * 2.4 + .36 * shift.x, z * 3.5), shift.y * .48));
        float phi = x * 4.4 + .5 + warp * .85 + sin(a) * 1.2;
        float y = -.036 + .19 * sin(phi + z * 3.) + .21 * x * x + .38 * z;
        float k = height - y;
        float v = ss(-.027, .065, k);
        if (v > 0.) {
            float n =
                fractal(w.f, float3(21. * x + 7. * z + warp * 1.42 + 1.3 * shift.y, z * 4., shift.x + 2.), 4, .63);
            float fine = valueNoise(w.f, float3(122. * x + 15. * z + warp * 2.3 + shift.y * 6., z * 2., shift.x));
            float b = .58 + .19 * n + .26 * fine;
            float col = .5 + .5 * sin(2. * x + 5. * z + a + .78 * warp);
            float3 low = mix(float3(.04, .86, .53), float3(.16, 1., .64), col);
            float3 hi = mix(float3(.07, .23, .56), float3(.47, .18, .68), col);
            float s = ss(.12, .68, k);
            float3 ray = mix(low, hi, s);
            ray += float3(.25, .72, .45) * bell(k - .046, .036);
            au += ray * v * pos(b) * exp(-2.8 * k) * (.89 + .44 * n) * (1. - 2.9 * d * d);
        }
    }
    return .14 * au;
}

float3 landscape(Scene w, float2 p) {
    float4 sky = backgroundAt(w, p);
    float3 st = stars(p, 2. * w.a, 8.5, 1.03, .21);
    float3 c = mix(float3(.023, .047, .136), float3(.085, .225, .293), ss(.67, -.38, p.y));
    c += float3(.1, .15, .21) * bell(p.y + .22, .13);
    c += st * .64 + northern(w, p);
    return sky.rgb + sky.a * c;
}

float3 art(Scene w, float2 p) {
    float3 c = 0.;
    if (p.y > -.347)
        c = landscape(w, p);
    else {
        float h = -p.y - .347;
        float2 r = p * float2(8., 136.);
        float k = fractal(w.f, float3(r + polar(2. * w.a), sin(w.a)), 3);
        float2 uv = float2(p.x + .032 * k, -.347 + h * 1.4 + .17 * k);
        c = landscape(w, uv) * float3(.44, .61, .78) + float3(.014, .047, .096);
        c += float3(.20, .53, .51) * ss(.68, 1.25, k) * .42;
    }
    return c;
}

float3 flight(Scene w, float2 p, float3 c, float r, float theta) {
    if (r < .887 || r > 1.23)
        return c;
    float3 glow = 0.;
    for (int k = 0; k < 2; k++) {
        float head = .02 - 3. * w.a + float(k) * pi;
        float d = tailAngle(theta, head);
        if (d > 1.84)
            continue;
        float3 tint = k == 0 ? float3(.103, .98, .729) : float3(.633, .349, 1.);
        float3 white = mix(tint, paper, .52);
        float env = ss(1.81, .0, d);
        float ring = 1.004;
        glow += arcLight(r, d, ring, 1.635, .0128, tint, white, .79);

        float2 dp = p - polar(head) * ring;
        glow += starBloom(dp, tint, .042, .19 * sin(w.a));
        glow += accent(dp, white, .552, .033);
        float f = d * 2.61 + .38 * sin(w.a * 2. + k);
        float sep = sin(f) * ss(.0, .39, d);
        float radius = ring + .041 * sep;
        glow += arcLight(r, d, radius, 1.77, .00513, tint, white, .273) * .87;
        glow +=
            tint * (.41 * bell(r - ring - .018 * sep, .019) + .19 * bell(r - .949, .018)) * env * ss(-.025, .08, d);
        glow += streamDust(w, d, r - ring, 1.67, 1.07 + float(k), tint, .115, .98);
    }
    return c + glow * ss(.895, .947, r) * ss(1.215, 1.14, r) * .812;
}
