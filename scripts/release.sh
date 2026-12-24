#!/bin/bash
# Modified for ScribWave. See NOTICE.
set -euo pipefail
exec python3 "$(dirname "$0")/release.py" "$@"
