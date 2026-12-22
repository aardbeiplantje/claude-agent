#!/bin/bash
# Container entrypoint:
#   (no args)          -> claude
#   -x / --flag ...    -> claude -x / --flag ...
#   anything else      -> run it as a command (bash, arduino-cli, ...)
set -e

# Serial device nodes. run.sh sets SERIAL_NODES ("ttyUSB:188 ttyACM:166") and
# allows those majors with a device cgroup rule. Create /dev/<name>0..N-1 so a
# board plugged in (or re-enumerated) later can be opened without a restart.
# A node without a board behind it fails to open with ENXIO.
if [ -n "${SERIAL_NODES:-}" ]; then
    for t in $SERIAL_NODES; do
        name=${t%%:*} major=${t#*:}
        for ((i = 0; i < ${SERIAL_MAX:-8}; i++)); do
            [ -e "/dev/$name$i" ] && continue
            sudo -n mknod -m 0660 "/dev/$name$i" c "$major" "$i" \
                && sudo -n chgrp dialout "/dev/$name$i" \
                || echo "entrypoint: can't create /dev/$name$i" >&2
        done
    done
fi

# USB power meters (run.sh --usb sets USB_METERS=1 and allows USB major 189):
# make /dev/bus/usb nodes for the meters plugged in now. A meter replugged later
# needs usb-meter-nodes run again, since its device number changes.
if [ "${USB_METERS:-0}" = 1 ]; then
    usb-meter-nodes -q || echo "entrypoint: usb-meter-nodes failed" >&2
fi

# HID devices (run.sh --ev3 sets HIDRAW_IDS and allows the hidraw major): make
# their /dev/hidrawN nodes and the /dev/ev3 symlink, then keep them current in
# the background, since the hidraw number changes on replug. The loop outlives
# the exec below; --init reaps it when the container stops.
if [ -n "${HIDRAW_IDS:-}" ]; then
    hidraw-nodes || echo "entrypoint: hidraw-nodes failed" >&2
    if [ "${HIDRAW_WATCH:-1}" = 1 ]; then
        (while sleep 2; do hidraw-nodes -q >/dev/null 2>&1 || true; done) &
    fi
fi

if [ $# -eq 0 ]; then
    exec claude
fi

case "$1" in
    -*) exec claude "$@" ;;
    *)  exec "$@" ;;
esac
