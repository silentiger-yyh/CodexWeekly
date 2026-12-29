#define SECOND_CHANNEL 1
#define HUE_A float3(.986, .928, .833)
#define HUE_B float3(.891, .736, .561)
#define EDGE float3(.777, .75, .707)
#define GLASS .16
#define LABEL .29
#define REFRACT 0.
#define TOP
UNIFORM float3 warmWhite = float3(.975, .891, .786);

float3 lathe(float2 p, float a) {
    float r = length(p), t = atan2(p.y, p.x);
    float l = .341 + .201 * cos(2. * t + 1.614) + .081 * cos(5. * t) + .048 * sin(11. * t);
    l += .55 * sp(cos(2. * t - .27), 16.) + .516 * sp(cos(3. * t + 1.62), 13.);
    return warmWhite * (l + .027 * sin(611. * r + a) + .044 * hash(floor(673. * p)));
}

float3 art(Scene w, float2 p) {
    float a = 4. * w.a;
    float2 q = turn(p, a);
    float r = length(q);
    float phi = atan2(p.y, p.x);
    float t = atan2(q.y, q.x);
    float2 u = q - float2(.00285, .0011);
    float dist = length(u);
    float grain = valueNoise(w.f, float2(r * 296., 1.831));
    float cutting = fractal(w.f, float2(dist * 121., 41.), 4, .67);
    float track = sin(dist * 937. + .134 * sin(t * 3.) + .273 * cutting);
    float light = cos(2. * phi + 1.64 + .293 * sin(2. * w.a) + .023 * cutting);
    float shine = sp(.5 + .5 * light, 10.) * .40 + .318 * sp(.5 + .5 * light, 2.3);
    shine += .18 * sp(cos(2. * phi - 1.64 + .29 * sin(w.a)), 18.);
    shine += .067 * sp(cos(5. * phi - 1.4), 6.);
    float3 tint = mix(float3(.696, .752, .853), warmWhite, .44 + .41 * cos(phi - 2.11));
    float3 c =
        float3(.038, .044, .057) + tint * (.059 + shine) * (.77 + .246 * track + .091 * grain + .071 * cutting);
    float dark = 0.;
    for (int i = 0; i < 4; i++) {
        float mid = .509 + .127 * i + .021 * sin(float(i) * 13.7);
        dark = max(dark, ss(.012, .008, abs(dist - mid)));
        c += tint * .184 * bell(dist - mid + .009, .0026);
    }
    c *= 1. - .349 * dark;
    float scratch = sampleNoise(w.f, float3(q * float2(11., 303.), 35.)).y;
    c += .081 * ss(.80, .99, scratch) * ss(.59, .83, valueNoise(w.f, q * 7.));
    c += stars(q, .0, 19., .641, .096) * .431;
    if (r < .466) {
        float papergrain = fractal(w.f, q * 174., 3, .62);
        float3 label =
            mix(float3(.371, .047, .049), float3(.851, .139, .093), ss(-.48, .43, q.y + .104 * papergrain));
        label += float3(.144, .08, .048) * sq(cos(t + .16)) * .72;
        label *= .952 + .071 * papergrain;
        label += warmWhite * bell(r - .416, .0028) * .42;
        label += warmWhite * bell(r - .389, .0019) * .517;
        label += warmWhite * bell(r - .342, .003) * ss(.512, .744, -q.y / .39) * .32;
        float mark = box((q - float2(0., .319)), float2(.050, .006));
        label += warmWhite * .63 * ss(.001, -.001, mark);
        label += warmWhite * .71 * ss(.006, .004, abs(q.y - .291)) * ss(.124, .11, abs(q.x));
        float foil = ss(.16, .21, abs(sin(t * 20.))) * ss(.051, .024, abs(q.x));
        label += warmWhite * .51 * ss(.005, .002, abs(q.y + .324)) * ss(.18, .126, abs(q.x)) * foil;
        label *= 1. - .29 * bell(r - .361, .009);
        label += .107 * bell(r - .373, .005);
        label += .27 * shine;
        label = mix(label, lathe(p, a), ss(.048, .041, r));
        c = mix(c, label, ss(.445, .441, r));
        c *= 1. - .618 * bell(r - .459, .007);
    }
    c = mix(c, lathe(p, .0), ss(.937, .945, r));
    return c;
}

float3 segment(float3 c, float2 p, float2 A, float2 B, float rad, float phi) {
    float2 dir = normalize(B - A);
    float r = sdist(p, A, B);
    float x = dot(p - A, perp(dir)) / rad;
    float v =
        .282 + .26 * x + .582 * bell(x + .311, .32) + .691 * bell(x + .466, .106) + .246 * bell(x - .717, .088);
    float shade = .836 + .161 * cos(18. * dot(p - A, dir) + phi);
    c *= 1. - .745 * ss(rad + .033, rad - .002, sdist(p + float2(-.028, .029), A, B));
    return mix(c, warmWhite * v * shade, ss(rad + .003, rad - .002, r));
}

float3 over(Scene w, float2 p, float3 c) {
    if (p.x < .27 || p.y < .022)
        return c;
    float a = w.a;
    float2 center = float2(.865, .622);
    float r = length(p - center);
    float2 dir = turn(float2(-.179, -.333), .058 * sin(a) + .005 * sin(4. * a));
    float2 elbow = center + dir;
    float2 stylus = elbow + turn(float2(-.143, -.074), .058 * sin(a));
    if (r < .166) {
        float3 steel = lathe(p - center, .456);
        c *= 1. - .43 * bell(r, .166);
        c = mix(c, float3(.088, .092, .103), ss(.136, .132, r));
        c = mix(c, steel, ss(.122, .118, r));
        c *= 1. - .68 * bell(r - .105, .005);
        c = mix(c, steel * .43, ss(.094, .086, r));
        c += warmWhite * .46 * bell(r - .081, .002);
    }
    c = segment(c, p, center, elbow, .035, .479);
    c = segment(c, p, elbow, stylus, .033, .981);
    c = segment(c, p, center + dir * .08, center + dir * .317, .049, .714);
    c = segment(c, p, center - dir * .12, center + dir * .089, .071, .011);
    float2 q = turn(p - stylus, -.441 - .058 * sin(a));
    float d = box(q, float2(.088, .05)) - .007;
    c *= 1. - .647 * ss(.032, .0, box(q + float2(.002, .047), float2(.104, .064)));
    float3 head = warmWhite * (.314 + .132 * sin(17. * q.y) + .41 * bell(q.y + .031, .009));
    head += .373 * bell(abs(q.y) - .041, .004);
    head = mix(head, float3(.122, .107, .108), ss(.045, .024, q.x));
    head += .25 * bell(q.x - .033, .005);
    head += .56 * bell(q.x + .066, .003) * ss(.019, .012, abs(q.y));
    head = mix(head, float3(.947, .106, .054), ss(-.013, -.018, q.y) * ss(.0, -.01, q.x));
    c = mix(c, head, ss(.002, -.002, d));
    return c;
}
