#define HUE_A float3(.66, .927, 1.)
#define HUE_B float3(.429, .41, 1.)
#define EDGE float3(.537, .586, 1.)
#define GLASS .66
#define LABEL .52
#define PI2 1.57079632679

float3 moss(Scene w, float2 p) {
    float d = length(p);
    float3 c = mix(float3(.018, .031, .113), float3(.088, .119, .326), ss(.15, .96, d));
    float a = w.a;
    float2 q = turn(p, -.479);
    float n = fractal(w.f, float3(q * float2(6.28, 2.19) + .274 * polar(a), .863 + .29 * sin(a)), 5, .68);
    c += float3(.077, .146, .284) * n;
    c += float3(.014, .372, .389) * ss(.059, .81, q.y) * (.73 + .24 * n);
    c += float3(.187, .032, .296) * ss(.0, -.84, q.y) * (.99 + .48 * n);
    for (int i = 0; i < 4; i++) {
        float k = i;
        float2 g = (p + .031 * polar(a + k + .6)) * (2.578 + 1.49 * k) + 1.43 * k;
        float2 id = floor(g);
        float3 u = h3(id + .04);
        float2 v = fract(g) - .5 - .34 * (u.xy - .5);
        float r = length(v);
        float rad = .132 + .126 * u.x;
        float b = ss(rad + .077, rad - .108, r) + .45 * bell(r - rad, .037);
        c += mix(float3(.34, .813, .943), float3(.733, .359, 1.), u.y) * ss(.584, .91, u.z) * b * (.11 + .077 * k) *
             ss(.26, .88, d);
    }
    return c;
}

float4 bluewing(Scene w, float2 p, float b, float seed) {
    float2 uv = p;
    float y = p.y;
    float x = p.x;
    if (y < -.814 || y > .832 || x < 0. || x > 1.176)
        return 0.;
    float2 origin = float2(.018, .097);
    float2 v = uv - origin;
    float r = length(v), phi = atan2(v.y, v.x);
    float grit = fractal(w.f, uv * 73., 3, .68);
    float fold = .018 * grit;
    float3 col = float3(.023, .027, .037);
    float alpha = 0.;
    float3 cobalt = float3(.053, .242, .93);
    float3 cyan = float3(.067, .789, 1.);
    for (int k = 0; k < 2; k++) {
        bool fore = k == 1;
        float2 q = turn(uv - (fore ? float2(.513, .326) : float2(.405, -.259)), fore ? -.537 : .437);
        float smoothX = q.x;
        float2 u = q / (fore ? float2(.636, .315) : float2(.444, .371));
        u.y *= fore ? 1. - .265 * u.x : 1. + .074 * u.x;
        if (fore)
            u.y += .34 * sq(u.x) - .18 * u.x;
        float contour = pow(pow(abs(u.x), fore ? 2.44 : 2.14) + pow(abs(u.y), fore ? 1.74 : 2.2), .47);
        float veinPhase = phi * (fore ? 31. : 23.) + r * (fore ? 3.11 : -1.79) + .13 * sin(phi * 7.) + fold;
        float dv = abs(sin(veinPhase * .5));
        float edge = contour + fold * .33 + .028 * cos(veinPhase) * ss(.16, .83, r);
        if (fore)
            edge += .046 * sq(u.x + u.y) * ss(-.34, .91, -u.y);
        if (edge > 1.012)
            continue;
        float mask = ss(1.012, .994, edge);
        float cell = abs(length(turn(v, .22) / float2(.553, .177) - float2(.93, .13)) - .67);
        float vein = ss(.172, .016, dv) * ss(.055, .37, r) + .63 * bell(cell, .058) +
                     .121 * ss(.12, .033, abs(sin(veinPhase)));
        float terminal = fore ? ss(.56, 1.08, x + .35 * y) : .42;
        float zone = ss(.927 - .164 * terminal, .841 - .157 * terminal, edge + .025 * grit);
        float fan = .48 + .38 * cos(2.4 * phi - 2. * r + .13 * grit + 1.8 * b);
        float irid = .14 + .39 * fan + .45 * pos(sin(6.1 * r + 1.35 * phi - b * 3.));
        float3 pigment = mix(cobalt, cyan, saturate(irid));
        pigment = mix(float3(.144, .104, .441), pigment, .19 + .81 * b);
        pigment *= .87 + .158 * grit + .097 * sin(veinPhase - .91) + .138 * cos(48. * r + .47 * phi);
        pigment += float3(.22, .321, .21) * bell(sin(7.1 * r + .581 * phi - b * 5.), .44) * b;
        pigment *= 1. - .061 * ss(.0, .5, -u.y) - .64 * vein;
        pigment *= .20 + .86 * ss(.012, .274, r);
        float3 border = float3(.021, .028, .051) + float3(.054, .061, .137) * (.72 + .27 * grit);
        float speck =
            bell(edge - .906, .047) * sp(.5 - .5 * cos(veinPhase - .58), 3.) * (fore ? .89 : .48) * ss(.22, .74, r);
        border += float3(.95, .911, .83) * speck;
        border += float3(.119, .197, .348) * bell(edge - .99, .017);
        float3 wingColor = mix(border, pigment, zone);
        col = mix(col, wingColor, mask);
        alpha = max(alpha, mask);
    }
    return float4(col, alpha);
}

