using System;
using System.Collections.ObjectModel;
using System.Linq;

namespace CodexWeekly
{
    // Definitions are immutable. The renderer (and all of its caches) belongs
    // only to the active orb. Never infer a saved ID from a translated title.
    internal sealed class OrbTheme
    {
        internal readonly string Id, Title;
        internal readonly int Start, Middle, End;
        internal readonly Func<int, OrbFace> Create;
        internal readonly bool LiquidDial;

        internal OrbTheme(string id, string title, int start, int middle, int end,
                          Func<int, OrbFace> create, bool liquidDial = false)
        {
            Id = id;
            Title = title;
            Start = start;
            Middle = middle;
            End = end;
            Create = create;
            LiquidDial = liquidDial;
        }
    }

    internal static class OrbThemes
    {
        internal sealed class Section
        {
            internal readonly string Title;
            internal readonly ReadOnlyCollection<OrbTheme> Themes;

            internal Section(string title, params OrbTheme[] themes)
            {
                Title = title;
                Themes = Array.AsReadOnly(themes);
            }
        }

        internal static readonly ReadOnlyCollection<Section> Sections = Array.AsReadOnly(new[] {
            new Section("星海流光",
                NeonFace.Definition,
                AuroraFace.Definition,
                SolarFace.Definition,
                SaturnFace.Definition,
                WarpFace.Definition),
            new Section("山川暮色",
                SakuraFace.Definition,
                AlpineFace.Definition,
                DunesFace.Definition,
                LanternFace.Definition,
                SunsetFace.Definition),
            new Section("自然律动",
                RainFace.Definition,
                KoiFace.Definition,
                ButterflyFace.Definition,
                FrostFace.Definition,
                EmberFace.Definition),
            new Section("频率脉冲",
                SonarFace.Definition,
                VinylFace.Definition,
                PulseFace.Definition,
                MatrixFace.Definition,
                StormFace.Definition)
        });

        internal static readonly ReadOnlyCollection<OrbTheme> All =
            Sections.SelectMany(section => section.Themes).ToList().AsReadOnly();

        internal static readonly OrbTheme Default = NeonFace.Definition;

        internal static OrbTheme Restore(string id)
        {
            foreach (var theme in All)
                if (String.Equals(id, theme.Id, StringComparison.OrdinalIgnoreCase)) return theme;
            return Default;
        }
    }
}
