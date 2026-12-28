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

        internal OrbTheme(string id, string title, int start, int middle, int end, Func<int, OrbFace> create,
                          bool liquidDial = false)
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

        internal static readonly ReadOnlyCollection<Section> Sections = Array.AsReadOnly(ThemeCatalog.Sections);

        internal static readonly ReadOnlyCollection<OrbTheme> All =
            Sections.SelectMany(section => section.Themes).ToList().AsReadOnly();

        internal static readonly OrbTheme Default = ThemeCatalog.Fallback;

        internal static OrbTheme Restore(string id)
        {
            foreach (var theme in All)
                if (String.Equals(id, theme.Id, StringComparison.OrdinalIgnoreCase))
                    return theme;
            return Default;
        }
    }
}
