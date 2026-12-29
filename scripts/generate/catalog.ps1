# Use only built-in Windows PowerShell 5.1 features.
param([Parameter(Mandatory=$true)][string]$CatalogPath,
      [Parameter(Mandatory=$true)][string]$OutputPath)
$ErrorActionPreference = 'Stop'
$catalog = [IO.File]::ReadAllText($CatalogPath) | ConvertFrom-Json
$root = Split-Path -Parent $CatalogPath
$ids = @{}
$titles = @{}
$default = $null
$groups = @()
foreach ($section in $catalog.sections) {
    if (!$section.title -or !$section.themes.Count) { throw 'Empty theme section.' }
    $lines = @()
    foreach ($theme in $section.themes) {
        $id = $theme.id
        if ($id -cnotmatch '^[A-Z][A-Za-z0-9]*\z' -or $ids.ContainsKey($id) -or
            !$theme.title -or $titles.ContainsKey($theme.title)) {
            throw "Invalid or duplicate theme ID/title for $id"
        }
        $ids[$id] = $true
        $titles[$theme.title] = $true
        foreach ($ext in 'swift', 'cs', 'inc') {
            $source = Join-Path $root "$id/$id.$ext"
            if (![IO.File]::Exists($source)) { throw "Missing $source" }
        }
        if ($id -ceq $catalog.defaultID) {
            $default = "Sections[$($groups.Count)].Themes[$($lines.Count)]"
        }
        $title = ConvertTo-Json -Compress -InputObject ([string]$theme.title)
        $lines += '                {0}Face.Define("{0}", {1})' -f $id, $title
    }
    $label = ConvertTo-Json -Compress -InputObject ([string]$section.title)
    $groups += "            new OrbThemes.Section($label,`n$($lines -join ",`n"))"
}
if (!$default) { throw "Unknown defaultID $($catalog.defaultID)" }
$source = @"
// Generated from themes/catalog.json. Do not edit.
namespace CodexWeekly
{
    internal static class ThemeCatalog
    {
        internal static readonly OrbThemes.Section[] Sections = {
$($groups -join ",`n")
        };
        internal static readonly OrbTheme Fallback = $default;
    }
}
"@
[IO.File]::WriteAllText($OutputPath, $source + "`n", [Text.UTF8Encoding]::new($false))
