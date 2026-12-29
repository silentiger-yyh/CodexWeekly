#ifndef GLASS
#define GLASS 1.
#endif
#ifndef REFRACT
#define REFRACT .105
#endif
#ifndef VIS
#define VIS 1.
#endif
#ifndef EDGE
#define EDGE float3(.60, .71, .84)
#endif
#ifndef RING
#define RING .827
#endif
#ifndef LABEL
#define LABEL .55
#endif
#ifndef DIAL
#define DIAL .048
#endif
inline float3 studio(Scene w, float2 p, float3 c, float r, float theta, float rn) {
    float t = theta - .04 * sin(w.a);
    float3 metal = EDGE;

    c *= 1. - .27 * ss(.86, 1., r);
    float3 view = float3(p, sqrt(pos(1. - r * r)));
    float3 env = reflect(float3(0., 0., -1.), view);
    float soft = sp(dot(env, normalize(float3(-.64, .93, -.32))), 7.);
    float sheet = sp(dot(env, normalize(float3(-.29, .96, -.63))), 17.);
    float kick = sp(dot(env, normalize(float3(.69, -.87, -.35))), 13.);
    float rb = r + .003 * sin(t * 4);
    float3 spec = paper * (.116 * soft + .14 * sheet + .085 * kick) * (.38 + .62 * ss(.42, .98, r));
    spec += paper * (soft * .24 * ss(.885, .9, r) + .18 * kick * ss(.9, .907, r)) * ss(.97, .93, r);
    spec += pow(1. - view.z, 3.) * (.054 + .16 * pow(.5 + .5 * cos(t * 2. - .9), 5.)) * metal;
    spec += metal * bell(r - .948, .016) * (.075 + .185 * sp(cos(3. * t + 1.15), 8.));
    spec += metal * bell(rb - .930, .0028) * (.093 + .31 * sp(cos(t * 2. + 1.1), 18.));
    c += spec * GLASS;
    if (r > .945) {
        float x = (r - .961) / .039;
        float an = cos(t * 2. + 1.61);
        float light = .21 + .25 * an + .103 * cos(t * 7. - .25) + .040 * cos(t * 14. + .4);
        float shine =
            .11 + .64 * sp(cos(t - 2.4), 12.) + .92 * sp(cos(t + .36), 28.) + .42 * sp(cos(t + 2.27), 21.);
        float3 tint = mix(metal, float3(1., 1., 1.), .27);
        float3 steel = tint * (.056 + .235 * pos(light) + .078 * rn);
        steel *= .85 + .19 * sin(x * 33.);
        steel += tint * (.04 + pos(.16 + .32 * cos(t * 2. - .28))) * bell(x - .07, .20);
        steel += metal * shine * (.21 * bell(x - .37, .25) + .94 * bell(x - .40, .061));
        steel += tint * (.22 + shine) * bell(x - .85, .077);
        steel += tint * bell(x + .06, .040) * (.20 + pos(light));
        c = mix(c, steel, ss(.953, .963, r));
        c += tint * bell(r - .954, .002) * (.036 + .33 * pos(-light + .42));
    }
    return c;
}

