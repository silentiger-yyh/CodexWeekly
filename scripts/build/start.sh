#!/bin/sh
# The Windows Git shell and the macOS system shell use the same entry point.
set -eu
cd "$(dirname "$0")/../.."
platform=$(uname -s)
case "$platform" in
  Darwin) os=macOS ;;
  MINGW*|MSYS*|CYGWIN*|Windows_NT) os=Windows ;;
  *) printf 'Unsupported system: %s. Use Windows or macOS.\n' "$platform" >&2; exit 2 ;;
esac
run=yes
tests=no
universal=no
force=no
package=no
dest="$PWD/bin"
while [ "$#" -gt 0 ]; do
    case "$1" in
        --platform) printf '%s\n' "$os"; exit 0 ;;
        --build) run=no ;;
        --test) tests=yes; run=no ;;
        --universal) universal=yes ;;
        --force) force=yes ;;
        --package) package=yes; run=no ;;
        --output) shift; dest="$1" ;;
        --run) run=yes ;;
        *) printf 'Unknown option: %s\n' "$1" >&2; exit 2 ;;
    esac
    shift
done

if [ "$os" = Windows ]; then
    set -- -OutputDirectory "$(cygpath -aw "$dest")"
    if [ "$tests" = yes ]; then set -- "$@" -Test; fi
    if [ "$package" = yes ]; then set -- "$@" -Package; fi
    if [ "$force" = yes ]; then set -- "$@" -Force; fi
    if [ "$run" = yes ]; then set -- "$@" -Run; fi
    exec powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File "$(cygpath -aw ./build.ps1)" "$@"
fi

if ! /usr/bin/xcode-select -p >/dev/null 2>&1 || ! /usr/bin/xcrun --find swiftc >/dev/null 2>&1; then
    echo 'Install the Apple Command Line Tools with xcode-select --install, then run this command again.' >&2
    exit 1
fi
if [ "$(/usr/bin/sw_vers -productVersion | cut -d. -f1)" -lt 13 ]; then
    echo 'CodexWeekly needs macOS 13 or later.' >&2
    exit 1
fi
mkdir -p "$dest" obj
dest=$(cd "$dest" && pwd -P)
app="$dest/CodexWeekly.app"
arch=$(uname -m)
if [ "$universal" = yes ]; then arch='arm64 x86_64'; fi
tmp=$(mktemp -d "$PWD/obj/weekly.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
renderer=src/macOS/Rendering
icon=assets/icon/CodexWeekly.png
set -- src/macOS/*/*.swift themes/*/*.swift tests/macOS/*.swift
key=$({ printf '%s\n' "$arch"; /usr/bin/xcrun swiftc --version; /usr/bin/shasum -a 256 "$@" "$renderer"/*.h "$renderer"/*.hpp "$renderer"/*.cpp "$renderer"/*.metal themes/*/*.inc \
    src/macOS/App/MacInfo.plist "$icon" scripts/build/AppIcon.swift scripts/build/StopRunningApp.swift \
    themes/catalog.json scripts/generate/catalog.swift scripts/build/materials.sh scripts/build/start.sh start.command; } | /usr/bin/shasum -a 256)
