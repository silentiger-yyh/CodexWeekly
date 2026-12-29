// Primitives for highlights, tapered arcs and particles. The theme controls the trajectory.

inline float tailAngle(float theta, float head) {
    return fract((theta - head + .40) / tau) * tau - .40;
}

inline float3 accent(float2 dp, float3 tint, float intensity, float radius) {
    float q = length(dp) / radius;
    return (paper * 1.14 * bell(q, .715) +
            tint * (.96 * bell(q, 1.27) + .54 * bell(q, 2.36) + .192 * bell(q, 4.61))) *
           intensity;
}

inline float3 starBloom(float2 dp, float3 tint, float size, float tilt) {
    float2 xy = turn(dp, tilt) / size;
    float d = length(xy);
    float core = bell(d, .611);
    float diffraction = bell(xy.x, .081) * bell(xy.y, 2.84) + bell(xy.y, .083) * bell(xy.x, 2.47);
    return tint * (.19 * bell(d, 3.64) + .46 * bell(d, 1.49)) +
           (tint * .46 + paper * .54) * (.87 * diffraction + core);
}

inline float3 arcLight(float r, float delta, float radius, float lengthRad, float width, float3 tone, float3 hot,
                       float softness) {
    float x = delta * radius;
    float along = saturate(delta / lengthRad);
    float env = (1. - along) * (1. - along * .37);
    float d = r - radius;
    float body = width * mix(.096, 1., pow(1. - along, .8));
    float front = ss(-width * 1.92, .0, x);
    float antialias = ss(body + .0031, body * .53, abs(d));
    float3 tint = mix(tone, hot, sq(env));
    float3 c = tint * antialias * sp(env, .84) * front;
    c += tone * softness * (.42 * bell(d, 2.15 * width) + .27 * bell(d, .061) + .115 * bell(d, .122)) * env *
         ss(-.067, .014, x);
    c += paper * .5 * bell(d - .0022, width * .31) * sq(env) * front;
    return c;
}

inline float3 streamDust(Scene w, float angle, float radius, float tail, float seed, float3 tone, float spread,
                         float power) {
    if (angle < -.04 || angle > tail || abs(radius) > .214)
        return 0.;
    float3 val = 0.;
    for (int k = 0; k < 3; k++) {
        float cell = 14. + 7. * k;
        float shift = w.t * float(24 + 9 * k);
        float b = angle * cell - shift;
        float id = floor(b);
        float cycle = float(24 + 9 * k);
        float3 v = h3(float2(id - floor(id / cycle) * cycle, seed + float(k) * .713));
        float phase = saturate(angle / tail);
        float2 uv = float2((fract(b) - .5 - .58 * (v.x - .5)) / cell, radius);
        uv.y -= (v.y - .25) * spread * pow(phase, .63) + .009 * sin(w.a * 2. + v.x * 12. + phase * 7.);
        float sz = .003 + .008 * sq(v.z);
        float spot = bell(length(uv * float2(.74, 1.)), sz);
        float m = ss(.86, .02, phase) * ss(.0, .14, phase) * ss(.136, .95, v.y);
        val += mix(tone, paper, v.z * .61) * m * (spot + .25 * bell(length(uv), .016));
    }
    return val * power;
}
