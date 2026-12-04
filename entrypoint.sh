#!/bin/bash
set -Eeuo pipefail

: "${MODE:?Set MODE (copy, sync, etc.)}"
: "${SOURCE:?Set SOURCE}"
: "${TARGET:?Set TARGET}"
: "${CRON:=* * * * *}"
OPTIONS="${OPTIONS:-}"
TZ="${TZ:-UTC}"
export TZ

python3 - "$CRON" <<'PY'
import sys
from datetime import datetime
from croniter import croniter
try:
    croniter(sys.argv[1], datetime.now().astimezone())
except Exception as exc:
    print(f"Invalid CRON expression {sys.argv[1]!r}: {exc}", file=sys.stderr)
    raise SystemExit(1)
PY

echo "Schedule: $CRON"
echo "Timezone: $TZ"
echo "Mode: $MODE"
echo "Source: $SOURCE"
echo "Target: $TARGET"

RCLONE_BIN="$(command -v rclone || true)"
if [ -z "$RCLONE_BIN" ] || [ ! -x "$RCLONE_BIN" ]; then
    echo "ERROR: rclone executable was not found in PATH." >&2
    exit 1
fi
if ! "$RCLONE_BIN" help backend teldrive >/dev/null 2>&1; then
    echo "ERROR: This Rclone binary does not include the Teldrive backend." >&2
    echo "Rebuild the image using the Teldrive-enabled Rclone installer." >&2
    exit 1
fi
echo "Rclone binary: $RCLONE_BIN"
"$RCLONE_BIN" version | head -n 1
echo "Teldrive backend: available"

read -r -a RCLONE_OPTIONS <<< "$OPTIONS"

get_next_run() {
    python3 - "$CRON" <<'PY'
import sys
from datetime import datetime
from croniter import croniter
now = datetime.now().astimezone()
next_run = croniter(sys.argv[1], now).get_next(datetime)
print(int(next_run.timestamp()))
print(next_run.strftime("%Y-%m-%d %H:%M:%S %Z"))
PY
}

while true; do
    NEXT_RUN_DATA="$(get_next_run)"
    NEXT_RUN_EPOCH="$(printf '%s\n' "$NEXT_RUN_DATA" | sed -n '1p')"
    NEXT_RUN_DISPLAY="$(printf '%s\n' "$NEXT_RUN_DATA" | sed -n '2p')"
    echo "Next execution: $NEXT_RUN_DISPLAY (Timezone: $TZ)"

    while [ "$(date +%s)" -lt "$NEXT_RUN_EPOCH" ]; do
        sleep 1
    done

    echo "========================================"
    echo "[$(date '+%Y-%m-%d %H:%M:%S %Z')] Starting rclone"
    echo "========================================"

    set +e
    "$RCLONE_BIN" "$MODE" "$SOURCE" "$TARGET" "${RCLONE_OPTIONS[@]}"
    STATUS=$?
    set -e

    echo "[$(date '+%Y-%m-%d %H:%M:%S %Z')] Rclone exited with code $STATUS"
    # Calculate from completion time: missed slots are skipped, never overlapped.
done
