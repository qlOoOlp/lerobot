#!/usr/bin/env bash
# Async policy server for Piper (new lerobot.async_inference)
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

server_address="${SERVER_ADDRESS:-}"
if [ -z "$server_address" ] && [ -f "$CFG_PATH" ]; then
    server_address="$(sed -n 's/^server_address:[[:space:]]*//p' "$CFG_PATH" | head -n 1)"
fi
server_address="${server_address:-127.0.0.1:8088}"

HOST="${SERVER_HOST:-${server_address%:*}}"
PORT="${SERVER_PORT:-${server_address##*:}}"
cfg_fps=""
if [ -f "$CFG_PATH" ]; then
    cfg_fps="$(sed -n 's/^fps:[[:space:]]*//p' "$CFG_PATH" | head -n 1)"
fi
FPS="${FPS:-$cfg_fps}"
FPS="${FPS:-30}"

python -m lerobot.async_inference.policy_server \
    --host="$HOST" \
    --port="$PORT" \
    --fps="$FPS" \
    "$@"
