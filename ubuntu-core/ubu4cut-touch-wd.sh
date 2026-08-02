#!/bin/bash
# Ubu4Cut touch auto-recovery watchdog (reliable, non-disruptive).
#
# The G2Touch USB touchscreen re-enumerates itself intermittently (a clean USB
# disconnect + re-enumerate, no link errors). Frame's libinput normally
# re-configures the touchscreen on hotplug, so most flaps self-heal.
#
# Detection is based ONLY on whether the /dev/input event node is held open by a
# process. That signal is reliable. Frame's textual "Device configuration" /
# "Removed device" log is NOT: the device exposes several HID interfaces and each
# re-enumeration interleaves add/remove lines (so "last line == Removed" does not
# mean touch is dead), and Frame floods its journal with display-config spam that
# pushes those lines out of `snap logs`. An earlier version keyed off that log
# and false-fired -- it restarted Frame when touch was actually fine, which
# reloaded the kiosk app and could itself leave touch de-configured.
#
# Recovery re-enumerates the USB device (authorized toggle) so Frame hotplugs a
# fresh device WITHOUT a Frame restart (the app is never reloaded). Frame is only
# restarted as a last resort if the re-enumeration does not restore the grab.
#
# Durable fix for the flapping is hardware: a powered USB 2.0 hub / better cable /
# a different port. Persistent journald is enabled, so the real steady-state flap
# rate can now be measured: journalctl -k | grep 'usb 4-2'.
set -u
BYID="/dev/input/by-id/usb-G2Touch_Multi-Touch_by_G2TSP-event-if00"
SYSDEV="/sys/bus/usb/devices/4-2"
last=0; lost_since=0
log(){ echo "ubu4cut-touch-wd: $*"; }

# 0 if the given node is held open by any process
held(){ local n="$1" fd t; for fd in /proc/[0-9]*/fd/*; do t="$(readlink "$fd" 2>/dev/null)" || continue; [ "$t" = "$n" ] && return 0; done; return 1; }

# 0 if the device re-enumerated within the last `window` seconds (still flapping).
recently_flapped(){
  journalctl -k --since "${1:-20} sec ago" 2>/dev/null \
    | grep -qE 'usb 4-2: (USB disconnect|new (full|high)-speed)'
}

# Force a clean USB re-enumeration so Frame's libinput re-adds the touchscreen.
reenumerate(){
  [ -w "$SYSDEV/authorized" ] || return 1
  echo 0 > "$SYSDEV/authorized" 2>/dev/null; sleep 2
  echo 1 > "$SYSDEV/authorized" 2>/dev/null; sleep 8
}

log "started (held-only)"
while true; do
  sleep 10
  node="$(readlink -f "$BYID" 2>/dev/null)"
  # Device absent or still flapping -> let it settle / let Frame hotplug.
  if [ -z "$node" ] || [ ! -e "$node" ] || recently_flapped 20; then lost_since=0; continue; fi
  # Device present AND some process holds the fd -> touch is being read. Done.
  if held "$node"; then lost_since=0; continue; fi

  # Device present but NO process holds it -> genuinely dead. Require it to
  # persist, and rate-limit, before acting.
  now="$(date +%s)"
  if [ "$lost_since" -eq 0 ]; then lost_since="$now"; log "node present but unheld - watching"; continue; fi
  [ $((now - lost_since)) -lt 20 ] && continue
  [ $((now - last)) -lt 120 ] && continue

  log "touch node unheld for $((now - lost_since))s -> re-enumerate device"
  last="$now"
  reenumerate
  node="$(readlink -f "$BYID" 2>/dev/null)"
  if [ -n "$node" ] && held "$node"; then
    log "re-grabbed after re-enumerate"
  else
    log "still unheld -> restart ubuntu-frame (last resort)"
    snap restart ubuntu-frame >/dev/null 2>&1 || true
  fi
  lost_since=0
done
