#!/bin/sh

set -e
set -u

WATCH_ROOT="${WATCH_ROOT:-/watches}"
DELIM="${WATCH_PRESET_DELIMITER:-__}"
MAX_FOLDERS="${WATCH_MAX_FOLDERS:-20}"
ENV_FILE="/config/watch-workflows.env"
PRESETS_FILE="/config/ghb/presets.json"
VALIDATE_PRESETS="${WATCH_VALIDATE_PRESETS:-1}"

log() {
    echo "[watch-workflows] $*"
}

decode_preset() {
    name="$1"
    # shellcheck disable=SC3060
    printf '%s' "$name" | sed "s|${DELIM}|/|g"
}

emit_env_var() {
    var_name="$1"
    var_value="$2"
    # Escape single quotes for safe shell export.
    escaped=$(printf '%s' "$var_value" | sed "s/'/'\\\\''/g")
    printf "export %s='%s'\n" "$var_name" "$escaped" >> "$ENV_FILE"
}

mkdir -p "$WATCH_ROOT"
mkdir -p /config

: > "$ENV_FILE"

if [ ! -d "$WATCH_ROOT" ]; then
    log "ERROR: Watch root '$WATCH_ROOT' is not a directory."
    exit 1
fi

workflows=""
workflow_count=0

for dir in "$WATCH_ROOT"/*; do
    [ -d "$dir" ] || continue
    name=$(basename "$dir")
    case "$name" in
        .*) continue ;;
    esac
    workflows="$workflows $dir"
    workflow_count=$((workflow_count + 1))
done

if [ "$workflow_count" -eq 0 ]; then
    log "WARNING: No workflow subfolders found under '$WATCH_ROOT'."
    log "Create a subfolder named after your HandBrake preset (e.g. Custom__H265QSV4K)."
    emit_env_var AUTOMATED_CONVERSION 0
    exit 0
fi

if [ "$workflow_count" -gt "$MAX_FOLDERS" ]; then
    log "ERROR: Found $workflow_count workflow folders, but WATCH_MAX_FOLDERS is $MAX_FOLDERS."
    exit 1
fi

log "Mapping $workflow_count workflow folder(s) from '$WATCH_ROOT'..."

i=0
missing_presets=""

for dir in $(printf '%s\n' $workflows | sort); do
    name=$(basename "$dir")
    preset=$(decode_preset "$name")
    i=$((i + 1))

    if [ "$i" -eq 1 ]; then
        watch_path="/watch"
    else
        watch_path="/watch$i"
    fi

    if [ -e "$watch_path" ] && [ ! -L "$watch_path" ]; then
        log "ERROR: '$watch_path' exists and is not a symlink."
        log "Do not mount /watch directly; mount only '$WATCH_ROOT'."
        exit 1
    fi

    rm -rf "$watch_path" 2>/dev/null || true
    ln -sfn "$dir" "$watch_path"

    emit_env_var "AUTOMATED_CONVERSION_PRESET_${i}" "$preset"
    emit_env_var "AUTOMATED_CONVERSION_OUTPUT_SUBDIR_${i}" "$name"
    emit_env_var "AUTOMATED_CONVERSION_WATCH_DIR_${i}" "$watch_path"

    log "  [$i] $name -> preset '$preset' at $watch_path"

    if [ "$VALIDATE_PRESETS" = "1" ] && [ -f "$PRESETS_FILE" ]; then
        if ! /usr/bin/HandBrakeCLI --preset-import-file "$PRESETS_FILE" --preset-list 2>/dev/null \
            | grep -Fq "$preset"; then
            missing_presets="${missing_presets}
  - $name -> $preset"
        fi
    fi
done

emit_env_var AUTOMATED_CONVERSION_MAX_WATCH_FOLDERS "$i"

if [ -n "$missing_presets" ]; then
    log "ERROR: The following presets were not found in $PRESETS_FILE:"
    printf '%s\n' "$missing_presets"
    log "Create them in the HandBrake GUI (port 5800) or fix folder names, then restart."
    exit 1
fi

if [ "$VALIDATE_PRESETS" = "1" ] && [ ! -f "$PRESETS_FILE" ]; then
    log "NOTE: $PRESETS_FILE not found yet; preset validation skipped."
    log "After creating presets in the GUI, restart the container to validate."
fi

log "Watch workflow mapping complete."