float3 morpho(Scene w, float2 p, float3 c, float seed, float tilt, float mag) {
    if (abs(p.y) > 1.164 || abs(p.x) > 1.29)
        return c;
    float side = p.x > 0. ? 1. : -1.;
    float beat = w.a * mag + seed + .713 * sin(w.a * 2. + seed) + .29 * sin(w.a * 3.);
    float open = .5 + .5 * cos(beat);
    float phi = .118 + 1.103 * pow(open, 1.757) + tilt * side;
    float tip = sin(phi);
    float2 wing = p;
    wing.x = abs(wing.x) / max(.206, cos(phi));
    wing.y -= .262 * wing.x * tip;
    wing.y += .035 * cos(beat - .76 - 2.5 * wing.x) * wing.x;
    float4 layer = bluewing(w, wing, saturate(cos(phi)), seed);
    c = mix(c, layer.rgb, layer.a);
    float R = length((p - float2(0., -.024)) / float2(.049, .344));
    float body = ss(1., .94, R);
    float3 t = float3(.016, .014, .033) +
               .13 * float3(.69, .78, 1.) * bell(p.x + .016, .016) * (.8 + .21 * cos(144. * p.y));
    c = mix(c, t, body);
    float head = length(p - float2(0., .241));
    c = mix(c, float3(.052, .057, .091), ss(.063, .041, head));
    float antenna = abs(abs(p.x) - .013 - .97 * pow(max(0., p.y - .254), 1.47));
    float width = .0043 + .007 * ss(.51, .56, p.y);
    c = mix(c, float3(.06, .081, .128),
            ss(width + .004, width - .002, antenna) * ss(.231, .278, p.y) * ss(.578, .558, p.y));
    return c;
}

float3 art(Scene w, float2 p) {
    float3 c = moss(w, p);
    float a = w.a;
    c += float3(.51, .73, 1.) * motes(p, w.t, float2(2., 4.), 7.86, .009, .647, .134).x;
    c += float3(1., .742, .824) * .81 * motes(p + .52, w.t, float2(-2., 3.), 4.18, .014, .604, .11).x;
    float2 lead = float2(-.094 + .131 * sin(a), .421 + .051 * cos(a * 2.) + .022 * sin(7. * a));
    float2 d = turn(p - lead, .22 + .14 * cos(a)) / .435;
    c += float3(.021, .215, .551) * bell(length(d), .771);
    c = morpho(w, d, c, 1.21, .117 * sin(2. * a), 10.);
    float2 other = float2(.253 + .143 * sin(a + .416), -.429 + .066 * cos(3. * a) + .026 * cos(a * 11.));
    float2 echo = turn(p - other, -.497 - .217 * sin(a)) / .243;
    c = morpho(w, echo, c, 2.372, .22 * cos(a), 13.);
    float2 last = float2(-.327 + .074 * cos(a * 2.), -.499 + .115 * sin(a));
    float2 e = turn(p - last, .41 + .21 * cos(a)) / .158;
    c = mix(c, morpho(w, e, c, 4.162, .093, 12.), .744);
    return c;
}
