# Rclone Cron Docker

A Docker-based scheduled runner for [Rclone](https://rclone.org/). Configure an Rclone operation, source, destination, options, and schedule using environment variables.

## Features

- Full five-field cron expressions (minute, hour, day of month, month, day of week).
- Supports wildcards, lists, ranges, and step values (for example: `*/15`, `1,15,30`, `1-5`).
- Timezone-aware scheduling through `TZ`.
- Streams Rclone output to container logs.
- Persistent Rclone configuration through a mounted volume.
- Validates the cron expression at startup and exits with a clear error if invalid.

## Quick start

Place `rclone.conf` in `./config/` and mount the local source directory at the path used by `SOURCE`.

```yaml
services:
  rclone-cron:
    build: .
    container_name: rclone-cron
    restart: unless-stopped
    environment:
      MODE: "copy"
      SOURCE: "/media_drive"
      TARGET: "teldrive:test-data"
      OPTIONS: "--transfers 4 --checkers 8"
      CRON: "0 2 * * *"
      TZ: "Asia/Kolkata"
    volumes:
      - ./config:/config/rclone:ro
      - /path/to/media_drive:/media_drive:ro
```

Build and start:

```bash
docker compose up -d --build
docker compose logs -f rclone-cron
```

## Environment variables

| Variable | Required | Description | Example |
|---|---:|---|---|
| `MODE` | Yes | Rclone operation, such as `copy` or `sync` | `copy` |
| `SOURCE` | Yes | Source path or remote | `/media_drive` |
| `TARGET` | Yes | Destination path or remote | `teldrive:test-data` |
| `OPTIONS` | No | Additional Rclone flags, space-separated | `--transfers 4 --checkers 8` |
| `CRON` | No | Standard five-field cron expression | `0 2 * * *` |
| `TZ` | No | IANA timezone used for the schedule | `Asia/Kolkata` |

## Schedule examples

| Schedule | Meaning |
|---|---|
| `* * * * *` | Every minute |
| `*/5 * * * *` | Every 5 minutes |
| `*/30 * * * *` | Every 30 minutes |
| `0 * * * *` | At the start of every hour |
| `0 2 * * *` | Every day at 2:00 AM |
| `0 4 * * 0` | Sundays at 4:00 AM |
| `0 1 * * 1-5` | Weekdays at 1:00 AM |
| `0 0 1 * *` | First day of every month at midnight |
| `30 8 1,15 * *` | 8:30 AM on the 1st and 15th of each month |

Cron fields are interpreted in the timezone specified by `TZ`. The container must have the correct system clock; timezone changes do not fix an incorrect host clock.

## `copy` versus `sync`

- `copy` copies new and changed files without deleting destination-only files.
- `sync` makes the destination match the source and can delete files from the destination.

Use `sync` only when destination deletions are intended. Test against a temporary destination first.

## Logging and troubleshooting

```bash
docker compose logs -f rclone-cron
docker compose ps
```

If the schedule does not run:
1. Check startup logs for an invalid cron expression.
2. Verify `TZ` and the host's system clock.
3. Confirm the container remains running.
4. Verify source mounts and Rclone remote configuration.
5. Remember that a schedule waits until its next matching minute; it does not necessarily execute immediately at startup.

## Security notes

- Never commit `rclone.conf`, access tokens, passwords, or other credentials.
- Prefer read-only mounts when possible.
- `sync` can delete files from the destination.
- `OPTIONS` is split into command-line arguments; use trusted values only.

## License

See [LICENSE](LICENSE).

Credit: **navin_hariharan**.
