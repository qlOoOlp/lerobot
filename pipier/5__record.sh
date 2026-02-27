#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

if [ -f "$HOME/miniconda3/etc/profile.d/conda.sh" ]; then
    # shellcheck disable=SC1090
    source "$HOME/miniconda3/etc/profile.d/conda.sh"
    conda activate "${CONDA_ENV_NAME:-lerobot}" || true
fi

cd "$REPO_ROOT"
export PYTHONPATH="$REPO_ROOT/src:${PYTHONPATH:-}"

HF_USER="${HF_USER:-}"
if [ -z "$HF_USER" ] && command -v hf >/dev/null 2>&1; then
    HF_USER="$(hf auth whoami 2>/dev/null | head -n 1 || true)"
fi
HF_USER="${HF_USER:-your_hf_username}"

echo "HF_USER=$HF_USER"

CAMERAS_CONFIG="${CAMERAS_CONFIG:-{ top: {type: opencv, index_or_path: '/dev/video6', width: 640, height: 480, fps: 30}, hand: {type: opencv, index_or_path: '/dev/video0', width: 640, height: 480, fps: 30}}}"
DATASET_REPO_ID="${DATASET_REPO_ID:-${HF_USER}/piper_dataset}"

python -m lerobot.scripts.lerobot_record \
    --robot.type=piper_follower \
    --robot.port="${FOLLOWER_PORT:-can_follower}" \
    --robot.cameras="$CAMERAS_CONFIG" \
    --robot.id="${FOLLOWER_ID:-piper_wego}" \
    --teleop.type=piper_leader \
    --teleop.port="${LEADER_PORT:-can_leader}" \
    --teleop.id="${LEADER_ID:-blue}" \
    --display_data="${DISPLAY_DATA:-true}" \
    --dataset.repo_id="$DATASET_REPO_ID" \
    --dataset.num_episodes="${NUM_EPISODES:-50}" \
    --dataset.single_task="${SINGLE_TASK:-Pick the car and put in the box}" \
    --resume="${RESUME_RECORDING:-true}" \
    "$@"
