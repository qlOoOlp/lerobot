#!/usr/bin/env bash
# Piper training wrapper for new lerobot (uses lerobot-train entrypoint).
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

MODE="${MODE:-resume}"

if [ "$MODE" = "resume" ]; then
    CONFIG_PATH="${CONFIG_PATH:-}"
    if [ -z "$CONFIG_PATH" ]; then
        echo "[ERROR] Set CONFIG_PATH to a previous training config/checkpoint path for resume mode."
        echo "Example: CONFIG_PATH=/path/to/checkpoints/last/pretrained_model ./pipier/7__train.sh"
        exit 1
    fi

    python -m lerobot.scripts.lerobot_train \
        --resume=true \
        --config_path="$CONFIG_PATH" \
        "$@"
    exit 0
fi

# Fresh training example (override via env vars or CLI args)
python -m lerobot.scripts.lerobot_train \
    --policy.device="${POLICY_DEVICE:-cuda}" \
    --policy.type="${POLICY_TYPE:-smolvla}" \
    --policy.repo_id="${POLICY_REPO_ID:-your-hf-user/piper_policy}" \
    --policy.push_to_hub="${PUSH_TO_HUB:-false}" \
    --dataset.repo_id="${DATASET_REPO_ID:-your-hf-user/piper_dataset}" \
    --dataset.video_backend="${VIDEO_BACKEND:-pyav}" \
    --batch_size="${BATCH_SIZE:-64}" \
    --steps="${STEPS:-200000}" \
    --eval_freq="${EVAL_FREQ:-0}" \
    --save_freq="${SAVE_FREQ:-5000}" \
    --output_dir="${OUTPUT_DIR:-outputs/train/piper_training}" \
    --job_name="${JOB_NAME:-piper_training}" \
    --wandb.enable="${WANDB_ENABLE:-false}" \
    --resume=false \
    "$@"
