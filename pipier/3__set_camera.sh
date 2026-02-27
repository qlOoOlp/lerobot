#!/usr/bin/env bash
# New lerobot no longer ships the old camera_prop.py helper from lerobot_piper.
# This script provides a piper-friendly v4l2-ctl based replacement.
set -euo pipefail

TOP_CAM="${TOP_CAM:-/dev/video2}"
HAND_CAM="${HAND_CAM:-/dev/video4}"
WIDTH="${WIDTH:-640}"
HEIGHT="${HEIGHT:-480}"
FPS="${FPS:-30}"
PIXEL_FORMAT="${PIXEL_FORMAT:-MJPG}"   # e.g. MJPG, YUYV

show_cam() {
    local dev="$1"
    if [ ! -e "$dev" ]; then
        echo "[WARN] $dev not found"
        return 0
    fi
    echo "===== $dev ====="
    v4l2-ctl -d "$dev" --all || true
}

apply_cam() {
    local dev="$1"
    if [ ! -e "$dev" ]; then
        echo "[WARN] $dev not found, skipping"
        return 0
    fi
    echo "[INFO] Applying camera settings to $dev (fmt=$PIXEL_FORMAT ${WIDTH}x${HEIGHT}@${FPS})"
    v4l2-ctl -d "$dev" --set-fmt-video=width="$WIDTH",height="$HEIGHT",pixelformat="$PIXEL_FORMAT"
    v4l2-ctl -d "$dev" --set-parm="$FPS"

    # Optional controls (set env vars to enable)
    [ -n "${BRIGHTNESS:-}" ] && v4l2-ctl -d "$dev" -c brightness="$BRIGHTNESS" || true
    [ -n "${CONTRAST:-}" ] && v4l2-ctl -d "$dev" -c contrast="$CONTRAST" || true
    [ -n "${SATURATION:-}" ] && v4l2-ctl -d "$dev" -c saturation="$SATURATION" || true
    [ -n "${SHARPNESS:-}" ] && v4l2-ctl -d "$dev" -c sharpness="$SHARPNESS" || true
    [ -n "${EXPOSURE_AUTO:-}" ] && v4l2-ctl -d "$dev" -c exposure_auto="$EXPOSURE_AUTO" || true
    [ -n "${EXPOSURE_ABSOLUTE:-}" ] && v4l2-ctl -d "$dev" -c exposure_absolute="$EXPOSURE_ABSOLUTE" || true
}

if ! command -v v4l2-ctl >/dev/null 2>&1; then
    echo "[ERROR] v4l2-ctl not found. Install v4l-utils first."
    exit 1
fi

MODE="${1:-apply}"
case "$MODE" in
    show)
        show_cam "$TOP_CAM"
        show_cam "$HAND_CAM"
        ;;
    apply)
        apply_cam "$TOP_CAM"
        apply_cam "$HAND_CAM"
        echo
        show_cam "$TOP_CAM"
        show_cam "$HAND_CAM"
        ;;
    *)
        echo "Usage: $0 [apply|show]"
        exit 1
        ;;
esac
