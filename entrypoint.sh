#!/bin/bash
set -Eeuo pipefail

: "${MODE:?Set MODE (copy, sync, etc.)}"
: "${SOURCE:?Set SOURCE}"
: "${TARGET:?Set TARGET}"
: "${CRON:=* * * * *}"
OPTIONS="${OPTIONS:-}"
TZ="${TZ:-UTC}"
export TZ

# croniter is installed in the image. Validate the expression before doing
# anything, then compute the next due minute using the requested timezone.
python3 - "$CRON" <<'PY'
import sys
try:
    from croniter import croniter
    from datetime import datetime
    croniter(sys.argv[1], datetime.now())
except Exception as exc:
    print(f"Invalid CRON expression {sys.argv[1]!r}: {exc}", file=sys.stderr)
    raise SystemExit(1)
PY

echo "Schedule: $CRON"
echo "Timezone: $TZ"
echo "Mode: $MODE"
echo "Source: $SOURCE"
echo "Target: $TARGET"
echo "Waiting for scheduled execution..."

# The official rclone/rclone image installs the binary in /usr/local/bin.
RCLONE_BIN="$(command -v rclone || true)"
if [ -z "$RCLONE_BIN" ] || [ ! -x "$RCLONE_BIN" ]; then
    echo "ERROR: rclone executable was not found in PATH." >&2
    exit 1
fi
echo "Rclone binary: $RCLONE_BIN"

# Split OPTIONS into argv safely (no eval); configuration must be trusted.
read -r -a RCLONE_OPTIONS <<< "$OPTIONS"

while true; do
    # croniter evaluates a five-field cron schedule and returns the next
    # matching minute. Re-check frequently so container startup doesn't
    # require exact second alignment.
    NOW_EPOCH="$(date +%s)"
    DUE_EPOCH="$(python3 - "$CRON" "$NOW_EPOCH" <<'PY'
import sys
from datetime import datetime
from croniter import croniter
now = datetime.fromtimestamp(int(sys.argv[2]))
next_run = croniter(sys.argv[1], now).get_prev(datetime) if False else None
# Include the current minute when it matches; otherwise get the next one.
it = croniter(sys.argv[1], now.replace(second=0, microsecond=0))
prev = it.get_prev(datetime)
if prev.timestamp() == now.replace(second=0, microsecond=0).timestamp():
    due = prev
else:
    due = it.get_next(datetime)
print(int(due.timestamp()))
PY
)"
    CURRENT_MINUTE="$((NOW_EPOCH / 60))"
    DUE_MINUTE="$((DUE_EPOCH / 60))"

    if [ "$DUE_MINUTE" -eq "$CURRENT_MINUTE" ] && [ "${LAST_RUN_MINUTE:-}" != "$CURRENT_MINUTE" ]; then
        LAST_RUN_MINUTE="$CURRENT_MINUTE"
        echo "========================================"
        echo "[$(date '+%Y-%m-%d %H:%M:%S %Z')] Starting rclone"
        echo "========================================"

        set +e
        "$RCLONE_BIN" "$MODE" "$SOURCE" "$TARGET" "${RCLONE_OPTIONS[@]}"
        STATUS=$?
        set -e

        echo "[$(date '+%Y-%m-%d %H:%M:%S %Z')] Rclone exited with code $STATUS"
    fi

    sleep 5
done
