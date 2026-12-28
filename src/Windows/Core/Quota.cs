using System;
using System.Globalization;

namespace CodexWeekly
{
    internal sealed class Quota
    {
        public const int WeekMinutes = 7 * 24 * 60;
        public readonly double Remaining;
        public readonly DateTimeOffset Reset, Observed;
        public readonly bool Local;

        public Quota(double used, DateTimeOffset reset, DateTimeOffset observed, bool local)
        {
            Remaining = Clamp(100.0 - used);
            Reset = reset;
            Observed = observed;
            Local = local;
        }

        private static double Clamp(double value)
        {
            return Math.Max(0, Math.Min(100, value));
        }
        public double TargetAt(DateTimeOffset now)
        {
            return Clamp(100.0 * (Reset - now).TotalMinutes / WeekMinutes);
        }
        public bool Current(DateTimeOffset now)
        {
            return Reset > now && Observed <= now.AddMinutes(2) &&
                   Reset - Observed <= TimeSpan.FromMinutes(WeekMinutes + 2);
        }
        public static string Percent(double value)
        {
            return Math.Round(value, 1, MidpointRounding.AwayFromZero).ToString("0.#", CultureInfo.InvariantCulture);
        }
        public static string Countdown(TimeSpan delta)
        {
            if (delta <= TimeSpan.Zero)
                return "等待更新";
            var left = TimeSpan.FromSeconds(Math.Ceiling(delta.TotalSeconds));
            return (left.Days > 0 ? left.Days + "天 " : "") +
                   left.ToString(@"hh\:mm\:ss", CultureInfo.InvariantCulture);
        }
    }
}
