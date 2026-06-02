# HandBrake Watcher

A thin Docker image on top of [jlesage/handbrake](https://github.com/jlesage/docker-handbrake) that watches multiple workflow folders and selects the HandBrake preset from each folder name—no per-folder environment variables.

Licensed under the [MIT License](LICENSE).

## How it works

1. Mount a single parent directory at `/watches`.
2. Create one subfolder per workflow. The folder name encodes the HandBrake preset (`Category/Name`).
3. At container startup, each subfolder is linked to `/watch`, `/watch2`, … and the matching preset is applied automatically.

Example:

| Host folder | HandBrake preset |
|-------------|------------------|
| `watches/Custom__H265QSV4K/` | `Custom/H265QSV4K` |
| `watches/General__Fast1080p30/` | `General/Fast1080p30` |

Because `/` cannot appear in directory names, the default delimiter `__` is converted to `/`. Set `WATCH_PRESET_DELIMITER` to use another character (e.g. `-` for `Custom-H265QSV4K`).

Converted files are written under `/output/<folder-name>/` by default.

## Quick start

```bash
mkdir -p config watches output storage trash

# Example workflow folders (create presets in the GUI first, then restart)
mkdir -p watches/General__Very_Fast_1080p30

docker compose -f docker-compose.example.yml up -d --build
```

Open the HandBrake GUI at [http://localhost:5800](http://localhost:5800) to create or edit presets. Presets are stored in `./config/ghb/presets.json`.

Drop a video into a workflow folder; progress appears in `docker logs handbrake-watcher`.

## Volumes

| Container path | Purpose |
|----------------|---------|
| `/watches` | Parent directory; each **subfolder** is one workflow |
| `/config` | HandBrake settings, presets, conversion logs |
| `/output` | Encoded output (per-workflow subfolders) |
| `/storage` | Optional read-only source library |
| `/trash` | Optional trash for removed sources |

**Important:** Do not mount `/watch` directly. Only mount `/watches`; the image creates `/watch`, `/watch2`, … as symlinks at startup.

## Environment variables

| Variable | Default | Description |
|----------|---------|-------------|
| `WATCH_ROOT` | `/watches` | Parent directory to scan for workflow subfolders |
| `WATCH_PRESET_DELIMITER` | `__` | Character(s) in folder names replaced by `/` for preset paths |
| `WATCH_MAX_FOLDERS` | `20` | Maximum number of workflow subfolders |
| `WATCH_VALIDATE_PRESETS` | `1` | Fail startup if a mapped preset is missing from `presets.json` |

All [jlesage `AUTOMATED_CONVERSION_*` variables](https://github.com/jlesage/docker-handbrake#automatic-video-conversion) still apply globally (format, keep source, stable time, etc.).

## Adding a workflow

1. Create the preset in the GUI (`Category/Name`).
2. Create a subfolder under `watches/` with the encoded name (e.g. `Custom__MyPreset`).
3. **Restart the container** so startup mapping picks up the new folder.

## Build

```bash
docker build -t handbrake-watcher:local .
```

For production, pin the base image tag in the `Dockerfile` instead of `:latest`.

## Publish to GitHub

```bash
git init   # skip if already initialized
git add .
git commit -m "Initial commit: multi-watch HandBrake wrapper image"
gh repo create handbrake-watcher --public --source=. --push
```

Or create an empty repository on GitHub, then:

```bash
git remote add origin git@github.com:YOUR_USER/handbrake-watcher.git
git push -u origin main
```

## Troubleshooting

- **Startup fails with missing preset:** Create the preset in the GUI or fix the folder name to match an existing preset, then restart.
- **No conversions:** Ensure at least one subfolder exists under `watches/` and files are stable for `AUTOMATED_CONVERSION_SOURCE_STABLE_TIME` seconds (default 5).
- **Invalid preset errors:** Do not wrap preset values in quotes in compose files (see [jlesage#288](https://github.com/jlesage/docker-handbrake/issues/288)).

Logs: `docker logs handbrake-watcher`  
Full conversion log: `./config/log/hb/conversion.log`
