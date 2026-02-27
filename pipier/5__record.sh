#!/usr/bin/env bash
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

cd "$REPO_ROOT"
export PYTHONPATH="$REPO_ROOT/src:${PYTHONPATH:-}"

HF_USER="${HF_USER:-}"
if [ -z "$HF_USER" ] && command -v hf >/dev/null 2>&1; then
    HF_WHOAMI_RAW="$(NO_COLOR=1 hf auth whoami 2>/dev/null | head -n 1 || true)"
    HF_WHOAMI_CLEAN="$(printf '%s' "$HF_WHOAMI_RAW" \
        | sed -E 's/\x1B\[[0-9;]*[A-Za-z]//g' \
        | sed -E 's/^[[:space:]]*user:[[:space:]]*//I' \
        | xargs)"
    HF_USER="$(printf '%s' "$HF_WHOAMI_CLEAN" \
        | grep -Eo '[A-Za-z0-9][A-Za-z0-9._-]*' \
        | head -n 1 || true)"
fi
if [ -z "$HF_USER" ] && command -v huggingface-cli >/dev/null 2>&1; then
    HF_USER="$(huggingface-cli whoami 2>/dev/null | head -n 1 | xargs || true)"
fi
HF_USER="${HF_USER:-your_hf_username}"

echo "HF_USER=$HF_USER"

if [ -z "${CAMERAS_CONFIG:-}" ]; then
    if [ ! -f "$CFG_PATH" ]; then
        echo "[ERROR] Config file not found: $CFG_PATH"
        exit 1
    fi
    CAMERAS_CONFIG="$(
        python - "$CFG_PATH" <<'PY'
import json
import sys

import yaml

cfg_path = sys.argv[1]
with open(cfg_path, "r", encoding="utf-8") as f:
    cfg = yaml.safe_load(f) or {}

cameras = ((cfg.get("robot") or {}).get("cameras") or {})
if not cameras:
    raise SystemExit(f"[ERROR] No robot.cameras found in {cfg_path}")

print(json.dumps(cameras, separators=(",", ":")))
PY
    )"
fi

DATASET_REPO_ID="${DATASET_REPO_ID:-${HF_USER}/piper_dataset}"
RESUME_RECORDING="${RESUME_RECORDING:-false}"
PUSH_TO_HUB="${PUSH_TO_HUB:-true}"
DATASET_ROOT="${DATASET_ROOT:-}"

if [ -n "$DATASET_ROOT" ]; then
    DATASET_ROOT_ARGS=(--dataset.root="$DATASET_ROOT")
else
    DATASET_ROOT_ARGS=()
fi

# If resume is requested but dataset metadata doesn't exist locally, start fresh instead.
DATASET_LOCAL_BASE="${DATASET_ROOT:-$HOME/.cache/huggingface/lerobot}"
if [ "$RESUME_RECORDING" = "true" ] && [ ! -f "$DATASET_LOCAL_BASE/$DATASET_REPO_ID/meta/info.json" ]; then
    echo "[WARN] Resume requested but local dataset not found at $DATASET_LOCAL_BASE/$DATASET_REPO_ID/meta/info.json"
    echo "[WARN] Falling back to --resume=false for first-time recording."
    RESUME_RECORDING=false
fi

python -m lerobot.scripts.lerobot_record \
    --robot.type=piper_follower \
    --robot.port="${FOLLOWER_PORT:-can_follower}" \
    --robot.cameras="$CAMERAS_CONFIG" \
    --robot.id="${FOLLOWER_ID:-piper_wego}" \
    --teleop.type=piper_leader \
    --teleop.port="${LEADER_PORT:-can_leader}" \
    --teleop.id="${LEADER_ID:-blue}" \
    --teleop.require_torque="${LEADER_REQUIRE_TORQUE:-false}" \
    --teleop.auto_set_master="${LEADER_AUTO_SET_MASTER:-true}" \
    --teleop.action_source="${LEADER_ACTION_SOURCE:-control}" \
    --display_data="${DISPLAY_DATA:-true}" \
    --dataset.repo_id="$DATASET_REPO_ID" \
    --dataset.push_to_hub="$PUSH_TO_HUB" \
    --dataset.num_episodes="${NUM_EPISODES:-50}" \
    --dataset.single_task="${SINGLE_TASK:-Pick the car and put in the box}" \
    --resume="$RESUME_RECORDING" \
    "${DATASET_ROOT_ARGS[@]}" \
    "$@"
