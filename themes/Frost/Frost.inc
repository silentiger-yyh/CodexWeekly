#define SECOND_CHANNEL 2
#define HUE_A float3(.913, 1., 1.)
#define HUE_B float3(.48, .873, 1.)
#define EDGE float3(.643, .827, .948)
#define GLASS .97
#define BAKE

float spicule(float2 p, float l, float w) {
    if (p.y < -.01 || p.y > l)
        return 0.;
    float t = saturate(p.y / max(.0001, l));
    return sp(1. - abs(p.x) / w - .68 * t * t, .68) * ss(1., .91, t) * ss(-.008, .005, p.y);
}

float fern(float2 p, float seed) {
    p.x += .013 * sin(p.y * 9. + seed) + .034 * sin(p.y * 3.);
    float s = spicule(p, .91, .019);
    float x = p.x < 0. ? -1. : 1.;
    p.x = abs(p.x);
    float phi = .84 + .17 * sin(seed * 9.);
    float cell = (p.y - p.x / tan(phi)) * 14.1;
    float id0 = floor(cell);
    for (int i = -1; i <= 2; i++) {
        float id = id0 + i;
        if (id < 0. || id > 12.)
            continue;
        float3 v = h3(float2(id, seed * x));
        float h = (id + .53 * v.x) / 14.;
        float2 q = p - float2(0., h);
        q = turn(q, phi + .17 * v.y);
        q.x += .0075 * sin(14. * q.y + seed);
        float span = (.241 + .20 * v.z) * pow(pos(1. - h), .64);
        if (q.y > span + .047 || q.y < -.038)
            continue;
        float d = spicule(q, span, .012 + .009 * v.x);
        s = max(s, .83 * d);
        float side = q.x > 0. ? -1. : 1.;
        q.x = abs(q.x);
        float t = (q.y - q.x * .78) * 44.;
        float iid = floor(t + .5);
        if (iid < 0.)
            continue;
        float3 u = h3(float2(id + seed, iid * side));
        float2 inner = turn(q - float2(0., iid / 44.), .86);
        float l = (.052 + .056 * u.y) * ss(span, .011, iid / 44.);
        float fine = spicule(inner, l, .007 + .007 * u.z) * .6;
        float2 g = inner;
        g.x = abs(g.x);
        g.y -= round((g.y - .61 * g.x) / .009) * .009;
        float tips = spicule(turn(g, 1.02), .017, .004) * ss(l, 0., inner.y) * .429 * ss(.0, .012, inner.y);
        s = max(s, max(fine, tips));
    }
    return s;
}

float4 back(Noise f, float2 p) {
    float r = length(p);
    float k = fractal(f, p * 8., 5, .65);
    float m = ridgeNoise(f, float3(p * 13., 5.), 6, .57);
    float base = ss(.38, 1.07, r + .16 * k - .045 * m);
    float s = 0., age = 0.;
    for (int i = 0; i < 16; i++) {
        float j = i + .03;
        float3 v = h3(float2(j, .433));
        float2 q = turn(p, -j * tau / 16. - .187);
        if (q.x < .081)
            continue;
        q.x -= 1.04;
        q = turn(q, -pi * .5 + .77 * (v.y - .57));
        float scale = .59 + .28 * v.x + .249 * sin(3. * j);
        q /= scale;
        if (q.y < -.012 || abs(q.x) > .50 || q.y > 1.01)
            continue;
        float d = fern(q, j);
        if (d > s) {
            s = d;
            age = q.y + .34 * abs(q.x) + .035 * k;
        }
    }
    float2 crystal = sampleNoise(f, float3(p * 172., .4)).rg;
    float hs = s * (.9 + .38 * crystal.y) + .103 * base * (1. + .74 * crystal.x) + .02 * m;
    return float4(hs, age, s, base);
}

float3 art(Scene w, float2 p) {
    float a = w.a;
    float r = length(p);
    float4 v = backgroundAt(w, p);
    float b = .75 + .25 * cos(2. * a + 1.6 * p.x + .44 * p.y);
    float grow = ss(b + .13, b - .09, v.g);
    float3 c = mix(float3(.033, .065, .141), float3(.091, .201, .318), ss(.14, .84, r));
    float neb = fractal(w.f, float3(p * 4. + polar(a) * .148, 8.), 5, .67);
    c += float3(.115, .183, .259) * neb * .64;
    c += float3(.040, .084, .137) * v.a * (.66 + .31 * neb);
    float2 e = float2(.0029, 0.);
    float2 grad = float2(backgroundAt(w, p + e).r - backgroundAt(w, p - e).r,
                         backgroundAt(w, p + e.yx).r - backgroundAt(w, p - e.yx).r);
    float3 N = normalize(float3(grad, .114));
    float3 n = reflect(float3(.0, .0, -1.), N);
    float3 L = normalize(float3(.47 * cos(a) - .4, .73, .741 * sin(a)));
    float impact = dot(L, n);
    float glint = sp(impact, 54.) * 1.91 + .31 * sp(impact, 4.);
    float shade = .41 + .41 * dot(N, L) + .294 * v.r;
    float3 icy = mix(float3(.33, .639, .799), float3(1., .969, .86), ss(-.8, .9, n.x));
    float3 blue = float3(.49, .78, 1.);
    c += grow * icy * (.697 * shade + glint) * ss(.018, .51, v.b + .28 * v.r * v.a);
    c += blue * (.33 + .33 * glint) * v.b * grow;
    c += paper * .122 * v.a * grow * (.84 + .78 * n.z);
    c += float3(.88, .982, 1.) * sp(cos(p.x * 5. + p.y * 2. - 2. * a), 16.) * grow * v.b * .39;
    c += paper * stars(p, a, 21., 1.33, .37) * .65;
    c += float3(.71, .9, 1.) * motes(p, w.t, float2(2., -4.), 6., .008, .671, .16).x;
    c *= 1. - .337 * bell(r - .85, .126);
    c += float3(.024, .036, .076) * ss(.74, .94, r);
    return c;
}
