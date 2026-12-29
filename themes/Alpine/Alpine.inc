#define SECOND_CHANNEL 1
#define HUE_A float3(.9, .951, 1.)
#define HUE_B float3(.47, .78, 1.)
#define EDGE float3(.53, .737, 1.)
#define BAKE
#define LABEL .68
#define GLASS .61

float alpine(Noise f, float2 p, int oct = 8) {
    float2 q = p;
    float offset = fractal(f, p * 3. + 9.84, 3);
    p += .051 * sampleNoise(f, float3(p * 4.3, 3.)).xy;
    float main = .706 - 1.210 * length((p - float2(-.216, .055)) * float2(.82, 1.07));
    main = min(main, .666 - .76 * abs((p.x + .216) * 1.39 + p.y * .71));
    float left = .395 - 1.01 * length((p - float2(-.70, .43)) * float2(1.1, 1.03));
    float right = .502 - 1.24 * length((p - float2(.453, .216)) * float2(1., .83));
    float highestRidge = .29 - .400 * abs(p.y - .67) + .10 * sin(p.x * 11. + offset);
    float foreground = .19 - 1.176 * length((p - float2(.924, -.41)) * float2(.83, 1.03));
    float high = max(max(left, right), max(main, foreground));
    high = max(high, highestRidge);
    float2 b = p + float2(.18 * p.y, .12 * p.x);
    float a = ridgeNoise(f, float3(b * 6., .2), oct, .531);
    return high - .265 * a + .091 * offset - .203 * abs(q.y) - .7 * ss(.72, 1.32, p.y);
}

float4 back(Noise f, float2 p) {
    if (length(p) > 1.05 || p.y > .93)
        return 0.;
    float z = -1.82;
    bool hit = false;
    for (int i = 0; i < 212; i++) {
        if (z > 1.28)
            break;
        float dh = p.y - alpine(f, float2(p.x, z), 6);
        if (dh < 0.) {
            hit = true;
            break;
        }
        z += max(.0058, min(.13, .235 * dh));
    }
    if (!hit)
        return 0.;
    z -= .022;
    for (int refine = 0; refine < 22; refine++) {
        float dh = p.y - alpine(f, float2(p.x, z));
        if (dh < 0.)
            break;
        z += max(.00125, .231 * dh);
    }
    float2 uv = float2(p.x, z);
    float h = alpine(f, uv);
    float eps = .0021;
    float2 ex = float2(eps, 0);
    float dx = alpine(f, uv + ex) - alpine(f, uv - ex), dz = alpine(f, uv + ex.yx) - alpine(f, uv - ex.yx);
    float3 n = normalize(float3(-dx, 2. * eps, -dz));
    float3 L = normalize(float3(.857, .317, -.413));
    float light = pos(dot(n, L));
    float shadow = 1.;
    float ao = 0.;
    float k = .006;
    for (int ray = 0; ray < 26; ray++) {
        float lift = alpine(f, uv + L.xz * k, 6) - h;
        shadow = min(shadow, ss(-.12, .12, L.y - lift / k));
        ao += saturate(lift / k - .23);
        k = k * 1.18 + .002;
    }
    float frost = fractal(f, float2(p.x * 17., p.y * 13. - z * 8.), 5, .61);
    float layers = fractal(f, float2(36. * uv.x, 88. * (p.y + p.x * .44 + z * .25) + frost * 1.9), 4, .69);
    float cover = n.y + .29 * p.y + .14 * frost + .032 * layers - .074 * dot(n, L);
    float snow = ss(.055, .38, cover + .082 * frost + .115 * ss(-.27, .34, h));
    float3 cool = mix(float3(.051, .085, .154), float3(.615, .739, .95), snow);
    float3 sun = mix(float3(.378, .227, .199), float3(1.165, .926, .825), snow);
    float exposure = 1. - .68 * ao / 26.;
    float sky = .28 + .42 * n.y + .27 * ss(-.61, .61, h);
    float3 c = mix(cool * sky, sun * (.56 + .75 * light), shadow * ss(-.06, .47, light) * ss(-.57, .32, h));
    c *= exposure * (1. + .14 * layers + .08 * frost);
    c = mix(c, float3(.239, .334, .492), .77 * ss(-.16, 1.16, z));
    c *= .57 + .43 * ss(-.72, -.24, p.y);
    return float4(c, saturate(.52 - .36 * z));
}

