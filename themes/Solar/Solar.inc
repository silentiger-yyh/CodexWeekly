#define SECOND_CHANNEL 1
#define HAS_TRAIL

#define HUE_A float3(1., .90, .60)
#define HUE_B float3(1., .57, .20)
#define EDGE float3(.99, .65, .32)
#define GLASS .51
#define REFRACT .04

float3 art(Scene w, float2 p) {
    float r = length(p), a = w.a;
    float2 i = p / max(.001, r);
    float b = .511 + .008 * sin(2. * a), d = r - b;
    float3 c = float3(.029, .018, .022);
    float3 gold = float3(1., .49, .095), flame = float3(1., .76, .23);
    float2 j = turn(i, .029 * sin(a) * .7 + .03 * sin(a + 2. * i.x));
    float2 u = turn(j, .078 * sin(a)) * 5.1;
    float h = fractal(w.f, float3(u + polar(a) * .44, sin(a)), 5, .63);
    float intensity =
        saturate(.44 + .29 * h + .26 * dot(j, polar(2.5)) + .28 * sq(sin(5. * i.x + 2. * i.y + .6 * sin(a))));
    float3 x = float3(i * .46, r);
    if (d > -.05) {
        float2 v = i * (1. + .15 * d);
        float warp = .15 * fractal(w.f, float3(v * 12. + .54 * polar(a), 4. * d + sin(a)), 4);
        float2 z = turn(v, .9 * d * h + .55 * d * warp + .14 * d + .04 * sin(2. * a + d * 5. + i.x * 6.));
        float n = fractal(w.f, float3(43. * z, 1.3 * d + cos(a)), 4, .62);
        float s = ridgeNoise(w.f, float3(15. * z + polar(a) * .68, d * 18. + .4 * cos(a)), 6, .52);
        float rays = sp(.85 + .38 * n, .9);
        float stream = .5 + .6 * intensity + .23 * n;
        float width = .081 + .23 * intensity + .017 * n;
        c += gold * bell(d, width) * (.215 + .28 * rays) * intensity;
        c += float3(1., .26, .044) * bell(d, width * .52) * (.10 + .27 * rays + .43 * ss(.61, .13, s)) * intensity;
        c += gold * (.16 + .137 * n) * bell(d, width * 1.7) * stream;
        c += flame * bell(d, .031) * (.22 + 1.3 * intensity) * (.76 + .33 * n);
        c += flame * bell(d, .0095 + warp * .014) * (.49 + 1.4 * intensity);
        for (int k = 0; k < 7; k++) {
            float seed = k + 1.3;
            float2 dir = polar(seed * tau / 7. + .18 * H(seed) + .09 * sin(a + seed));
            float2 q = float2(dot(p, perp(dir)), dot(p, dir) - b);
            if (abs(q.x) < .32 && q.y > -.025) {
                float size = (.065 + .107 * H(k * 13.)) * (.85 + .25 * sin(a * 2. + seed));
                q.x += q.y * (.78 * sin(seed * 21. + a) + .52 * warp);
                q.y += .04 * n * ss(0., .22, d);
                float f = length(q * float2(1.26, .84)) - size;
                float grain = ridgeNoise(w.f, float3(p * 41. + polar(a) * 1.2, .48 * sin(a) + 5.), 4);
                float loop = bell(f, .040) * ss(.59, .07, grain);
                c += gold * (.59 * loop + .27 * bell(f, .005) + .39 * bell(f + .018, .008) * ss(.49, .03, s)) *
                     intensity;
            }
        }
        c += stars(p, w.a, 11., .73, .11) * .33;
        c += float3(1., .73, .33) * sp(dot(i, polar(2.52 + .39 * sin(a))), 122.) * bell(d, .093) * 1.2;
        c += float3(1., .90, .76) * sp(dot(i, polar(2.52 + .39 * sin(a))), 450.) * bell(d, .032) * 1.8;
    }
    float3 disk = float3(.034, .025, .041) + float3(.09, .036, .005) * ss(.21, .53, r);
    c = mix(disk, c, ss(-.005, .003, d));
    c += float3(1., .58, .17) * exp(-abs(d) * 52.) * (.22 + .47 * intensity);
    return c;
}

float3 flight(Scene w, float2 p, float3 c, float r, float theta) {
    if (r < .866 || r > 1.28)
        return c;
    float head = .309 - w.a + .117 * sin(2. * w.a);
    float d = tailAngle(theta, head);
    if (d > 2.38)
        return c;
    float radius = .989 + .011 * sin(4. * head);
    float3 gold = float3(1., .461, .086);
    float3 hot = float3(1., .84, .473);
    float2 v = turn(p, -head) - float2(radius, 0.);
    float2 dp = p - polar(head) * radius;
    float e = saturate(d / 2.283);
    float2 n = sampleNoise(w.f, float3(p * 19. + polar(2. * w.a), sin(w.a))).rg;
    float3 fire = arcLight(r, d, radius, 1.923, .024, gold, hot, 1.19);
    fire += accent(v * float2(1., .73), hot, .96, .036) + .547 * starBloom(dp, gold, .049, .37);
    float flare = ss(-.028, .217, d) * ss(1.89, .074, d);
    for (int k = 0; k < 5; k++) {
        float f = d * (4.31 + float(k) * .663) - 2. * w.a + 2.31 * k;
        float z = radius + .104 * sp(e, .37) * (.674 + .588 * sin(f) + .18 * n.x);
        float w0 = .0047 + .003 * sq(sin(f));
        fire += mix(gold, hot, (.5 + .47 * sin(f * 2. + k)) * .71) *
                (.674 * bell(r - z, w0) + .19 * bell(r - z, .018)) * flare * (.83 + .31 * n.y);
    }
    fire += streamDust(w, d, r - radius, 2.26, 29.3, gold, .251, 1.24);
    fire += streamDust(w, d, r - radius, 1.917, 5.123, hot, .127, .617);
    fire += gold * (.47 + .27 * n.x) * flare * bell(r - .978, .082);
    return c + fire * ss(.881, .947, r) * ss(1.245, 1.155, r) * .888;
}
