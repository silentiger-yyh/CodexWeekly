#define HUE_A float3(1., .694, .496)
#define HUE_B float3(.998, .328, .64)
#define EDGE float3(.90, .466, .779)
#define GLASS .68
#define LABEL .73
#define BAKE
UNIFORM float3 pink = float3(.957, .142, .384);
UNIFORM float3 indigo = float3(.216, .190, .666);

float4 back(Noise f, float2 p) {
    float3 col = 0.;
    float solid = 0.;
    for (int j = 0; j < 5; j++) {
        float i = j;
        float size = 37. - 6.6 * i;
        float x = (p.x + 32.57 * i) * size;
        float k = floor(x);
        float3 v = h3(float2(k, 19.731 + i));
        float u = fract(x) - .5;
        float y = -.256 - .063 * i + .576 * pow(abs(p.x), .88) + .268 * sp(v.x, 3.);
        float w = .367 + .12 * v.z;
        if (v.z > .72)
            y += .171 * ss(.53, .88, abs(p.x));
        float f1 = floor(15. * (y - p.y)) * .036;
        if (abs(u) > w || p.y > y)
            continue;
        if (v.x > .68 && abs(u) > .269 + f1 && p.y > y - .1)
            continue;
        float shade = ss(.0, .89, i * .25);
        float3 c = mix(float3(.54, .157, .277), float3(.033, .032, .113), shade);
        c += float3(.28, .075, .149) * ss(-.13, .58, p.y) * (.55 + .38 * v.z);
        float side = step(.0, u + .11);
        c *= .71 + .29 * side;
        float2 q = float2((u + .52) * ((i < 2.) ? 4. : 9.), p.y * (123. - 11. * i));
        float3 bulb = h3(floor(q) + float2(k, 19. + i));
        float d = length((fract(q) - .5) * float2(1.3, 1.));
        float3 tint = mix(float3(1., .413, .243), float3(.361, .623, 1.), v.x);
        c += tint * ss(.53, .91, bulb.x) * ss(.51, .14, d) * (.54 + .46 * shade);
        if (abs(u + w - .023) < .021 || y - p.y < .0037)
            c += pink * .52;
        if (v.y > .604 && abs(u - .24) < .023)
            c += indigo * .86;
        if (v.x > .68 && abs(u) < .038 && y - p.y < .013)
            c += float3(1., .16, .12);
        col = c;
        solid = 1.;
    }
    return float4(col, solid);
}

float3 coast(Scene w, float2 p) {
    float4 data = backgroundAt(w, p);
    float3 c = mix(float3(.061, .043, .198), float3(.878, .199, .344), ss(.964, -.039, p.y));
    c += float3(.228, .104, .147) * ss(.74, .039, abs(p.x));
    float d = length(p - float2(.02, .315));
    c += float3(.837, .32, .107) * exp(-sq(d / .497));
    c += mix(float3(1., .36, .03), float3(1., .984, .716), ss(.17, .64, p.y)) * ss(.272, .265, d);
    float stratus = drift(w.f, p * float2(2.73, 11.) + float2(1.64, 4.72), float2(-.94, 0.), w.t, 6);
    float wisps = drift(w.f, p * float2(12., 67.), float2(-4.1, -.23), w.t, 5);
    float cloud = ss(.05, 1.14, stratus + .34 * wisps + .37);
    float3 top = mix(float3(.252, .076, .279), float3(.953, .335, .277), ss(.86, .29, p.y));
    c = mix(c, top, .77 * cloud);
    c += float3(.39, .135, .042) * bell(stratus - .52, .13) * ss(.9, .30, p.y);
    c += stars(p, w.a, 19., .94, .14) * .56 * ss(.38, .96, p.y);
    c += .22 * pink * bell(p.y - .162, .14);
    c = mix(c, data.rgb, data.a);
    c += pink * .29 * bell(p.y + .3, .166);
    c += pink * .76 * bell(p.y + .341, .024) * ss(.95, .31, abs(p.x));
    return c;
}

float3 art(Scene w, float2 p) {
    float3 c = 0.;
    if (p.y > -.369) {
        c = coast(w, p);
    } else {
        float t = -p.y - .369;
        float q = t + .08;
        float2 m = float2(p.x * 4.6 / q, 7. / q);
        float n = fractal(w.f, float3(m + 1.54 * polar(2. * w.a), sin(w.a)), 4, .62);
        float2 uv = float2(p.x + n * .053, -.369 + 1.54 * t + n * .236);
        c = coast(w, uv) * float3(.43, .405, .62) + float3(.032, .019, .082);
        float shimmer = ss(.14, .89, n) * bell(uv.x, .169 + .308 * t);
        c += mix(pink, float3(1., .758, .324), ss(.14, .58, t)) * shimmer * 1.25;
        c += pink * bell(p.y + .369, .011);
        float grid = abs(fract(1.37 / q) - .5);
        c += pink * bell(grid, .019) * .22;
    }
    return c;
}