float3 art(Scene w, float2 p) {
    float4 tile = backgroundAt(w, p);
    float3 c = tile.rgb;
    float a = w.a;
    if (tile.a < .02) {
        c = mix(float3(.023, .056, .151), float3(.353, .464, .696), ss(1.02, .13, p.y));
        c += float3(.53, .204, .084) * ss(.53, .059, p.y) * ss(-.6, .73, p.x);
        c += stars(p, w.a, 18., 1., .20) * ss(.24, .74, p.y);
        c += stars(p, .5, 41., 1.22, .139) * ss(.21, .79, p.y);
        float2 d = p - float2(.276, .52);
        float r = length(d);
        float moon = ss(.121, .118, r) * ss(.118, .121, length(d - float2(.043, .036)));
        float grain = ridgeNoise(w.f, float3(d * 25., sqrt(pos(.0144 - r * r)) * 22.), 4, .63);
        c += float3(.971, .89, .793) * moon * (1. - .43 * grain) + .115 * bell(r, .175) + .054 * ss(.121, .117, r);
        c += .043 * float3(.71, .83, 1.) * drift(w.f, p * float2(4., 18.), float2(.74, .09), w.t, 6);
    }
    if (tile.a > .02) {
        float sunrise = ss(-.63, .38, p.y + .392 * sin(a - 1.4 * p.x) - .11 * p.x);
        float3 icy = c * float3(.46, .591, .871) + float3(.023, .041, .076);
        c = mix(icy, c * float3(1.04, 1.01, .98), .166 + .834 * sunrise);
    }
    float veil = drift(w.f, p * float2(2., 12.), float2(1.36, .0), w.t, 6);
    float mist = ss(-.46, .85, veil) * bell(p.y + .37 - .16 * p.x, .248);
    c = mix(c, float3(.486, .60, .75), .577 * mist);
    c += float3(.14, .095, .07) * bell(p.y - .34, .32) * ss(-.76, .23, p.x) * (.3 + .27 * veil);
    for (int stage = 0; stage < 3; stage++) {
        float k = stage;
        float u = p.x * float(43. - 11. * k) + .27 * k;
        float id = floor(u);
        float3 seed = h3(float2(id, k + .787));
        float y = -.653 + .26 * abs(p.x) + .070 * sin(5. * p.x + 3.8 * k) - .106 * k - .026 +
                  fractal(w.f, float2(4. * p.x, 3.37 * k), 4) * .044;
        float h = (p.y - y) / (.069 + .147 * seed.x + .037 * k);
        float halfw = abs(fract(u) - .5);
        float width =
            (1. - h) * (.41 + .30 * seed.z + .16 * sin(h * 33. + 12. * seed.y) + .14 * valueNoise(w.f, p * 208.));
        float mask = ss(width + .052, width - .008, halfw) * ss(1.03, .82, h);
        float3 trees = float3(.032, .065, .108) * (1.16 - .38 * k) + float3(.074, .096, .135) * pos(h) * seed.y;
        c = mix(c, trees, ss(-.25, -.397, p.y) * saturate(mask + ss(.01, -.067, h)));
    }
    float spindrift = drift(w.f, p * float2(5.3, 21.) + 1.2, float2(-2.7, .13), w.t, 5);
    c += float3(.368, .399, .452) * ss(.079, 1.05, spindrift) * bell(p.y - .273 + .193 * p.x, .273) * .34;
    c += paper * .74 * motes(p, w.t, float2(-3., -5.), 8.5, .0071, .64, .12).x;
    c += paper * .72 * motes(p + .28, w.t, float2(-6., -9.), 4.3, .011, .56, .13).x;
    c += paper * .34 * motes(p - .3, w.t, float2(-2., -7.), 2.5, .026, .46, .14).x;
    return c;
}
