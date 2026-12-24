#!/bin/bash
# Modified for ScribWave. See NOTICE.
set -euo pipefail
cd "$(dirname "$0")/.."
app="$(bash scripts/build-app.sh "${1:-debug}" | tail -1)"
open "$app"
