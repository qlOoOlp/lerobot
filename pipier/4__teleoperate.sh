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

python -m lerobot.scripts.lerobot_teleoperate \
    --robot.type=piper_follower \
    --robot.port="${FOLLOWER_PORT:-can_follower}" \
    --robot.id="${FOLLOWER_ID:-black}" \
    --teleop.type=piper_leader \
    --teleop.port="${LEADER_PORT:-can_leader}" \
    --teleop.id="${LEADER_ID:-blue}" \
    --teleop.require_torque="${LEADER_REQUIRE_TORQUE:-false}" \
    --teleop.auto_set_master="${LEADER_AUTO_SET_MASTER:-true}" \
    --teleop.action_source="${LEADER_ACTION_SOURCE:-control}" \
    --display_data="${DISPLAY_DATA:-true}" \
    "$@"
