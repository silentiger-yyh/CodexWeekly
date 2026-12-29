#define SECOND_CHANNEL 1
#define HAS_TRAIL

#define HUE_A float3(.49, 1., .96)
#define HUE_B float3(.26, .56, 1.)
#define EDGE float3(.40, .69, .96)
#define GLASS 1.25

float sea(Scene w, float2 p) {
    float a = w.a;
    return .059 * sin(p.x * 4.25 + a * 2. + p.y * 1.5) + .037 * cos(p.y * 6.4 - p.x * 3.4 + a * 3.) +
           .019 * sin(p.x * 9. + p.y * 9. - a * 4.) +
           .011 * fractal(w.f, float3(p * 9. + polar(a), sin(a) + .32), 3);
}

float focusWater(Scene w, float2 p, float z) {
    float2 b = p;
    float a = w.a;
    b += .14 * float2(cos(b.y * 5. + a * 2. + b.x * .7), sin(b.x * 6. + a + b.y * .3));
    b *= float2(3.7, 4.2);
    b += .47 * sampleNoise(w.f, float3(b * 1.9 + polar(-a) * .64, z)).xy;
    float2 no = sampleNoise(w.f, float3(b + .51 * polar(a), z)).xy;
    return bell(no.x, .082) + .6 * bell(no.y, .12) + .28 * bell(no.x, .29);
}

