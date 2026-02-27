#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

if [ -f "$HOME/miniconda3/etc/profile.d/conda.sh" ]; then
    # Optional: same behavior as old scripts if env exists
    # shellcheck disable=SC1090
    source "$HOME/miniconda3/etc/profile.d/conda.sh"
    TARGET_ENV="${CONDA_ENV_NAME:-${CONDA_DEFAULT_ENV:-lerobot}}"
    conda activate "$TARGET_ENV" || true
fi

cd "$REPO_ROOT"
export PYTHONPATH="$REPO_ROOT/src:${PYTHONPATH:-}"

python -m lerobot.scripts.lerobot_find_cameras "${CAMERA_TYPE:-opencv}" --record-time-s="${RECORD_TIME_S:-3}" --output-dir="${OUTPUT_DIR:-outputs/captured_images}"

OUT_DIR="${OUTPUT_DIR:-outputs/captured_images}"
if command -v nautilus >/dev/null 2>&1; then
    nautilus "$OUT_DIR" >/dev/null 2>&1 &
elif command -v xdg-open >/dev/null 2>&1; then
    xdg-open "$OUT_DIR" >/dev/null 2>&1 || true
fi
