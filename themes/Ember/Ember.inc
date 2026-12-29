#define SECOND_CHANNEL 1
#define HAS_TRAIL

#define HUE_A float3(1., .809, .426)
#define HUE_B float3(1., .278, .057)
#define EDGE float3(.92, .41, .217)
#define GLASS .43
#define BAKE
#define LABEL .67

float4 back(Noise f, float2 p) {
    float2 v = turn(p, .14);
    float type = fractal(f, v * 4.3, 5, .84);
    float2 q = v * float2(3.7, 5.85) + .071 * sampleNoise(f, float3(v * 31., 1.)).xy;
    q += .147 * sampleNoise(f, float3(q * 1.57, .2)).xy;
    float w = voro(q);
    float cell = voro(q * 2.65 + 1.36);
    float fine = fractal(f, v * 118., 4, .67);
    float ridge = ridgeNoise(f, float3(v * float2(32., 77.), 3.), 5, .68);
    float flakes = fractal(f, v * float2(14., 32.), 5, .65);
    float heat = (.49 + .24 * type + .27 * flakes) * ss(.52, .086, w);
    heat += bell(w, .047) * .61 + .32 * bell(cell, .029) * ss(.35, .03, w);
    float coal = .031 + .102 * ss(-.44, .87, fine + .75 * flakes) + .27 * ss(.7, 1.53, flakes + fine - .7 * ridge);
    float outline = fractal(f, float2(p.x * 8.3, .08), 5, .56);
    float edge = -.482 + .079 * outline + .013 * fine - .058 * ss(.23, .006, w) + .15 * sq(p.x);
    return float4(coal, heat, edge, flakes);
}

float3 blaze(float x) {
    return float3(1.43 * ss(.014, .832, x), 1.23 * sp(ss(.194, 1.37, x), 1.45), .95 * sp(ss(.68, 1.75, x), 1.8));
}

float fuel(Scene w, float2 p, float t, float z) {
    float a = w.a;
    float height = p.y + .63;
    float2 q = p * float2(4.1, 2.6) - float2(0., 5.25 * t);
    float curl = fractal(w.f, float3(q + 3.766, z + .73), 4, .59);
    float2 b = q + float2(.57 * curl + .18 * sin(4. * a + height * 5.3), -.095 * curl);
    b += sampleNoise(w.f, float3(q * 2.45, z * 2.)).xy * float2(.22, .11);
    float grain = ridgeNoise(w.f, float3(b * 1.14, z), 5, .487);
    float n = fractal(w.f, float3(b * .81, z), 5, .50);
    float area = .918 - .67 * grain + .466 * n + .147 * curl;
    area += .153 * sin(8. * p.x + cos(2. * a) + height * 1.3) + .064 * cos(19. * p.x + sin(a));
    return area - (1.06 - .55 * abs(p.x)) * height;
}

