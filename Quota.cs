using System;
using System.Collections.Generic;
using System.Globalization;
using System.Web.Script.Serialization;
using Map = System.Collections.Generic.Dictionary<string, object>;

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

        private static double Clamp(double value) { return Math.Max(0, Math.Min(100, value)); }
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
            return Math.Round(value, 1, MidpointRounding.AwayFromZero)
                .ToString("0.#", CultureInfo.InvariantCulture);
        }
        public static string Countdown(TimeSpan delta)
        {
            if (delta.TotalMinutes < 1) return "不到 1 分钟";
            if (delta.TotalDays >= 1) return delta.Days + " 天 " + delta.Hours + " 小时";
            if (delta.TotalHours >= 1) return delta.Hours + " 小时 " + delta.Minutes + " 分";
            return delta.Minutes + " 分钟";
        }
    }

    internal static class Json
    {
        public static Map Parse(string json)
        {
            if (String.IsNullOrWhiteSpace(json) || json.Length > 1048576 ||
                json.Contains("\"__type\"")) return null;
            try
            {
                return new JavaScriptSerializer { RecursionLimit = 24 }
                    .DeserializeObject(json) as Map;
            }
            catch (ArgumentException) { return null; }
            catch (InvalidOperationException) { return null; }
            catch (FormatException) { return null; }
            catch (OverflowException) { return null; }
        }
        public static object Get(Map map, string name)
        {
            object value;
            return map != null && map.TryGetValue(name, out value) ? value : null;
        }
        public static Map Child(Map map, string name) { return Get(map, name) as Map; }
        private static bool Number(Map map, string name, out double number)
        {
            var value = Get(map, name);
            number = 0;
            if (!(value is int || value is long || value is decimal || value is double))
                return false;
            number = Convert.ToDouble(value, CultureInfo.InvariantCulture);
            return !Double.IsNaN(number) && !Double.IsInfinity(number);
        }

        // Codex can put the week in either slot. Never substitute the five-hour window.
        private static Quota ReadBucket(Map bucket, DateTimeOffset observed, bool local)
        {
            if (bucket == null) return null;
            object id = Get(bucket, local ? "limit_id" : "limitId");
            if (id != null && !Object.Equals(id, "codex")) return null;
            foreach (string name in new[] { "primary", "secondary" })
            {
                Map w = Child(bucket, name);
                double duration, used, unix;
                if (!Number(w, local ? "window_minutes" : "windowDurationMins", out duration) ||
                    duration != Quota.WeekMinutes ||
                    !Number(w, local ? "used_percent" : "usedPercent", out used) ||
                    !Number(w, local ? "resets_at" : "resetsAt", out unix) ||
                    unix < 1 || unix > 253402300799L) continue;
                var q = new Quota(used, DateTimeOffset.FromUnixTimeSeconds((long)unix), observed, local);
                if (q.Current(observed)) return q;
            }
            return null;
        }

        public static Quota FromApi(Map result, DateTimeOffset now)
        {
            var buckets = Child(result, "rateLimitsByLimitId");
            var bucket = Child(buckets, "codex") ?? Child(result, "rateLimits");
            return ReadBucket(bucket, now, false);
        }

        public static Quota FromEvent(string line, DateTimeOffset now)
        {
            var root = Parse(line);
            var payload = Child(root, "payload");
            DateTimeOffset when;
            if (!Object.Equals(Get(root, "type"), "event_msg") ||
                !Object.Equals(Get(payload, "type"), "token_count") ||
                !DateTimeOffset.TryParse(Get(root, "timestamp") as string, CultureInfo.InvariantCulture,
                    DateTimeStyles.AssumeUniversal | DateTimeStyles.AdjustToUniversal, out when)) return null;
            Quota q = ReadBucket(Child(payload, "rate_limits"), when, true);
            return q != null && q.Current(now) ? q : null;
        }
    }
}
