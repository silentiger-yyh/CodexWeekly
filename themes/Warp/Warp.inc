#define HAS_TRAIL

#define HUE_A float3(.79, .90, 1.)
#define HUE_B float3(.22, .59, 1.)
#define EDGE float3(.62, .76, .95)
#define GLASS .52
#define REFRACT .0

float3 starspeed(Scene w, float2 p, float t, float scale, float v, int count) {
    float angle = atan2(p.x, p.y) / tau + .5;
    float r = length(p);
    float3 c = 0.;
    for (int i = 0; i < count; i++) {
        float n = float(i);
        float layer = scale * (1. + n * .7);
        float run = fract(t * (v + float(i)) + .23 * i);
        float x = angle * layer + 7. * i;
        float idx = floor(x);
        float3 k = h3(float2(idx + 3., n + 4.2));
        float delta = fract(run + k.x);
        float rad = .295 + .06 * delta + .91 * delta * delta;
        float sz = (.029 + .037 * k.y) * scale / 98.;
        float streak = .065 + delta * delta * .52 * k.z;
        float trail = ss(rad + .004, rad, r) * ss(rad - streak, rad, r);
        float stroke = (fract(x) - .20 - .59 * k.y) / sz;
        float val = exp(-stroke * stroke) + .088 * exp(-sq(stroke * .21));
        c += mix(float3(.188, .46, 1.), float3(.953, .947, 1.), pow(k.z, 6.)) * val * trail * (.36 + .67 * k.z) *
             ss(.08, .37, delta) * ss(.98, .82, delta) * ss(.17, .82, k.x);
    }
    return c;
}

float3 art(Scene w, float2 p) {
    float r = length(p);
    float2 i = p / max(.0001, r);
    float a = w.a;
    float2 q = turn(p, -.398 + .046 * sin(a));
    float2 j = turn(i, .68 * exp(-r * 4.) - .13 * cos(a) * exp(-r * 2.));
    float whirl = fractal(w.f, float3(j * 4., r * 1. + .38 * sin(a)), 6, .7);
    float cloud = fractal(w.f, float3(j * (7. + r) + .14 * whirl, 3. * r - .51 * sin(a) + 4.), 6, .64);
    float3 hue = mix(float3(.167, .465, 1.), float3(.452, .289, .922), .46 + .35 * sin(i.y * 3.2 + whirl));
    float3 c = hue * sp(.48 + .19 * whirl + .14 * cloud, 2.6) * .77 + float3(.017, .033, .075);
    float disk = .342 + .010 * cos(2. * a);
    c += hue * bell(r - disk, .14) * .34;
    c += starspeed(w, p, w.t, 83., 4., 5) * .65;
    float d = sqrt(sq(q.x) + sq(q.y * 1.04));

    float curve = abs(q.y) - sqrt(pos(disk * disk - q.x * q.x)) * .98;
    float lens = pow(pow(abs(q.y), 4.) + pow(abs(q.x), 4.), .25);
    float far = ss(.0, .40, r - disk);
    float wid = .028 + .02 * far;
    float s = sqrt(sq(q.y) + .041 * sq(q.x));
    float e = abs(q.y) - .148 * pow(abs(q.x), .78);
    float b = abs(q.y) - sqrt(pos(disk * disk - q.x * q.x));
    float h = .5 * (b + e + sqrt(sq(b - e) + .014)) - .025;
    if (q.y < 0.)
        h = mix(h, -q.y - .108 * abs(q.x), ss(.09, .50, abs(q.x)));
    float t = 6. * atan2(q.y, q.x);
    float glow = 1.1 - .70 * i.x;
    float2 z = turn(i, .23 * h);
    float u = fractal(w.f, float3(z * float2(5., 3.) + polar(a) * .83, h * 41.), 4, .59);
    float v1 = valueNoise(w.f, float3(z * 4. + polar(-2. * a) * 1.7, h * 144. + .9 * u));
    float wave = max(.02, .74 + .29 * u + .31 * v1);
    float beam = bell(h, .021) * .87 + bell(h - .021, .054) * .44 + bell(h, .12) * .27;
    c += glow * mix(hue, float3(.38, .69, 1.), .67) * beam * wave * 1.41;
    c += float3(.64, .84, 1.) * bell(h, .008) * wave * glow;
    float3 deep = float3(.012, .017, .038) + float3(.015, .015, .035) * ss(.16, .37, r);
    c = mix(deep, c, ss(disk - .003, disk + .002, r));
    c += hue * (.5 * bell(r - disk, .032) + .8 * bell(r - disk, .008)) * glow;
    c += float3(.74, .84, .94) * bell(r - disk, .004) * .56;
    float flow = q.y + .042 + .185 * bell(q.x, .324);
    float phi = -w.a * 3. + q.x * 6.;
    float turbulence = fractal(w.f, float3(flow * 76., q.x * 8. + 2. * sin(phi), cos(phi)), 4, .59);
    float material = pos(.61 + .34 * turbulence);
    c += float3(.12, .33, .73) * bell(flow, .096) * material * glow;
    c += float3(.49, .73, 1.) * bell(flow, .026) * material * glow;
    c += paper * bell(flow - .006, .004) * material * glow;
    float2 flare = q - float2(-disk * 1.22, .081);
    c += float3(.62, .78, 1.) * bell(length(flare * float2(.48, 1.)), .093) * (.62 + .31 * sin(a * 2.));
    return c;
}

float3 flight(Scene w, float2 p, float3 c, float r, float theta) {
    if (r < .361 || r > 1.263)
        return c;
    float3 lg = 0.;
    float a = theta / tau + .5;
    for (int j = 0; j < 3; j++) {
        float k = float(j);
        float count = 9. + 8. * k;
        float g = a * count + 4.17 * k;
        float id = floor(g);
        float3 h = h3(float2(id - floor(id / count) * count, k + .831));
        float age = fract(w.t * (4. + k) + h.y);
        float rise = age * age;
        float dist = .37 + 1.112 * rise;
        float phi = (fract(g) - .143 - .70 * h.x) * tau / count;
        float scale = 1. - .253 * k;
        float d = dist - r;
        float D = dist * (.223 + .365 * age);
        float life = ss(.12, .48, age) * ss(1.248, .887 + .182 * h.z, dist);
        float side = sin(phi) * r;
        float width = .003 + .009 * scale * rise;
        float longitudinal = d / sqrt(1. + sq(age));
        float silhouette = ss(-.019, .008, d) * ss(D, .0, d) * ss(.123, .261, r - .32);
        float3 blue = mix(float3(.072, .412, 1.), float3(.079, .771, 1.), h.z);
        float3 tailTint = mix(blue, float3(.52, .29, 1.), ss(.72, .97, h.x));
        float3 headTint = mix(tailTint, paper, .74);
        float spread = width * ss(D * 1.49, .0, d);
        float edge = bell(side, max(.0022, spread));
        float3 strand = tailTint * (edge + .39 * bell(side, .029) + .172 * bell(side, .05));
        strand += paper * .714 * bell(side, .0037) * ss(D * .55, .0, d);
        float2 spot = float2(side, longitudinal * .56);
        float3 head = accent(spot, headTint, .83, width * 1.14);
        float3 ghost = tailTint * .335 * bell(side - .013, .0021) * ss(D, .03, d) * ss(.0, .1, d);
        lg += (strand * silhouette + head + ghost) * life * scale * (.265 + .731 * h.y);
    }
    float protect = .126 + .874 * ss(.034, .068, abs(r - .827));
    return c + lg * protect * ss(.38, .571, r) * ss(1.219, 1.142, r) * .838;
}
