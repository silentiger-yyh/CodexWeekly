#define HUE_A float3(.58, 1., .829)
#define HUE_B float3(.118, .864, .539)
#define EDGE float3(.36, .739, .66)
#define GLASS .73
#define REFRACT .007
#define LABEL .45
#define BAKE
UNIFORM float3 phosphor = float3(.163, .961, .64);
UNIFORM float3 print = float3(.565, .929, .847);

float4 back(Noise f, float2 p) {
    float r = length(p), t = atan2(p.y, p.x);
    float n = fractal(f, p * 4.68, 6, .55);
    float ridge = ridgeNoise(f, float3(p * 8.4, 2.), 5, .61);
    float contours = abs(fract((n + .27 * ridge) * 3.6) - .5);
    float layer =
        (.025 + .024 * ss(-.31, .76, n) + .093 * ss(.116, .018, contours)) * (.25 + .75 * ss(-.177, .49, n));
    float3 c = float3(.012, .065, .067) + phosphor * (.14 * sq(r) + layer);
    float angle = fract(.25 - t / tau);
    if (r < .787) {
        float st = 1. - ss(.001, .0039, abs(fract(r * 5.35 + .5) - .5) / 5.35);
        float axes = min(abs(p.x), abs(p.y));
        float diag = min(abs(p.x + p.y), abs(p.x - p.y));
        float mer = abs(fract(angle * 12. + .5) - .5);
        c += print * (st * .36 + .047 * bell(mer, .018) + .147 * bell(axes, .002) + .09 * bell(diag, .0025));
        c += phosphor * ss(.033, .021, axes) * bell(fract(r * 25. + .5) - .5, .052) * .29;
        c += phosphor * .103 * bell(r - .748, .027);
        c += phosphor * .41 * bell(r - .749, .0026);
    } else {
        float sector = min(abs(fract(angle * 60. + .5) - .5), .499);
        float ink = bell(sector, .052);
        float minor = bell(fract(angle * 180. + .5) - .5, .110);
        float major = bell(fract(angle * 12. + .5) - .5, .017);
        float bg = .149 + .064 * cos(2. * t - .87) + .052 * cos(5. * t + .16);
        c = mix(c, print * bg, ss(.8, .891, r));
        c += print *
             (.286 * minor * ss(.909, .922, r) + .478 * ink * ss(.891, .90, r) + .526 * major * ss(.854, .88, r)) *
             ss(.952, .948, r);
        c += print * bell(r - .882, .0019) * .32;
        c += print * bell(r - .936, .0022) * .29;
    }
    c *= .884 + .073 * cos(772. * p.y);
    c += phosphor * hash(floor(p * 511.)) * .037;
    return float4(c, n);
}

float3 art(Scene w, float2 p) {
    float4 data = backgroundAt(w, p);
    float3 c = data.rgb;
    float r = length(p), t = atan2(p.y, p.x);
    float angle = fract(.25 - t / tau), turns = 3. * w.t;
    if (r < .797) {
        float trail = fract(turns - angle);
        float fade = exp(-8.1 * trail) * ss(.009, .668, r);
        float stroke = bell(min(trail, 1. - trail) * r, .00145);
        float light = .418 + .091 * data.a + .17 * valueNoise(w.f, p * 91.);
        c += phosphor * fade * light + phosphor * stroke * .67;
        c += float3(.07, .56, .336) * bell(min(trail, 1. - trail), .012) * .328;
        const float2 contacts[7] = {float2(.418, .443),  float2(.277, -.532),  float2(-.523, .218),
                                    float2(-.268, .572), float2(-.422, -.364), float2(.62, -.107),
                                    float2(-.098, -.63)};
        for (int i = 0; i < 7; i++) {
            float j = i + .37;
            float2 spot = contacts[i] + .021 * polar(w.a + j * 14.);
            float when = fract(.25 - atan2(spot.y, spot.x) / tau);
            float ping = fract(turns - when);
            float l = length(p - spot);
            float powr = exp(-3.35 * ping);
            float radius = .011 + .147 * sqrt(ping);
            float k = .63 + .31 * cos(j * 22.);
            float ring = bell(l - radius, .005) * powr;
            c += phosphor * (ring * .86 + bell(l, .066) * (.26 + .84 * powr)) * k;
            c += print * (bell(l, .016) + .41 * bell(l - .024, .004)) * (.526 + 1.71 * powr) * k;
        }
    }
    c += phosphor * .23 * bell(r - .909, .032) * bell(sin((t + w.a * 3. - pi * .5) * .5), .075);
    c += float3(.189, .34, .52) * .121 * bell(p.y - .47, .209);
    return c;
}
