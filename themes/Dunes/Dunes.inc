#define HUE_A float3(1., .89, .67)
#define HUE_B float3(1., .58, .32)
#define EDGE float3(.97, .679, .43)
#define GLASS .58
#define LABEL .74

float4 duneLand(Noise f, float2 p, float a) {
    float3 c = 0.;
    float dust = 0.;
    float sand = fractal(f, p * 245., 4, .71);
    float variation = fractal(f, p * 7., 5, .57);
    const float4 dunes[7] = {float4(.113, -.726, .056, 5.65),  float4(.071, .539, .078, 3.67),
                             float4(-.056, -.155, .125, 2.52), float4(-.254, 1.18, .182, 2.66),
                             float4(-.25, -.618, .144, 3.87),  float4(-.448, .431, .201, 2.46),
                             float4(-.768, -.603, .239, 1.91)};
    for (int i = 0; i < 7; i++) {
        float4 D = dunes[i];
        float k = i / 6.;
        float x = p.x - D.y;
        float phi = 3.24 * float(i);
        float y = D.x + D.z * (cos(D.w * x + .22 * sin(4.13 * x)) * .80 + .145 * cos(6.6 * x + phi));
        y += .039 * sin(5. * x + phi);
        float dh = y + .006 * variation - p.y;
        if (dh < 0.)
            continue;
        float a = .18 + .43 * k;
        float z = dh / a;
        float dx = x + .151 * sin(z * 4.1) + .884 * z - .13 * z * z;
        float crest = dx - .031 * variation * k * (.14 + .36 * z) + (.071 + .269 * z) * cos(a) * (.34 + .66 * k);
        float width = .010 + .081 * z;
        float light = ss(-width, width, crest);
        float q = p.y + .112 * sq(crest) + .184 * dx + .0026 * sand + .032 * variation;
        float v = sin(188. * q / (.32 + .43 * k) + 1.2 * variation + 1.3 * cos(27. * p.x + 5. * q));
        float grains = (.052 * sand + .030 * v) * k * k * (.36 + .64 * light);
        float3 lit = mix(float3(1.035, .608, .305), float3(.657, .263, .084), ss(.01, .722, dh));
        lit *= .805 + .30 * exp(-sq(crest / .387)) + .09 * variation;
        float3 dark = mix(float3(.55, .212, .109), float3(.173, .051, .068), .29 + .61 * k);
        dark *= .49 + .91 * ss(-.416, .115, crest) + 1.16 * ss(.265, .96, -crest);
        dark += float3(.23, .119, .043) * ss(.0, .73, dh);
        float3 u = mix(dark, lit, light);
        u += float3(.46, .19, .052) * exp(-dh * 29.) * (.35 + .67 * light);
        u += float3(.62, .308, .073) * bell(crest, .008) * exp(-dh * 6.);
        u += float3(1., .79, .49) * grains;
        u = mix(u, float3(.966, .624, .405), .66 * sp(1. - k, 1.41));
        c = u;
        dust = .114 + .886 * exp(-dh * 10.) * (.37 + .63 * light);
    }
    return float4(c, dust > 0. ? 1. + dust : 0.);
}

float3 art(Scene w, float2 p) {
    float2 sun = float2(.226 + .164 * cos(w.a), .406 + .092 * sin(w.a));
    float a = w.a;
    float layer = drift(w.f, p * float2(4., 16.), float2(-1.49, -.11), w.t, 5);
    float sand = drift(w.f, p * float2(6., 56.), float2(-6., .5), w.t, 4);
    float2 haze = p + .0023 * float2(sand, layer) * ss(.65, .011, p.y);
    float4 dunes = duneLand(w.f, haze, a);
    float d = length(haze - sun);
    float3 sky = mix(float3(.20, .102, .169), float3(.94, .482, .27), ss(1., .142, p.y));
    sky += float3(1., .598, .219) * (.39 * exp(-d * 3.6) + .28 * bell(d, .272));
    sky += float3(.239, .156, .116) * layer * (.42 + .45 * ss(.23, .96, p.y));
    sky += float3(.72, .731, .635) * ss(.118, .114, d);
    sky = mix(sky, float3(.696, .349, .187), ss(.34, 1.05, layer) * .47);
    float3 c = dunes.a < 1. ? sky : dunes.rgb;
    c *= mix(float3(.78, .663, .682), float3(1., 1.015, 1.03), .5 + .5 * sin(a));
    float stream = drift(w.f, p * float2(3.84, 28.) + float2(7., 1.58), float2(-5., .92), w.t, 4);
    c += float3(1., .69, .29) * bell(p.y + .36 - .19 * p.x, .279) * ss(.16, 1.17, stream) * .134;
    c += float3(.98, .576, .294) * (.21 * pos(dunes.a - 1.) * pos(.39 + .47 * layer + .5 * sand));
    c += float3(.51, .242, .124) * bell(d, .54) * .32;
    for (int j = 0; j < 3; j++) {
        float k = j + .0;
        float2 g = (p + float2(.0, .028 * cos(2. * a + p.x * 4. + k))) * (7.4 + 3. * k);
        g.y += .3 * g.x;
        g.x += w.t * float(7 + j * 3);
        float2 id = floor(g);
        id.x -= float(7 + j * 3) * floor(id.x / float(7 + j * 3));
        float3 v = h3(id + .385);
        float2 q = fract(g) - .5 - (v.xy - .5) * .67;
        float glint = bell(length(q * float2(.56, 1.)), .014 + .044 * v.z);
        c += float3(1., .844, .52) * .46 * glint * sp(v.x, 4.) * ss(.27, -.40, p.y);
    }
    return c;
}