if [ "$force" = yes ] || [ ! -x "$app/Contents/MacOS/CodexWeekly" ] ||
   [ "$(cat "$app/Contents/Resources/build-key" 2>/dev/null || :)" != "$key" ] ||
   ! /usr/bin/codesign --verify "$app" 2>/dev/null; then
    stage="$tmp/CodexWeekly.app"
    mkdir -p "$stage/Contents/MacOS" "$stage/Contents/Resources"
    /usr/bin/xcrun swift scripts/generate/catalog.swift themes/catalog.json "$tmp/ThemeCatalog.swift"
    set -- "$@" "$tmp/ThemeCatalog.swift"
    cp src/macOS/App/MacInfo.plist "$stage/Contents/Info.plist"
    /usr/bin/plutil -lint "$stage/Contents/Info.plist"
    /usr/bin/xcrun swift scripts/build/AppIcon.swift "$icon" "$tmp/AppIcon.iconset"
    /usr/bin/iconutil -c icns "$tmp/AppIcon.iconset" -o "$stage/Contents/Resources/AppIcon.icns"
    for cpu in $arch; do
        /usr/bin/xcrun clang++ -std=c++17 -O3 -target "$cpu-apple-macosx13.0" \
            -c "$renderer/OrbRenderer.cpp" -o "$tmp/$cpu.o"
        /usr/bin/xcrun swiftc -parse-as-library -swift-version 5 -O -whole-module-optimization \
            -target "$cpu-apple-macosx13.0" -import-objc-header "$renderer/OrbRenderer.h" "$@" "$tmp/$cpu.o" -lc++ -o "$tmp/$cpu"
    done
    bin="$stage/Contents/MacOS/CodexWeekly"
    if [ "$universal" = yes ]; then
        /usr/bin/xcrun lipo -create "$tmp/arm64" "$tmp/x86_64" -output "$bin"
    else
        mv "$tmp/$arch" "$bin"
    fi
    sh scripts/build/materials.sh "$stage/Contents/Resources/Materials"
    # Render the menu icons once, using the same registry as the app.
    "$bin" --build-theme-icons "$stage/Contents/Resources/ThemeIcons"
    printf '%s\n' "$key" > "$stage/Contents/Resources/build-key"
    /usr/bin/codesign --force --sign - "$stage"
    /usr/bin/codesign --verify --strict "$stage"
else
    bin="$app/Contents/MacOS/CodexWeekly"
    echo "Up to date: $app"
fi
if [ "$tests" = yes ]; then
    # No account, real CLI or user data needed on the build runner.
    cat > "$tmp/codex" <<'CLI'
#!/bin/sh
set -eu
IFS= read -r init
case "$init" in *'"method":"initialize"'*) ;; *) exit 1 ;; esac
echo '{"id":1,"result":{}}'
IFS= read -r ready
case "$ready" in *'"method":"initialized"'*) ;; *) exit 1 ;; esac
IFS= read -r query
case "$query" in *'"method":"account/rateLimits/read"'*) ;; *) exit 1 ;; esac
printf '{"id":2,"result":{"rateLimits":{"secondary":{"windowDurationMins":10080,"usedPercent":59,"resetsAt":%s}}}}\n' "$(( $(date +%s) + 3600 ))"
CLI
    chmod +x "$tmp/codex"
    CODEX_CLI="$tmp/codex" CODEX_HOME="$tmp" WEEKLY_MOCK_CLI=1 WEEKLY_FIXTURES="$PWD/tests/Fixtures" "$bin" --self-test
fi
# Finish signing and any requested checks before disturbing a running installation.
if [ -d "$tmp/CodexWeekly.app" ]; then
    reopen=no
    if [ -e "$app" ]; then
        if [ ! -f "$app/Contents/Resources/build-key" ]; then
            echo "Refusing to overwrite a different app at $app" >&2
            exit 1
        fi
        reopen=$(/usr/bin/xcrun swift scripts/build/StopRunningApp.swift "$app")
        if ! mv "$app" "$tmp/previous.app"; then
            if [ "$reopen" = yes ]; then /usr/bin/open -g "$app"; fi
            exit 1
        fi
    fi
    if ! mv "$stage" "$app"; then
        if [ -d "$tmp/previous.app" ]; then mv "$tmp/previous.app" "$app"; fi
        if [ "$reopen" = yes ]; then /usr/bin/open -g "$app"; fi
        exit 1
    fi
    if [ "$reopen" = yes ] && [ "$run" = no ]; then /usr/bin/open -g "$app"; fi
    echo "Built $app ($arch)"
fi
if [ "$package" = yes ]; then
    /usr/bin/ditto -c -k --keepParent "$app" "$dest/CodexWeekly-macOS.zip"
fi
if [ "$run" = yes ]; then /usr/bin/open "$app"; fi
