#define HAS_TRAIL

#define HUE_A float3(1., .90, .76)
#define HUE_B float3(.76, .72, 1.)
#define EDGE float3(.59, .56, .73)
#define TOP
#define OUTSIDE
#define GLASS .36
#define REFRACT 0.
#define LABEL .76
UNIFORM float3 soleil = float3(-.765, .572, .30);

float tilt(Scene w) {
    return .449 + .037 * sin(w.a);
}

float pitch(Scene w) {
    return .372 + .049 * cos(w.a);
}

float3 ringFrame(Scene w, float2 p, float z) {
    float2 q = turn(p, -tilt(w));
    float s = pitch(w);
    float2 rot = turn(float2(q.y, z), -asin(s));
    return float3(q.x, rot);
}

float bands(Scene w, float r) {
    float k = r * 55.;
    float grains = fractal(w.f, float2(k, 53.62), 5, .66);
    float variation = valueNoise(w.f, float2(k * 7., 8.));
    float m = .58 + .12 * grains + .08 * sin(2. * k) + .04 * variation;
    m *= .32 + .68 * ss(1.037, 1.18, r);
    m *= 1. - .95 * ss(.021, .011, abs(r - 1.227));
    m *= 1. - .60 * ss(.009, .004, abs(r - 1.332));
    m *= 1. - .94 * ss(.023, .012, abs(r - 1.488));
    m *= 1. - .62 * ss(.009, .004, abs(r - 1.571));
    m *= ss(1.018, 1.044, r) * ss(1.612, 1.605, r);
    return m;
}

float3 art(Scene w, float2 p) {
    float z = sqrt(pos(1. - len2(p)));
    float3 n = float3(p, z);
    float3 m = ringFrame(w, p, z);
    float3 sun = ringFrame(w, soleil.xy, soleil.z);
    float y = m.y;
    float3 v = float3(turn(m.xz, w.a), y);
    float g = fractal(w.f, v * float3(3.5, 3.5, 18.) + 2., 5, .64);
    y += .009 * g + .007 * fractal(w.f, v * 5., 4);
    float x = y * 14.3;
    float velocity = fractal(w.f, float3(4. * v.xy, x * 4.2 + .31 * g), 4, .58);
    float bands0 = .21 * sin(2.2 * x + .23 * g) + .6 * fractal(w.f, float2(x, 14.), 6, .62);
    float grain = fractal(w.f, float2(x * 10., 16.5), 4, .64);
    float3 lat = mix(float3(.83, .66, .49), float3(.72, .58, .47), .5 - .37 * y);
    lat = mix(lat, float3(.41, .44, .55), ss(.57, .98, abs(y)));
    lat = mix(lat, float3(.51, .35, .27), .57 * bell(y - .23, .066) + .47 * bell(y + .31, .074));
    lat = mix(lat, float3(.94, .78, .625), .64 * bell(y - .48, .083));
    lat *= 1.05 + .23 * bands0 + .096 * velocity + .053 * grain;
    float nd = dot(n, soleil);
    float shade = pos((nd + .08) / 1.08);
    float3 c = lat * pow(shade, .65) * 1.17;
    c += float3(.037, .042, .082) + float3(.117, .127, .199) * ss(-.14, -.83, nd);
    if (m.y < 0.) {
        float3 cast = m - m.y / sun.y * sun;
        float oc = bands(w, 1. + (length(cast) - 1.) * 1.89);
        c *= 1. - .9 * oc;
    }
    c += float3(.45, .64, .91) * sp(1. - z, 2.7) * (.28 + .8 * shade);
    c += float3(.46, .33, .18) * sp(1. - z, 1.5) * shade;
    return c;
}

