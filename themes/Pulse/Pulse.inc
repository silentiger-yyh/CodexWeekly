#define HAS_TRAIL

#define HUE_A float3(.436, .897, 1.)
#define HUE_B float3(.901, .496, 1.)
#define EDGE float3(.758, .468, .932)
#define GLASS .79
#define LABEL .71

float3 laser(float v) {
    float3 tint = mix(float3(.115, .584, 1.), float3(.376, .133, 1.), ss(-.78, .12, v));
    return mix(tint, float3(1., .132, .478), ss(.0, .88, v));
}

float3 harp(Scene w, float2 p) {
    float3 c = 0.;
    float a = w.a;
    float x = p.x;
    float t = p.y;
    float beam = sin(x * 4. + a * 2.);
    float2 amp = polar(w.a * 3.);
    for (int k = 0; k < 3; k++) {
        float i = k;
        float ph = 2.182 * i;
        float large = .203 * cos(3.8 * x - .47 * sin(a + ph * 4.) + ph) + .108 * sin(7.4 * x - 2. * a + i * 2.1);
        float small = .158 * sin(5.6 * x + ph + 2. * a) + .079 * cos(12.6 * x - 4. * a);
        float y0 = .349 + .093 * sin(2. * a + ph) + .36 * large;
        float y1 = y0 + small + .66 * large;
        float range = .227 + .073 * sin(a + x * 8.);
        float3 tint = laser(x + .241 * cos(2. * a + ph) + .07 * i);
        if (abs(t - (y0 + y1) * .5) > .514)
            continue;
        float3 cluster = 0.;
        for (int j = 0; j < 19; j++) {
            float v = (float(j) + .5) / 19.;
            float h = H(float(j) + 13.2 * i);
            float h2 = H(j + 18.12 * i - .38);
            float shape = mix(y0, y1, v);
            float shift = sin(6.24 * x + 3. * a + i * 1.38);
            shape += range * shift * v * (1. - v);
            shape += .017 * sin(11.3 * x + 2. * a + 12. * h) + .024 * (h2 - .5);
            float speed = 1. + i;
            float pulse = cos(7.28 * x - 6. * a + 12. * v + i);
            float focus = .45 + .55 * sq(cos(4.9 * v + a + 2.4 * x + ph));
            float width = .0018 + .0057 * (1. - focus) + .0012 * h;
            float phi = .69 + .31 * cos(49. * x - 5. * a + 22. * h);
            float delta = (t - shape) / width;
            float core = bell(delta, 1.1) + .207 * bell(delta, 3.8);
            float spark = sp(pulse, 19.) * phi;
            float3 color = mix(tint, float3(.937, .881, 1.), .13 * focus + .261 * spark);
            cluster += color * core * focus * (.46 + 1.051 * spark) * (.56 + .66 * h);
        }
        c += cluster * .497 + tint * bell(t - (y0 + y1) * .5, .163) * .167;
    }
    return c;
}

