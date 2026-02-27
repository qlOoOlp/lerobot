#!/usr/bin/env bash
# Async robot client for Piper (new lerobot.async_inference)
# Uses default.yaml in this folder (RobotClientConfig schema).
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
CFG_PATH="${CFG_PATH:-$SCRIPT_DIR/default.yaml}"

if [ -f "$HOME/miniconda3/etc/profile.d/conda.sh" ]; then
    # shellcheck disable=SC1090
    source "$HOME/miniconda3/etc/profile.d/conda.sh"
    TARGET_ENV="${CONDA_ENV_NAME:-${CONDA_DEFAULT_ENV:-lerobot}}"
    conda activate "$TARGET_ENV" || true
fi

if [ "${APPLY_CAMERA_PROPS:-false}" = "true" ]; then
    "$SCRIPT_DIR/3__set_camera.sh" apply || true
fi

cd "$REPO_ROOT"
export PYTHONPATH="$REPO_ROOT/src:${PYTHONPATH:-}"

if [ ! -f "$CFG_PATH" ]; then
    echo "[ERROR] Config file not found: $CFG_PATH"
    exit 1
fi

# Legacy lerobot_piper-only fields such as action_log / obs_log / client_mode are not used in new async client.
python -m lerobot.async_inference.robot_client --config_path="$CFG_PATH" "$@"