float3 rock(Scene w, float2 p, float3 c, bool front) {
    float2 q = turn(p, -tilt(w));
    float s = pitch(w);
    float projected = -q.y / s;
    if ((q.y > 0.) == front)
        return c;
    float3 pt = float3(q.x, 0., projected);
    float r = 1. + (length(pt) - 1.) * 1.89;
    if (r < 1.016 || r > 1.620)
        return c;
    float z = projected * sqrt(1. - s * s);
    if (length(p) < 1. && z < sqrt(pos(1. - len2(p))))
        return c;
    float3 sun = ringFrame(w, soleil.xy, soleil.z);
    float shadow = length(pt - sun * min(dot(pt, sun), 0.));
    float lighting = .24 + .76 * ss(.975, 1.023, shadow);
    float3 hue = mix(float3(.60, .62, .76), float3(1., .84, .67), ss(1.63, 1.12, r));
    float k = bands(w, r);
    float n = sampleNoise(w.f, float3(turn(pt.xz, w.a) * 83., 12.)).x;
    float3 ice = lighting * hue * (.19 + 1.12 * k + .08 * n);
    float mask = ss(.0, .67, k);
    return mix(c, ice, mask);
}

float3 outside(Scene w, float2 p, float3 c) {
    return rock(w, p, c, false);
}

float3 over(Scene w, float2 p, float3 c) {
    float2 q = turn(p, -tilt(w));
    float b = ss(.045, .126, abs(length(p) - .827));
    float protect = saturate(
        min(length(p - .827 * polar(pi * .5 - tau * w.pace)), length(p - .827 * polar(pi * .5 - tau * w.amount))) *
            10. -
        .65);
    float3 u = rock(w, p, c, true);
    c = mix(c, u, (.52 + .48 * b) * protect);
    float angle = w.a + .33;
    float2 moon = turn(float2(1.21 * cos(angle), -.61 * sin(angle)), tilt(w));
    float2 ds = (p - moon) / .048;
    float d = length(ds);
    if ((sin(angle) >= 0. || length(p) > 1.) && d < 1.) {
        float3 n = float3(ds, sqrt(pos(1. - d * d)));
        float light = saturate(dot(soleil, n));
        c = mix(c, (.18 + .132 * fractal(w.f, n * 4.) + .78 * light) * float3(.638, .776, .925) + .119 * sp(d, 6.),
                ss(1., .936, d) * protect);
    }
    return c;
}

float3 flight(Scene w, float2 p, float3 c, float r, float theta) {
    if (r < .40 || r > 1.289)
        return c;
    float a = w.a + .33;
    float2 moon = turn(float2(1.21 * cos(a), -.61 * sin(a)), tilt(w));
    float2 u = turn(p, -tilt(w)) / float2(1.21, .61);
    float delay = tailAngle(a, atan2(-u.y, u.x));
    if (delay > 1.68)
        return c;
    float2 q, po;
    float3 lg = 0.;
    float orbit = tilt(w), sweep = delay;
    for (int i = 0; i < 3; i++) {
        orbit = .449 + .037 * sin(w.a - sweep);
        q = turn(p, -orbit);
        po = q / float2(1.21, .61);
        sweep = tailAngle(a, atan2(-po.y, po.x));
    }
    float phi = a - sweep;
    float visibility = sin(phi) > 0. ? 1. : ss(1., 1.019, r);
    float limit = ss(
        .09, .154,
        min(length(p - .827 * polar(pi * .5 - tau * w.pace)), length(p - .827 * polar(pi * .5 - tau * w.amount))));
    float stretch = max(.41, length(float2(1.21 * sin(phi), .61 * cos(phi))));
    float dr = (length(po) - 1.) * .738 / stretch;
    float d = max(0., sweep);
    float falloff = ss(1.53, -.23, d) * ss(.014, .076, sweep);
    float3 silver = float3(.61, .776, 1.);
    float3 amber = float3(1., .758, .454);
    float3 ice = mix(amber, silver, ss(.7, .06, sweep));
    float size = .007 + .014 * ss(.88, .01, d);
    lg += falloff * ice * (.861 * bell(dr, size) + .365 * bell(dr, size * 2.92) + .12 * bell(dr, .111));
    lg += falloff * paper * .745 * bell(dr - .005, size * .445);
    lg += falloff * ice * .35 * bell(dr + .030 * sin(4. * d), .004);
    lg += streamDust(w, d, dr, 1.46, 11.57, silver, .107, .666) * ss(.064, .133, sweep);
    float2 across = p - moon;
    lg += accent(across - float2(-.021, .02), silver, .317, .019);
    lg += silver * .125 * bell(length(across), .078);
    return c + lg * visibility * limit * ss(1.28, 1.235, r) * (.248 + .527 * ss(.027, .082, abs(r - .827)));
}
