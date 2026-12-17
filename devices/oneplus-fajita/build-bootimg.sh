#!/usr/bin/env bash
# Codebyr OS Mobile — fabrique boot.img pour OnePlus 6T (fajita, SDM845 mainline).
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
exec bash "$HERE/../oneplus-enchilada/build-bootimg.sh" --device oneplus-fajita "$@"