inline float3 progress(Scene w, float2 p, float3 c, float r, float theta) {
    float portion = fract(.25 - theta / tau);
    float u = saturate(portion / max(.0001, w.amount));
    float3 endColor = w.amount <= .25 ? float3(1., .32, .19) : HUE_B;
    float3 tint = mix(w.amount <= .25 ? float3(1., .78, .21) : HUE_A, endColor, u);
    float2 endp = RING * polar(pi * .5 - tau * w.amount);
    float2 startp = float2(0., RING);
    float2 bead = RING * polar(pi * .5 - tau * w.pace);
    float radial = abs(r - RING);
    float dist = portion < w.amount ? radial : min(length(p - startp), length(p - endp));
    float ep = length(p - endp);
    float d2 = length(p - bead);
    float aa = w.px * .64;
    float halfw = DIAL * .5;
    c *= 1. - .32 * bell(abs(r - RING + .004), halfw + .021);
    c = mix(c, float3(.065, .082, .100), .30 * ss(halfw + .006, halfw + .003, radial));
    c = mix(c, paper, .204 * ss(halfw, halfw - aa, radial));
    c += paper * .13 * bell(r - RING + halfw - .003, .003);
    if (w.amount > 0.) {
        c += tint * .113 * bell(dist, halfw + .043);
        c += tint * .27 * bell(dist, halfw + .0105);
        float3 fill = mix(tint, paper, .09 + .22 * bell(r - RING - .014, .005));
        c = mix(c, fill, ss(halfw + aa, halfw - aa, dist));
        c += endColor * .8 * bell(ep, .066);
        c = mix(c, float3(1.06, 1.06, 1.06), ss(.042 + aa, .041 - aa, ep));
    }
    if (w.pace < 0.)
        return c;
    float2 b = (p - bead) / (1. + .12 * w.highlight);
    d2 = length(b);
    c *= 1. - .56 * bell(length(b + float2(0., .009)), .084);
    c += float3(.65, .29, .02) * .25 * bell(d2, .094);
    float3 brass =
        mix(float3(.85, .47, .083), float3(1.03, .849, .482), ss(-.073, .047, dot(b, float2(-.48, .86))));
    brass += .34 * bell(length(b - float2(-.023, .031)), .024) * float3(.75, .96, .88);
    brass += .25 * bell(d2 - .056, .004);
    c = mix(c, float3(.136, .087, .036), ss(.071 + aa, .070 - aa, d2));
    c = mix(c, brass, ss(.066 + aa, .066 - aa, d2));
    if (w.highlight > 0.)
        c += float3(1., .86, .52) * w.highlight * bell(d2 - .091, .011);
    if (w.amount > 0. && length(endp - bead) < .085)
        c = mix(c, paper, ss(.026 + aa, .026 - aa, d2));
    return c;
}

float4 shade(Scene w, float2 p) {
    float r = length(p), theta = atan2(p.y, p.x);

    float3 c = plate * (1. - .91 * bell(length((p + float2(.01, .08)) * float2(.94, 1.)), .93));
    c += EDGE * .018 * bell(r - 1., .09);
#ifdef OUTSIDE
    c = outside(w, p, c);
#endif
    if (r < 1.) {
        float2 q = p * (1. - REFRACT * (1. - r * r));
        c = art(w, q) * VIS;
        float bg = exp(-pow(length(p * float2(1.83, 3.58)), 2.8));
        c *= 1. - LABEL * bg;
        float rn = hash(floor(p / w.px) + 2.83) - .5;
        c = studio(w, p, c, r, theta, rn);
        c += rn * (.012 + .015 * sqrt(max(0., c.g)));
        c = progress(w, p, c, r, theta);
    }
#ifdef TOP
    c = over(w, p, c);
#endif
#ifdef HAS_TRAIL
    c = flight(w, p, c, r, theta);
#endif
    float3 rgb = film(c);
    if (r < 1.)
        return float4(rgb, 1.);
    // Remove the studio backdrop while keeping the shadow and outlying details.
    // Return premultiplied color for both Core Animation and UpdateLayeredWindow.
    float3 light = rgb - plate;
    float opacity = max(ss(.001, .15, max(light.r, max(light.g, light.b))), .33 * ss(1.19, 1., r));
    float3 shadow = 1. - rgb / plate;
    opacity = max(opacity, max(shadow.r, max(shadow.g, shadow.b)) * ss(1.32, 1.1, r));
    return float4(clamp(rgb - plate * (1. - opacity), 0., opacity), opacity);
}

// Uniforms: loop phase, remaining quota, expected quota (-1 means unknown), samples per axis.
// Pointer xy is normalized to the disc. z controls water tilt and w highlights the pace marker.
float4 renderPixel(Noise f, ATLAS_PARAM float2 pixel, float side, float4 frame, float4 pointer) {
    int samples = int(frame.w);
    float scale = 56. / 41.;
    Scene w;
    w.f = f;
    SET_ATLAS(w)
    w.t = fract(frame.x);
    w.a = w.t * tau;
    w.px = 2. * scale / (side * frame.w);
    w.amount = frame.y;
    w.pace = frame.z;
    w.pointer = pointer.xy;
    w.hover = pointer.z;
    w.highlight = pointer.w;
    float4 result = 0.;
    for (int j = 0; j < samples; j++)
        for (int i = 0; i < samples; i++) {
            float2 p = ((pixel + (float2(i, j) + .5) / frame.w) / side - .5) * float2(2., -2.) * scale;
            result += shade(w, p);
        }
    return result / (frame.w * frame.w);
}
