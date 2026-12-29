#define HUE_A float3(1., .856, .549)
#define HUE_B float3(1., .448, .185)
#define EDGE float3(.804, .515, .355)
#define GLASS .75
#define BAKE
#define LABEL .65
UNIFORM float3 fire = float3(1., .412, .111);

float4 back(Noise f, float2 p) {
    float3 c = mix(float3(.033, .086, .147), float3(.367, .189, .210), ss(.59, -.45, p.y));
    c += nebula(f, p + .12, .6, float3(.099, .103, .15));
    c += stars(p, 1., 23., 1.08, .19) * .52;
    float n = fractal(f, p * float2(3., 9.), 6, .61);
    c += float3(.148, .132, .117) * n * .54;
    for (int i = 0; i < 4; i++) {
        float k = i;
        float h = -.225 - .066 * k + .29 * abs(p.x) + .071 * fractal(f, float2(p.x * 4.7, 26.36 + k), 7, .52) +
                  .034 * cos(11. * p.x + 3. * k);
        if (p.y < h) {
            c = mix(float3(.212, .144, .181), float3(.017, .048, .084), k / 3.);
            c += float3(.126, .079, .092) * ss(.25, .0, h - p.y);
        }
    }
    float y = -.425 - .033 * cos(6. * p.x) + .092 * abs(p.x);
    if (p.y < y) {
        float2 q = p * float2(71., 121.);
        float2 id = floor(q);
        float3 v = h3(id + .067);
        float2 s = fract(q) - .5;
        float lit = ss(.53, .97, v.x) * ss(.57, .07, y - p.y) * (.51 + .42 * fractal(f, p * 17., 4));
        c += fire * lit * bell(length(s), .41) * (.91 + .43 * sin(id.x));
        c += fire * lit * .28;
        c += fire * .16 * bell(p.y + .483, .073);
    }
    return float4(c, 1.);
}

float3 paperLight(Scene w, float2 p, float seed, float fade, float blur, float3 bg) {
    float y = p.y;
    float w0 = .604 + .117 * y + .055 * sin(3.7 * y + 1.43);
    float x = abs(p.x) / w0;
    float wrinkle = fractal(w.f, p * float2(18., 5.) + .61 * seed, 4, .62);
    float sd = box(float2(p.x * float(1. / w0), p.y), float2(.815, .79)) - .175;
    float rim = -.86 - .127 * sqrt(pos(1. - x * x));
    float d = max(sd, rim - y);
    float side = 1. - .41 * sq(x);
    float root = length((p - float2(.0, -.68)) * float2(1.13, .77));
    float flame = bell(root, .56);
    float flutter = .88 + .092 * sin(w.a * 6. + seed) + .056 * sin(w.a * 11. + seed);
    float panel = .039 * sin(10. * p.x) + .039 * cos(p.x * 25.);
    float3 silk = mix(float3(.86, .132, .061), float3(1.15, .663, .108), ss(.54, -.58, y));
    silk *= (.63 + .33 * side + .15 * wrinkle + panel) * flutter;
    silk += float3(1., .71, .48) * flame * flutter;
    silk += float3(.82, .51, .22) * bell(rim - y, .066) * .91;
    silk += float3(.94, .51, .18) * .26 * bell(sd, .027);
    float3 c = mix(bg, silk, ss(blur, -blur, d) * fade);
    float base = length((p - float2(0., -.78)) * float2(1., 3.6));
    c += float3(.89, .433, .077) * bell(base, .56) * .49 * fade;
    c += fire * (.25 * bell(root, 1.7) + .095 * bell(root, 2.8)) * fade * flutter;
    return c;
}

float3 art(Scene w, float2 p) {
    float3 c;
    float horizon = -.51;
    if (p.y > horizon)
        c = backgroundAt(w, p).rgb;
    else {
        float h = horizon - p.y;
        float n = fractal(w.f, float3(p * float2(9., 222.) + .84 * polar(3. * w.a), sin(2. * w.a)), 3);
        float x = p.x + .041 * n;
        c = backgroundAt(w, float2(x, horizon + h * .63 + .04 * n)).rgb * .61;
        c += float3(.008, .027, .049);
        float ref = bell(x + .45, .16) + .49 * bell(x - .37, .14) + .36 * bell(x + .08, .066);
        c += fire * ss(.117, .89, n) * ref * .92;
    }
    for (int j = 0; j < 3; j++) {
        float2 q = p + float2(.65, -.26) * j;
        float u = ss(-.46, -.29, p.y);
        float3 v = motes(q, w.t, float2(1., 3. + j), 9. - 1.412 * j, .006 + .006 * j, .68, .148);
        c += float3(1., .606, .251) * v.x * u * ss(.87, .22, p.y) * 1.17;
    }
    for (int i = 0; i < 16; i++) {
        float j = i + .62;
        float3 v = h3(float2(j, 2.41));
        float phase = fract(.471 * j + w.t * (1. + floor(v.z * 1.1)));
        float2 center =
            float2(((i & 1) != 0 ? 1. : -1.) * (.079 + .72 * v.x) + .084 * sin(w.a + 13. * j) + .036 * sin(w.a * 2. + j),
                   -.47 + 1.72 * phase);
        float sz = .035 + .046 * v.y + .061 * phase;
        float2 q = turn(p - center, .086 * sin(2. * w.a + j * 5.) - .058 * cos(j)) / sz;
        if (length(q) > 4.2)
            continue;
        float fade = ss(.0, .183, phase) * ss(1., .80, phase) * (.47 + .5 * v.y);
        c = paperLight(w, q, 12. * j, fade, .041 + .21 * v.x, c);
    }
    float a = w.a;
    float2 lead = turn(p - float2(-.418 + .044 * cos(a), .446 + .079 * sin(a)), .184 + .094 * sin(a)) / .156;
    if (length(lead) < 4.42)
        c = paperLight(w, lead, 2.13, .968, .026, c);
    float2 near = turn(p - float2(.621 + .045 * cos(a), -.211 + .163 * cos(a + .4)), -.19 + .063 * sin(a)) / .131;
    if (length(near) < 4.42)
        c = paperLight(w, near, 7.647, .98, .029, c);
    return c;
}
