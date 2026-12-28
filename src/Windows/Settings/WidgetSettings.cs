using System;
using System.Drawing;
using System.Globalization;
using System.IO;

namespace CodexWeekly
{
    // Keep the eight existing window.txt fields (including older short records).
    internal sealed class WidgetSettings
    {
        readonly string settingsPath;
        internal WidgetMode Mode;
        internal OrbTheme Theme = OrbThemes.Default;
        internal int OrbSizePercent = OrbSize.Standard;
        internal bool Pinned = true, AutoHide = true, BallMotion = true;
        internal double Left, Top;
        internal DockSide Dock;

        internal WidgetSettings(string path)
        {
            settingsPath = path;
        }

        internal void Load()
        {
            try
            {
                if (!File.Exists(settingsPath))
                    return;
                var parts = File.ReadAllLines(settingsPath);
                double x, y;
                if (parts.Length < 4 ||
                    !Double.TryParse(parts[0], NumberStyles.Float, CultureInfo.InvariantCulture, out x) ||
                    !Double.TryParse(parts[1], NumberStyles.Float, CultureInfo.InvariantCulture, out y) ||
                    !(Math.Abs(x) < 100000 && Math.Abs(y) < 100000))
                    return;
                Left = x;
                Top = y;
                Pinned = parts[2] == "1";
                // Old setting 1 (the retired single-line window) now opens the card.
                Mode = parts[3] == "2" ? WidgetMode.Ball : WidgetMode.Card;
                AutoHide = parts.Length < 5 || parts[4] == "1";
                BallMotion = parts.Length < 7 || parts[6] == "1";
                Theme = OrbThemes.Restore(parts.Length >= 8 ? parts[7] : null);
                int percent;
                OrbSizePercent = parts.Length >= 9 && Int32.TryParse(parts[8], NumberStyles.Integer,
                                                                     CultureInfo.InvariantCulture, out percent)
                                     ? OrbSize.Clamp(percent)
                                     : OrbSize.Standard;
                DockSide stored;
                if (AutoHide && parts.Length >= 6 && Enum.TryParse(parts[5], out stored) &&
                    Enum.IsDefined(typeof(DockSide), stored))
                    Dock = stored;
            }
            catch (IOException)
            {
            }
            catch (UnauthorizedAccessException)
            {
            }
        }
        internal void Save(Rectangle p, double scale)
        {
            try
            {
                Directory.CreateDirectory(Path.GetDirectoryName(settingsPath));
                File.WriteAllLines(settingsPath,
                                   new[] { (p.Left / scale).ToString("R", CultureInfo.InvariantCulture),
                                           (p.Top / scale).ToString("R", CultureInfo.InvariantCulture),
                                           Pinned ? "1" : "0", ((int)Mode).ToString(CultureInfo.InvariantCulture),
                                           AutoHide ? "1" : "0", Dock.ToString(), BallMotion ? "1" : "0", Theme.Id,
                                           OrbSizePercent.ToString(CultureInfo.InvariantCulture) });
            }
            catch (IOException)
            {
            }
            catch (UnauthorizedAccessException)
            {
            }
        }
    }
}
