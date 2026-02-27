#!/usr/bin/env bash
# Piper CAN interface init/rename script (ported from lerobot_piper)
# Maps USB bus-info -> stable CAN interface name + bitrate.

# shellcheck disable=SC2034
set -u

declare -A USB_PORTS

# Update these bus-info values for your machine.
USB_PORTS["1-4.2:1.0"]="can_follower:1000000"
USB_PORTS["1-1:1.0"]="can_leader:1000000"

# Whether to ignore CAN quantity check (default false)
IGNORE_CHECK=false

for arg in "$@"; do
    if [ "$arg" == "--ignore" ]; then
        IGNORE_CHECK=true
    fi
done

echo "[INFO] Checking USB_PORTS configuration"
declare -A TARGET_NAMES_COUNT
LINE_NUM=0
HAS_DUPLICATE=false

for k in "${!USB_PORTS[@]}"; do
    LINE_NUM=$((LINE_NUM + 1))
    IFS=':' read -r name bitrate <<< "${USB_PORTS[$k]}"

    if [[ -n "${TARGET_NAMES_COUNT[$name]:-}" ]]; then
        echo "  [$LINE_NUM] \"$k\"=\"${USB_PORTS[$k]}\"  [ERROR] Duplicate target CAN name: '$name'"
        HAS_DUPLICATE=true
    else
        echo "  [$LINE_NUM] \"$k\"=\"${USB_PORTS[$k]}\""
        TARGET_NAMES_COUNT["$name"]=1
    fi
done

if $HAS_DUPLICATE; then
    echo "[ERROR] Found duplicate target CAN interface names. Fix USB_PORTS first."
    exit 1
fi

PREDEFINED_COUNT=${#USB_PORTS[@]}
CURRENT_CAN_COUNT=$(ip link show type can | grep -c "link/can")

if [ "$IGNORE_CHECK" = false ] && [ "$CURRENT_CAN_COUNT" -ne "$PREDEFINED_COUNT" ]; then
    echo "[WARN] Detected CAN interface count ($CURRENT_CAN_COUNT) != expected ($PREDEFINED_COUNT)."
    read -r -p "Continue anyway? (y/N): " user_input
    case "$user_input" in
        [yY]|[yY][eE][sS])
            echo "Continuing..."
            ;;
        *)
            echo "Exited."
            exit 1
            ;;
    esac
else
    echo "[INFO] CAN quantity check ignored or matched."
fi

sudo modprobe gs_usb
if [ $? -ne 0 ]; then
    echo "[ERROR] Unable to load gs_usb module."
    exit 1
fi

SUCCESS_COUNT=0
FAILED_COUNT=0

declare -A USB_PORT_STATUS
for k in "${!USB_PORTS[@]}"; do
    USB_PORT_STATUS["$k"]="pending"
done

SYS_INTERFACE=$(ip -br link show type can | awk '{print $1}')

echo
echo "[INFO] Detected CAN interfaces:"
for iface in $SYS_INTERFACE; do
    echo "  - $iface"
done

echo
echo "[HINT] Ensure detected names do not conflict with target names in USB_PORTS."

for iface in $SYS_INTERFACE; do
    echo "--------------------------- $iface ------------------------------"
    BUS_INFO=$(sudo ethtool -i "$iface" | grep "bus-info" | awk '{print $2}')

    if [ -z "$BUS_INFO" ]; then
        echo "[ERROR] Unable to get bus-info for '$iface'."
        echo "-----------------------------------------------------------------"
        continue
    fi

    echo "[INFO] '$iface' is on USB port '$BUS_INFO'"

    if [ -n "${USB_PORTS[$BUS_INFO]:-}" ]; then
        IFS=':' read -r TARGET_NAME TARGET_BITRATE <<< "${USB_PORTS[$BUS_INFO]}"

        IS_LINK_UP=$(ip link show "$iface" | grep -q "UP" && echo "yes" || echo "no")
        CURRENT_BITRATE=$(ip -details link show "$iface" | grep -oP 'bitrate \K\d+' | head -n1)

        if [ "$IS_LINK_UP" = "yes" ] && [ "${CURRENT_BITRATE:-0}" = "$TARGET_BITRATE" ]; then
            echo "[INFO] '$iface' is UP and bitrate=$TARGET_BITRATE"

            if [ "$iface" != "$TARGET_NAME" ]; then
                echo "[INFO] Renaming '$iface' -> '$TARGET_NAME'"
                sudo ip link set "$iface" down
                sudo ip link set "$iface" name "$TARGET_NAME"
                sudo ip link set "$TARGET_NAME" up
            else
                echo "[INFO] Interface name already '$TARGET_NAME'"
            fi
        else
            if ip link show "$TARGET_NAME" &>/dev/null; then
                echo "[WARN] Cannot rename '$iface' to '$TARGET_NAME': target already exists."
                echo "[HINT] Check for conflicts or USB_PORTS misconfiguration."
                echo "-----------------------------------------------------------------"
                continue
            fi

            if [ "$IS_LINK_UP" = "yes" ]; then
                echo "[INFO] '$iface' is UP but bitrate ${CURRENT_BITRATE:-unknown} != $TARGET_BITRATE"
            else
                echo "[INFO] '$iface' is DOWN or bitrate is not set"
            fi

            sudo ip link set "$iface" down
            sudo ip link set "$iface" type can bitrate "$TARGET_BITRATE"
            sudo ip link set "$iface" up
            echo "[INFO] '$iface' configured to bitrate=$TARGET_BITRATE and UP"

            if [ "$iface" != "$TARGET_NAME" ]; then
                echo "[INFO] Renaming '$iface' -> '$TARGET_NAME'"
                sudo ip link set "$iface" down
                sudo ip link set "$iface" name "$TARGET_NAME"
                sudo ip link set "$TARGET_NAME" up
            fi
        fi

        SUCCESS_COUNT=$((SUCCESS_COUNT + 1))
        USB_PORT_STATUS["$BUS_INFO"]="success"
    else
        echo "[ERROR] USB port '$BUS_INFO' for interface '$iface' not found in USB_PORTS."
        echo "[INFO] Configured USB ports:"
        for k in "${!USB_PORTS[@]}"; do
            echo "       '$k'"
        done
        echo "[HINT] Plug into the expected USB port or update USB_PORTS mapping."
    fi
    echo "-----------------------------------------------------------------"
done

for k in "${!USB_PORT_STATUS[@]}"; do
    if [ "${USB_PORT_STATUS[$k]}" != "success" ]; then
        echo "[ERROR] Expected CAN interface on USB port '$k' was not found/activated."
        FAILED_COUNT=$((FAILED_COUNT + 1))
    fi
done

if [ "$SUCCESS_COUNT" -gt 0 ]; then
    echo "[RESULT] OK: $SUCCESS_COUNT expected CAN interfaces processed successfully."
else
    echo "[RESULT] FAIL: No interfaces matched the preset CAN configuration."
fi

if [ "$FAILED_COUNT" -gt 0 ]; then
    echo "[RESULT] FAIL: $FAILED_COUNT expected CAN interfaces failed to activate or were not found."
fi
