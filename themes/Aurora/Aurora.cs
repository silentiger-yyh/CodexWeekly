using System;

namespace CodexWeekly
{
    internal sealed class AuroraFace : OrbitFace
    {
        const int Mint = 0x40ffdb, Azure = 0x1aa1ff, Violet = 0x9e5cff;
        internal static OrbTheme Define(string id, string title)
        {
            return new OrbTheme(id, title, Mint, Azure, Violet, side => new AuroraFace(side));
        }

        AuroraFace(int side) : base(side, 39.5)
        {
            BuildDisc(36.5, 0xffffff, Azure,
                      (x, y, r) => Grad(0x060a1f, 0x0a1733, 0x173352, (r - 8) / 28.5));
        }

        int Ribbon(int pixel, double r, int angle, int direction)
        {
            double d = Math.Abs(r - 26 - direction * (3 * SinAt(3 * angle) + 2 * CosAt(2 * angle)));
            if (d > 3) return pixel;
            double light = direction * CosAt(angle);
            double opacity = (.12 + .24 * Sat(1.75 - d) + .65 * Coverage(.4 - d)) * (.1 + .9 * Math.Abs(light));
            return Blend(pixel, light >= 0 ? Mint : Violet, opacity);
        }

        protected override void Animate(OrbMotion motion, double amount)
        {
            double t = motion.Phase % 1584;
            int first = (int)(t * Turn / 12), second = (int)(t * Turn / 16), glow = (int)(t * Turn / 8);
            foreach (var p in interior)
            {
                double r = p.Radius, k = CosAt(p.Angle - glow);
                double distance = Sq(r) + 841 - 58 * r * Math.Abs(k);
                double fade = Sat((r - 15) / 7);
                int c = Mix(dial[p.Index], k >= 0 ? Mint : Violet,
                            (int)(92 * fade * Sat(1 - distance / (k > 0 ? 441 : 576))));
                c = Ribbon(c, r, p.Angle + first, 1);
                Pixels[p.Index] = Ribbon(c, r, p.Angle - second, -1);
            }

            // Both tails use one phase, exactly half a turn apart.
            double head = Tau * t / 4;
            int angle = (int)Math.Round(head * Turn / Tau);
            foreach (var p in orbit)
            {
                int a = (angle - p.Angle) & (Turn - 1);
                bool opposite = a >= Turn / 2;
                if (opposite) a -= Turn / 2;
                double tail = 1 - a * Tau / Turn / 1.35;
                if (tail <= 0) continue;
                double cut = Coverage(.62 - Math.Abs(p.Radius - 39.5));
                Tint(p.Index, opposite ? Violet : Mint, (int)(cut * tail * 256));
            }
            for (int j = 0; j < 8; j++)
                Light(39.5 + 2.5 * Math.Sin(j * 7.2), j * 2.4 - t * Tau / 8,
                      .75 + .35 * Math.Sin(j), j % 2 == 0 ? Mint : Azure, 0, 0);
            double flare = 3.8 - .9 * Math.Cos(t * Pi);
            Light(39.5, head, 1.35, Mint, 5, flare);
            Light(39.5, head + Pi, 1.35, Violet, 5, flare);
        }
    }
}
