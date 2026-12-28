#!/bin/sh
# Format only the named files. Run from the repository root.
set -eu
mode=${1:-}
case "$mode" in
    --check|--write) shift ;;
    *) echo "Expected --check or --write and one or more source paths" >&2; exit 2 ;;
esac
[ "$#" -gt 0 ] || { echo "Supply at least one source path" >&2; exit 2; }
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
result=0
for source in "$@"; do
    case "$source" in
        *.swift) xcrun swift-format format --configuration .swift-format "$source" > "$tmp/formatted" ;;
        *.cpp|*.hpp|*.h|*.cs) xcrun clang-format -style=file "$source" > "$tmp/formatted" ;;
        *) echo "Unsupported file $source" >&2; exit 2 ;;
    esac
    if ! cmp -s "$source" "$tmp/formatted"; then
        if [ "$mode" = --write ]; then
            cat "$tmp/formatted" > "$source"
        else
            echo "Needs formatting $source" >&2
            result=1
        fi
    fi
done
exit "$result"