float3 art(Scene w, float2 p) {
    float d = length(p), a = w.a;
    float3 c = mix(float3(.020, .053, .115), float3(.095, .25, .37), .4 + .45 * p.y);
    float s = ss(.32, .97, d);
    float hi = ss(.15, 1., -p.x + p.y * .38);
    float3 tint = mix(float3(.23, .40, 1.), float3(.21, 1., .94), .6 - .5 * p.x);
    float l = fractal(w.f, float3(p * float2(6., 1.3) + polar(a) * .4, 2. + sin(a)), 4);
    c += tint * (.023 + .14 * hi + .083 * l) * s;
    c += tint * bell(d - .793 - .08 * l, .055) * .09;
    float2 spec = turn(p, .51);
    c += float3(.34, .72, .94) * (.21 * bell(spec.y - .62, .035) + .29 * bell(spec.y - .68, .096)) *
         bell(spec.x, .41) * (.87 + .25 * l);
    c += tint * .043 * focusWater(w, p, -.42) * s;
    float dx = sqrt(1. - p.x * p.x);
    // Meniscus height follows the live quota, with a small tilt toward the pointer.
    if (w.amount <= 0.)
        return c;
    float fill = saturate(w.amount);
    float level = mix(-1.08, 1.08, fill) + .27449359 * fill * (1. - fill);
    level +=
        w.hover * (.085 * p.x * w.pointer.x + .027 * w.pointer.y) + .028 * sin(a * 2.) + .042 * sp(abs(p.x), 6.);
    float front = level - .134 * dx + sea(w, float2(p.x, dx));
    float back = level + .134 * dx + sea(w, float2(p.x, -dx));
    float below = front - p.y;
    if (p.y < max(back, front) + .127) {
        float2 uv = p + float2(p.x * .16, p.y * .28) * d * d;
        float h = pos(below);
        float f = focusWater(w, uv, float(2.9 + d * .47));
        float g = focusWater(w, uv * 1.38 + float2(1, 2), -1.);
        float yt = .5 + .5 * cos(7. * uv.x + 2. * a + l * 1.4);
        float3 base = mix(float3(.005, .035, .13), float3(.0, .26, .51), ss(.52, -.13, h));
        base += tint * (.11 * exp(-1. * h) + .14 * yt + .16 * f) * (.47 + .70 * ss(.2, .86, d));
        base += tint * float3(.77, 1., 1.32) * (.18 * f + .28 * g + .23) * ss(.42, .95, d);
        base += tint * bell(d - .792, .063) * (.57 + .36 * f);
        base += paper * bell(d - .805, .010) * (.19 + .19 * f);
        base += float3(.08, .23, .22) * ss(.52, .93, d);
        base += tint * (.52 + .27 * f) * exp(-39. * abs(below));
        float3 surface = base;
        float k = dx;
        float scene = -.3;
        bool isHit = false;
        if (below < .03) {
            for (int i = 0; i <= 15; i++) {
                float posZ = dx * (1. - i * 2. / 15.);
                float hit = level - .134 * posZ + sea(w, float2(p.x, posZ)) - p.y;
                if (hit >= 0.) {
                    k = posZ + 2. * dx / 15. * hit / max(.0001, hit - scene);
                    if (i > 0) {
                        float lo = posZ, hi = posZ + 2. * dx / 15.;
                        for (int s = 0; s < 4; s++) {
                            float err = level - .134 * k + sea(w, float2(p.x, k)) - p.y;
                            if (err > 0.)
                                lo = k;
                            else
                                hi = k;
                            k = .5 * (lo + hi);
                        }
                    }
                    isHit = true;
                    break;
                }
                scene = hit;
            }
            if (isHit) {
                float2 q = float2(p.x, k);
                float y0 = sea(w, q);
                float2 gn = (float2(sea(w, q + float2(.003, 0)), sea(w, q + float2(0, .003))) - y0) / .003;
                float3 n = normalize(float3(-gn.x, 1., -gn.y));
                float3 bounce = reflect(normalize(float3(.11 * p.x, -.134, -1.)), n);
                float mirror = sp(1. - abs(dot(n, normalize(float3(0., .134, 1.)))), 4.);
                float ca = focusWater(w, q * float2(1., .73) + gn * .18, 1.);
                float light = ss(.12, .8, .46 + bounce.x * .93 - .34 * p.x);
                surface = mix(float3(.02, .16, .32), tint * .68, light) + mix(.14, .25, mirror) * ca * HUE_A;
                surface += float3(.58, .82, 1.) * sp(cos((bounce.y * .73 - .24) * 6.3 + bounce.x * 2.6), 25.) * .85;
                surface += paper * bell(gn.y, .044) * .63;
                surface += tint * ss(.4, .88, abs(k)) * .24;
                surface *= .82;
            }
        }
        float edge = isHit ? 1. : 0.;
        c = mix(c, surface, edge);
        c = mix(c, base, ss(-.003, .004, below));
        c += tint * .63 * bell(below, .027);
        c += paper * .86 * bell(below, .0075);
        c += tint * .41 * bell(below - .025, .006);
        c += paper * (.3 + .38 * hi) * bell(back - p.y, .006);
        if (below > .01) {
            for (int i = 0; i < 4; i++) {
                float j = float(i);
                float2 g = (p + float2(.029 * cos(a * (j + 1.) + i + p.y * 7.), 0.)) * (3.3 + 1.12 * j) + 1.34 * j;
                g.y -= w.t * (3. + j);
                float2 id = floor(g);
                id.y -= floor(id.y / (3. + j)) * (3. + j);
                float3 u = h3(id + .07 * j);
                float2 v = fract(g) - .5 - (u.xy - .5) * .66;
                float radius = .018 + .092 * sp(u.x, 3.);
                float2 t = v / radius;
                float m = length(t);
                float glow = .24 * bell(m, 1.) - .36 * bell(m, .58) + .62 * bell(m - 1., .15) +
                             1.4 * bell(length(t - float2(-.4, .55)), .27);
                base = HUE_A * glow;
                c += base * (.8 - .13 * j) * ss(.29, .88, u.z) * ss(.01, .08, below);
            }
        }
    }
    return c;
}

float3 flight(Scene w, float2 p, float3 c, float r, float theta) {
    if (r < .877 || r > 1.21)
        return c;
    float3 glow = 0.;
    for (int k = 0; k < 2; k++) {
        float head = pi * .5 - .497 - 2. * w.a + float(k) * pi;
        float d = tailAngle(theta, head);
        if (d > 2.13)
            continue;
        float3 body = k == 0 ? float3(.039, .591, 1.) : float3(.542, .252, 1.);
        float3 hi = k == 0 ? float3(.327, 1., 1.) : float3(.89, .682, 1.);
        float radius = .991;
        float fade = ss(2.12, .02, d);
        float3 u = arcLight(r, d, radius, 2.094, .0208, body, hi, 1.17);
        float2 dp = turn(p, -head) - float2(radius, 0.);
        u += accent(dp * float2(1., .73), hi, .934, .026);
        u += body * (.27 * bell(r - .952, .011) + .13 * bell(r - .936, .027)) * ss(-.088, .016, d) * fade;
        u += hi * bell(r - .968, .0024) * .52 * ss(-.024, .0, d) * fade;
        glow += u;
    }
    return c + glow * ss(.881, .924, r) * ss(1.201, 1.14, r) * .89;
}