float3 art(Scene w, float2 p) {
    float a = w.a;
    float2 q = turn(p, .061);
    float3 c = float3(.029, .022, .083) + laser(p.x) * .166 * ss(.11, 1.17, length(p));
    float3 field = harp(w, q);
    c += field;
    float2 b = p;
    b.y += .526 - .129 * p.x * p.x;
    float index0 = floor(b.x * 27.5 + .5);
    float x = index0 / 27.5;
    float sharp = b.x - x;
    float z = b.y;
    float3 hue = laser(x + .135 * sin(a));
    float k = .501 + .161 * cos(10. * x + 4. * a) + .193 * sin(17. * x - 7. * a) + .125 * cos(41. * x + 6. * a);
    k += .27 * valueNoise(w.f, float3(x * 18., polar(6. * a) * 1.6));
    float rise = (.014 + .33 * pow(saturate(k), 1.471)) * ss(.83, .384, abs(x));
    float edge = ss(.014, .011, abs(sharp));
    float height = z >= 0. ? z : -z * 1.27;
    float cap = ss(rise + .004, rise - .003, height);
    float spec = .61 + .54 * bell(sharp + .006, .004) + .096 * cos(sharp * 716.);
    float glow = bell(height - rise, .006);
    float intensity = ss(.875, .698, abs(p.x)) * (z < 0. ? .411 * exp(6. * z) : 1.);
    c += hue * intensity * edge * cap * spec;
    c += paper * intensity * edge * glow * .94 * ss(.008, .022, rise);
    c += hue * intensity * bell(sharp, .024) * bell(height - rise, .049) * .229;
    c += hue * intensity * bell(z, .015) * .69;
    c += hue * intensity * bell(z, .136) * .157;
    c += hue * stars(p + .013 * polar(2. * a), a, 32., 1.37, .417) * .66;
    c += paper * motes(p, w.t, float2(1., 3.), 7.88, .005, .677, .07).x * .523;
    return c;
}

float traceH(float x, float a, float i, float v) {
    float ph = 2.182 * i;
    float large = .203 * cos(3.8 * x - .47 * sin(a + ph * 4.) + ph) + .108 * sin(7.4 * x - 2. * a + i * 2.1);
    float small = .158 * sin(5.6 * x + ph + 2. * a) + .079 * cos(12.6 * x - 4. * a);
    float y0 = .349 + .093 * sin(2. * a + ph) + .36 * large;
    float y1 = y0 + small + .66 * large;
    float range = .227 + .073 * sin(a + x * 8.);
    return mix(y0, y1, v) + range * sin(6.24 * x + 3. * a + i * 1.38) * v * (1. - v);
}

float3 flight(Scene w, float2 p, float3 c, float r, float theta) {
    float2 q = turn(p, .061);
    if (q.y < -.126 || r > 1.064)
        return c;
    float3 lg = 0.;
    for (int j = 0; j < 3; j++) {
        float i = j;
        float v = fract(.64 + .76 * i);
        float T = fract((3. + i) * w.t + .37 * i);
        float dir = j == 1 ? -1. : 1.;
        float x = (2.41 * T - 1.22) * dir;
        float z = (x - q.x) * dir;
        if (z < -.18 || z > .99)
            continue;
        float tail = .647 + .09 * i;
        float retime = w.a - pos(z) * tau / ((3. + i) * 2.41);
        float y = traceH(q.x, retime, i, v);
        float l = traceH(q.x + .004, retime - .004 * dir * tau / ((3. + i) * 2.41), i, v);
        float dist = (q.y - y) * rsqrt(1. + sq((l - y) / .004));
        float2 dv = q - float2(x, traceH(x, w.a, i, v));
        float3 tint = laser(q.x + .24 * cos(2. * w.a + 2.182 * i) + .07 * i);
        float fall = ss(tail, -.13, z) * ss(-.009, .005, z);
        float active = ss(-1.14, -.71, x * dir) * ss(1.16, .826, x * dir);
        float w0 = .0025 + .008 * fall;
        float glow = .51 * bell(dist, .036) + .136 * bell(dist, .084);
        float3 streak = tint * (glow + 1.14 * bell(dist, 1.69 * w0));
        streak += paper * bell(dist, w0) * .99 * fall;
        for (int strand = 0; strand < 3; strand++) {
            float span = (float(strand) - 1.) * .048 * z;
            float shift = .136 * sin(8. * z - .6 * float(strand)) * z;
            streak += tint * .47 * bell(dist - span - shift, .0042) * ss(.013, .209, z);
        }
        lg += active * (accent(dv, mix(tint, paper, .216), .974, .024) + fall * streak);
    }
    float protect = .083 + .917 * ss(.031, .079, abs(r - .827));
    return c + lg * protect * ss(1.037, .931, r) * ss(.127, .336, p.y) * .846;
}
