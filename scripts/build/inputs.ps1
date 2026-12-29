# Source paths are relative to the repository, even in a Windows-built zip.
# Restrict packaging to source types so no local config or build outputs slip in.
function Get-WeeklySources([string]$Root, [string[]]$Folders, [string[]]$Extensions) {
    $prefix = [IO.Path]::GetFullPath($Root).TrimEnd('\', '/') + [IO.Path]::DirectorySeparatorChar
    foreach ($folder in $Folders) {
        Get-ChildItem -LiteralPath (Join-Path $prefix $folder) -File -Recurse |
            Where-Object { $_.Extension -in $Extensions } |
            Sort-Object FullName |
            ForEach-Object { $_.FullName.Substring($prefix.Length).Replace('\', '/') }
    }
}

function Get-WeeklyPackageFiles([string]$Root) {
    'README.md', 'CONTRIBUTING.md', 'AGENTS.md', 'start.command', 'start.cmd', 'build.ps1', 'publish.ps1',
    '.editorconfig', '.clang-format', '.swift-format', '.gitignore', '.gitattributes', 'assets/previews/themes.png',
    'assets/icon/CodexWeekly.png', '.github/workflows/desktop.yml'
    Get-WeeklySources $Root @('assets/previews/ThemeIcons') @('.png')
    Get-WeeklySources $Root @('src', 'themes', 'tests', 'scripts', 'docs') @(
        '.inc', '.metal', '.hlsl', '.cs', '.xaml', '.manifest', '.swift', '.cpp', '.hpp', '.h', '.plist',
        '.json', '.ps1', '.sh', '.py', '.md'
    )
}
