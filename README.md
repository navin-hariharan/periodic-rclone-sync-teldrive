# Rclone Cron Docker

A Docker-based scheduled runner for Rclone with the Teldrive-enabled Rclone build.

## Features

- Full five-field cron expressions, including wildcards, lists, ranges, and step values.
- Timezone-aware scheduling through `TZ`.
- Defaults to running every Sunday at 5:00 AM.
- Prints the next scheduled execution time at startup and after every run.
- Waits for the next cron occurrence; it does not execute immediately on container startup.
- Installs and verifies the Teldrive-enabled Rclone backend during image build and container startup.
- Streams Rclone output to container logs.
- Supports persistent Rclone configuration through a mounted volume.

## Quick start

Place your Teldrive Rclone configuration in `./config/rclone.conf` and mount the local source directory at the path used by `SOURCE`.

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
      CRON: "0 5 * * 0"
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

The image installs the Teldrive-enabled Rclone build and verifies it with `/usr/bin/rclone help backend teldrive`. The build fails if the backend is unavailable.

## Environment variables

| Variable | Required | Description | Example |
|---|---:|---|---|
| `MODE` | Yes | Rclone operation, such as `copy` or `sync` | `copy` |
| `SOURCE` | Yes | Source path or remote | `/media_drive` |
| `TARGET` | Yes | Destination path or remote | `teldrive:test-data` |
| `OPTIONS` | No | Additional Rclone flags, space-separated | `--transfers 4 --checkers 8` |
| `CRON` | No | Standard five-field cron expression; defaults to Sundays at 5:00 AM | `0 5 * * 0` |
| `TZ` | No | IANA timezone used for the schedule | `Asia/Kolkata` |

## Schedule examples

| Schedule | Meaning |
|---|---|
| `0 5 * * 0` | Every Sunday at 5:00 AM (default) |
| `* * * * *` | Every minute |
| `*/5 * * * *` | Every 5 minutes |
| `*/30 * * * *` | Every 30 minutes |
| `0 * * * *` | At the start of every hour |
| `0 2 * * *` | Every day at 2:00 AM |
| `0 4 * * 0` | Sundays at 4:00 AM |
| `0 1 * * 1-5` | Weekdays at 1:00 AM |
| `0 0 1 * *` | First day of every month at midnight |
| `30 8 1,15 * *` | 8:30 AM on the 1st and 15th of each month |

The next execution log uses the timezone specified by `TZ`. The container host must have a correct system clock.

## Teldrive configuration

Standard upstream Rclone does not include the Teldrive backend. This image installs the Teldrive-enabled build. Configure the remote in the mounted `rclone.conf` file using the configuration format required by your Teldrive server version. Never commit API keys or credentials.

## `copy` versus `sync`

- `copy` copies new and changed files without deleting destination-only files.
- `sync` makes the destination match the source and can delete files from the destination.

Use `sync` only when destination deletions are intended. Test against a temporary destination first.

## Troubleshooting

```bash
docker compose logs -f rclone-cron
docker compose ps
```

- If the Teldrive backend check fails, rebuild the image and check that the installer can download the custom build.
- If the schedule does not run, check the printed next execution time, `TZ`, and the host system clock.
- Ensure the remote name in `rclone.conf` matches the target prefix (for example, `teldrive:`).
- Verify source mounts and credentials.

## Security notes

- Never commit `rclone.conf`, API keys, access tokens, passwords, or other credentials.
- Prefer read-only mounts when possible.
- `sync` can delete files from the destination.
- `OPTIONS` is split into command-line arguments; use trusted values only.

## License

See [LICENSE](LICENSE).

Credit: **navin_hariharan**.
