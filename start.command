#!/bin/sh
set -eu
cd "$(dirname "$0")"
exec /bin/sh scripts/build/start.sh "$@"
