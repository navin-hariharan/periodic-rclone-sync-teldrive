#!/bin/bash
set -Eeuo pipefail

: "${MODE:?Set MODE (copy, sync, etc.)}"
: "${SOURCE:?Set SOURCE}"
: "${TARGET:?Set TARGET}"
: "${CRON:=0 5 * * 0}"
OPTIONS="${OPTIONS:-}"
TZ="${TZ:-Asia/Kolkata}"
export TZ

# Validate the cron expression in the configured timezone.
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

# The Teldrive installer places its fork at /usr/bin/rclone.
# /usr/local/bin/rclone in the base image is stock Rclone; do not use it.
RCLONE_BIN="/usr/bin/rclone"
if [ ! -x "$RCLONE_BIN" ]; then
    echo "ERROR: Teldrive-enabled Rclone was not found at $RCLONE_BIN." >&2
    exit 1
fi
if ! "$RCLONE_BIN" help backend teldrive >/dev/null 2>&1; then
    echo "ERROR: $RCLONE_BIN does not contain the Teldrive backend." >&2
    exit 1
fi

echo "Rclone binary: $RCLONE_BIN"
"$RCLONE_BIN" version | head -n 1
echo "Teldrive backend: available"

# Split OPTIONS into argv without eval. Use space-separated flags.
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

    # Wait for the next cron occurrence. Startup never triggers an early run.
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
    # Recalculate after completion; missed slots are skipped, jobs never overlap.
done
