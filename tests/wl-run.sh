#!/bin/sh
# What xvfb-run is for X11, for a Tk built for Wayland: runs COMMAND under a
# headless sway of its own (never the user's display), with its own runtime
# directory and a D-Bus session in it that starts no services.  (On Wayland
# Tk asks the desktop portal: a session bus would start it, and it would
# stay, with the output of the test open.)
#
#   tests/wl-run.sh COMMAND...
#
# The windows float: tiled, they would not take the sizes the tests give
# them.  The seat has no keyboard, so the compositor gives no window the
# focus: "focus" without -force does nothing.  Sway's software renderer
# (WLR_RENDERER=pixman) crashes Tk's GL; the default here is gles2.
set -u
for c in sway dbus-run-session; do
    command -v $c >/dev/null 2>&1 || { echo "wl-run.sh: needs $c" >&2; exit 1; }
done
dir=$(mktemp -d "${TMPDIR:-/tmp}/tktaalik-wl-XXXXXX") || exit 1
chmod 700 "$dir"
pid=""
trap 'if [ -n "$pid" ]; then kill $pid 2>/dev/null; wait $pid 2>/dev/null; fi; rm -rf "$dir"' EXIT
trap 'exit 143' TERM INT HUP
cat > "$dir/sway.conf" <<'CONF'
output HEADLESS-1 resolution 1600x1000
default_border none
for_window [title=".*"] floating enable
for_window [app_id=".*"] floating enable
CONF
cat > "$dir/dbus.conf" <<CONF
<!DOCTYPE busconfig PUBLIC "-//freedesktop//DTD D-Bus Bus Configuration 1.0//EN"
 "http://www.freedesktop.org/standards/dbus/1.0/busconfig.dtd">
<busconfig>
  <type>session</type>
  <listen>unix:dir=$dir</listen>
  <auth>EXTERNAL</auth>
  <policy context="default">
    <allow send_destination="*" eavesdrop="true"/>
    <allow eavesdrop="true"/>
    <allow own="*"/>
  </policy>
</busconfig>
CONF
env -u DISPLAY -u WAYLAND_DISPLAY -u SWAYSOCK -u DBUS_SESSION_BUS_ADDRESS \
    XDG_RUNTIME_DIR="$dir" WLR_BACKENDS=headless WLR_LIBINPUT_NO_DEVICES=1 \
    WLR_RENDERER="${WLR_RENDERER:-gles2}" \
    sway -c "$dir/sway.conf" > "$dir/sway.log" 2>&1 < /dev/null &
pid=$!
sock=""
i=0
while [ -z "$sock" ] && [ $i -lt 200 ] && kill -0 $pid 2>/dev/null; do
    for s in "$dir"/wayland-*; do
        [ -S "$s" ] && sock=${s##*/}
    done
    [ -n "$sock" ] || sleep 0.05
    i=$((i + 1))
done
if [ -z "$sock" ]; then
    echo "wl-run.sh: sway did not start:" >&2
    tail -5 "$dir/sway.log" >&2
    exit 1
fi
env -u DISPLAY -u DBUS_SESSION_BUS_ADDRESS XDG_RUNTIME_DIR="$dir" WAYLAND_DISPLAY="$sock" \
    dbus-run-session --config-file="$dir/dbus.conf" -- "$@"
