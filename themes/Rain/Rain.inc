#define HUE_A float3(.782, .944, .667)
#define HUE_B float3(.162, .808, .697)
#define EDGE float3(.508, .777, .713)
#define GLASS .68
#define BAKE

float4 leaf(Noise f, float2 p, float seed) {
    float2 d = p;
    float k = atan2(p.y, p.x);
    float n = fractal(f, p * 9. + seed, 5, .64);
    float r = length(p);
    float margin = .946 + .055 * sin(5. * k) + .012 * sin(14. * k) + .016 * n;
    float notch = ss(.216, .013, abs(k)) * .78;
    float m = margin - r - notch;
    if (m < -.03)
        return 0.;
    float l = k * 3.819719 + .041 * n;
    float veins = abs(fract(l) - .5);
    float vein = bell(veins, .049) * ss(.06, .43, r);
    float small = bell(abs(fract(.089 * n + 8. * l + 4.68 * r) - .5), .095);
    float bump = .33 + .082 * cos(k * 8.) + .162 * sin(k * 3. + .5) + .122 * sin(k * 6. + r) + .10 * n;
    float3 base = mix(float3(.028, .129, .061), float3(.399, .642, .171), .5 + .5 * p.y - .17 * p.x);
    base *= .69 + bump - .27 * r + .49 * vein + .066 * small;
    base += float3(.21, .28, .048) * bell(m - .024, .019);
    base += float3(.36, .418, .147) * bell(r, .14);
    for (int i = 0; i < 3; i++) {
        float j = float(i);
        float2 g = p * (3.2 + 3.1 * j) + i;
        float3 v = h3(floor(g) + seed + j * 2.5);
        float2 q = (fract(g) - .5 - .41 * (v.xy - .5)) / .21;
        float r0 = length(q);
        if (r0 < 1.1 && v.z > .64) {
            base *= 1. - .58 * bell(r0 - .7, .38);
            base += float3(.713, .816, .56) *
                    (.44 * bell(r0 - .90, .12) + 1.2 * bell(length(q - float2(-.34, .47)), .31) +
                     .54 * bell(length(q - float2(.24, -.56)), .34));
        }
    }
    return float4(base, ss(-.012, .009, m));
}

float4 back(Noise f, float2 p) {
    const float4 pads[5] = {float4(-.40, .492, .345, -.53), float4(-.801, .37, .24, .64),
                            float4(.534, .689, .21, 2.55), float4(.78, -.284, .208, 2.72),
                            float4(-.66, .242, .272, -.19)};
    float4 col = 0.;
    for (int i = 0; i < 5; i++) {
        float4 item = pads[i];
        float2 q = p - item.xy;
        if (length(q) > item.z * 1.08)
            continue;
        q.y *= 1.89;
        float4 green = leaf(f, turn(q, item.w) / item.z, float(i) * 13.);
        if (green.a > .01)
            col = green;
    }
    return col;
}

float3 pool(Scene w, float2 uv) {
    float a = w.a;
    float m = fractal(w.f, float3(uv * float2(4.62, 1.41) + .282 * polar(a), .3 * cos(a)), 5, .58);
    float3 c = mix(float3(.013, .086, .087), float3(.133, .434, .361), ss(-.94, .94, uv.y + .159 * m));
    c += float3(.251, .368, .138) * exp(-len2((uv - float2(-.55, .54)) * float2(1.78, 2.4)));
    c *= .92 + .39 * m;
    for (int i = 0; i < 3; i++) {
        float2 g = uv * (3. + 1.79 * i) + .2 * polar(w.a + float(i)) + .67 * i;
        float3 v = h3(floor(g) + 4.);
        float2 d = fract(g) - .5 - .45 * (v.xy - .5);
        float r = length(d);
        float sz = .068 + .153 * v.y;
        float blur = .074 + .047 * v.x;
        c += mix(float3(.54, .954, .835), float3(.936, .841, .416), v.x) * ss(sz + blur, sz - blur, r) *
             (.23 + .41 * bell(sz - r, .06)) * ss(.48, .96, v.z);
    }
    return c;
}

float3 art(Scene w, float2 p) {
    float2 n = 0.;
    float shine = 0., drops = 0.;
    float a = w.a;
    for (int i = 0; i < 19; i++) {
        float3 h = h3(float2(i + 2.28, 71.));
        float2 pt = h.xy * float2(1.81, 1.24) - float2(.90, .79);
        if (i == 0)
            pt = float2(-.27, -.42);
        if (i == 1)
            pt = float2(.41, -.38);
        if (i == 2)
            pt = float2(.271, .301);
        float q = fract((2. + floor(h.z * 3.)) * w.t + .27 * i + sin(float(i) * 1.85) * .5);
        float2 uv = (p - pt) * float2(1., 2.32 + .25 * pt.y);
        float d = length(uv);
        float rad = .78 * pow(q, .67);
        float s = d - rad;
        float env = ss(.0, .024, q) * sq(1. - q) * ss(.026, -.014, s);
        float wv = 71. * s - 5. * sqrt(q);
        float amp = exp(-abs(s) * 9.27) * env * (i < 3 ? 1.52 : .83);
        float ring = (.81 * sin(wv) + .187 * sin(wv * 2.1)) * amp;
        n += uv * ring / (d + .001);
        shine += amp * (bell(s + .018, .011) * 1.52 + bell(s + .094, .016) * .89 + bell(s + .18, .009) * .55);
        if (q < .194 && abs(p.x - pt.x) < .14) {
            float rise = q / .194;
            float height = .155 * 4. * rise * (1. - rise);
            float2 water = (p - pt) - float2(.026 * rise, height);
            float r = length(water * float2(1., .81));
            drops += ss(.018, .012, r) * bell(r - .009, .005) * ss(1., .72, rise);
            drops += bell(water.x, .015) * bell(water.y + height * .72, .033) * ss(.36, .18, rise);
        }
    }
    float wind = fractal(w.f, float3(p * float2(9., 49.) + .94 * polar(a), cos(2. * a)), 4);
    float2 q = p + float2(.011, .021) * wind + n * float2(.248, .465);
    float3 c = pool(w, q);
    c += float3(.064, .107, .085) * wind;
    c += float3(.45, .9, .824) * .156 * bell(p.y + .54, .37);
    c *= .95 - .48 * ss(.11, .48, n.y);
    c += float3(.378, .786, .734) * shine * .51;
    c += float3(.847, .98, .981) * (bell(n.y + .32, .084) * ss(.04, .4, length(n)) * .72 + drops);
    c += float3(.38, .848, .773) * ss(.78, 1.33, wind) * .22;
    float2 loc = p + float2(.011 * sin(a * 2. + p.y * 3.), .007 * sin(a + p.x * 5.));
    float4 pad = backgroundAt(w, loc);
    c *= 1. - .51 * backgroundAt(w, loc + float2(-.012, .038)).a;
    c += float3(.478, .57, .168) * backgroundAt(w, loc + float2(.0, .012)).a * .44;
    c = mix(c, pad.rgb, pad.a);
    c += float3(.425, .61, .611) * .19 * motes(p * float2(1., .31), w.t, float2(-3., -16.), 8., .004, .51).x;
    return c;
}