float3 art(Scene w, float2 p) {
    float4 data = backgroundAt(w, p);
    float a = w.a;
    float h = p.y + .62;
    float ground = fractal(w.f, float3(p * 5. + polar(a * 3.), cos(a * 2.)), 4);
    float ember = .83 + .146 * sin(a * 5. + ground * 3. + p.x * 7.) + .24 * ground;
    float3 coal = float3(1., .81, .744) * data.x * clamp(.74 + .62 * ground, .27, 1.2);
    coal += blaze(data.y * ember * .89 + .044 * data.w) * .928;
    float smoke = drift(w.f, p * float2(4.3, 3.42), float2(-1., 4.6), w.t, 6);
    float3 c = float3(.053, .026, .037) + float3(.32, .071, .023) * exp(-1.33 * h) * (.928 + .68 * smoke);
    c += float3(.21, .17, .158) * sp(.13 + .35 * smoke, 1.38) * ss(-.15, .81, p.y);
    float t = fract(w.t * 3.);
    for (int i = 0; i < 4; i++) {
        float z = .69 * float(i);
        float2 v = p + float2(.08 * sin(z * 11. + a * 3.), .062 * float(i));
        float F = mix(fuel(w, v, t, z + .17), fuel(w, v, t - 1., z + .17), ss(0., 1., t));
        float thickness = .151 + .021 * float(i);
        float3 flame = blaze(pos(F) * 1.337);
        flame += float3(.89, .31, .054) * bell(F - .279, .044) * ss(.514, -.12, p.y);
        c += flame * (thickness + .115 * ss(.34, -.51, p.y));
    }
    c = mix(c, coal, ss(data.z + .027, data.z - .023, p.y));
    c *= 1. - .21 * bell(length(p) - .828, .113);
    c += float3(.927, .209, .014) * bell(data.z - p.y, .105) * (.377 + .29 * ground);
    for (int spark = 0; spark < 5; spark++) {
        float rep = 6. + spark;
        float speed = rep + float(2 * spark);
        float2 g = (p + .084 * float2(sin(4. * a + p.y * 4. + spark), .0)) * rep + 3.31 * spark;
        g.y -= speed * w.t;
        float2 cell = floor(g);
        cell.y -= floor(cell.y / speed) * speed;
        float3 v = h3(cell + float2(.814, 1.658));
        float2 pt = fract(g) - .5 - .57 * (v.xy - .5);
        pt = turn(pt, .43 * sin(5. * a + spark + p.y * 6.));
        float R = length(pt * float2(1.47, .64 - v.x * .33)) * (1. / (.016 + .064 * sq(v.y)));
        float burn = ss(.26, .95, v.z) * ss(.93, .16, p.y) * ss(-.76, -.36, p.y);
        burn *= .69 + .34 * sin(a * 7. + v.z * 13.);
        c += float3(1.21, .51, .089) * burn * (1.35 * bell(R, .81) + .27 * bell(R, 2.21));
    }
    return c;
}

inline float liftX(float h, float3 v, float seed) {
    float drift = (v.x - .5) * 1.42;
    return drift + .153 * sin(h * 4.173 + v.y * 17.47) + .049 * cos(h * 9.8 + seed * 5.76) + .13 * h * (v.z - .39);
}

float3 flight(Scene w, float2 p, float3 c, float r, float theta) {
    if (p.y < -.68 || r > 1.226)
        return c;
    float3 lg = 0.;
    for (int i = 0; i < 31; i++) {
        float k = float(i) + .62;
        float3 v = h3(float2(k, 5.918));
        float t = fract(w.t * (3. + floor(v.z * 4.)) + v.x + .479 * k);
        float h = -.47 + 1.81 * (t * (1.36 - .36 * t));
        float depth = H(k * 67. + 2.);
        float len = .091 + .203 * depth;
        float y = h - p.y;
        if (y < -.11 || y > len + .022)
            continue;
        float x = liftX(p.y, v, k);
        float d = p.x - x;
        if (abs(d) > .138)
            continue;
        float rad = .0039 + .0092 * sq(depth);
        float fall = ss(len, .0, y) * ss(-.007, .014, y);
        float2 head = float2(p.x - liftX(h, v, k), y);
        float3 rust = float3(1., .162, .019);
        float3 yellow = float3(1., .773, .243);
        float3 tint = mix(rust, yellow, .36 + .59 * ss(len * .56, .0, y));
        float flicker = .674 + .24 * sin(k * 5.6 + 8. * w.a) + .1 * cos(k * 7.8 + 12. * w.a);
        float3 glint = tint * bell(length(head), rad * 1.359) + rust * .46 * bell(length(head), rad * 3.83);
        float curve = bell(d, rad * (.28 + .58 * fall));
        glint += fall * mix(rust, tint * .851, sq(fall)) * (curve + .384 * bell(d, rad * 2.15));
        glint += yellow * 1.13 * bell(length(head), rad * .62);
        lg += glint * (.376 + .638 * depth) * flicker * ss(.013, .232, t) * ss(.988, .60, t);
    }
    float occ = ss(.192, .424, length(p * float2(.73, 1.09))) * (.249 + .751 * ss(.025, .075, abs(r - .827)));
    return c + lg * occ * ss(1.204, 1.079, r) * 1.16;
}
