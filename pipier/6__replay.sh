#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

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
    HF_USER="$(hf auth whoami 2>/dev/null | head -n 1 || true)"
fi
HF_USER="${HF_USER:-your_hf_username}"
DATASET_REPO_ID="${DATASET_REPO_ID:-${HF_USER}/piper_pick_yellow_car}"

python -m lerobot.scripts.lerobot_replay \
    --robot.type=piper_follower \
    --robot.port="${FOLLOWER_PORT:-can_follower}" \
    --robot.id="${FOLLOWER_ID:-black}" \
    --dataset.repo_id="$DATASET_REPO_ID" \
    --dataset.episode="${EPISODE:-0}" \
    "$@"
