#!/usr/bin/env bash
# Lazuli /etc/xrdp/startwm.sh
# Launches the Lazuli session runner inside an isolated D-Bus & systemd scope
# so terminating an RDP session never affects SSH/CLI user processes.

set -euo pipefail

if [[ -r /etc/default/locale ]]; then
    # shellcheck source=/dev/null
    . /etc/default/locale
    export LANG LANGUAGE LC_ALL 2>/dev/null || true
fi

if [[ -r /etc/lazuli/defaults.env ]]; then
    # shellcheck source=/dev/null
    . /etc/lazuli/defaults.env
fi

# Isolate this RDP session from any inherited desktop/D-Bus variables
unset DBUS_SESSION_BUS_ADDRESS
unset SESSION_MANAGER
unset XDG_SESSION_DESKTOP
unset DESKTOP_SESSION

export XDG_SESSION_TYPE="x11"

UID_NUM="$(id -u)"
if [[ -z "${XDG_RUNTIME_DIR:-}" && -d "/run/user/${UID_NUM}" ]]; then
    export XDG_RUNTIME_DIR="/run/user/${UID_NUM}"
fi

RUNNER="${LAZULI_LIB_DIR:-/usr/local/lib/lazuli}/lazuli-session-runner.sh"
if [[ ! -x "$RUNNER" ]]; then
    exec startxfce4
fi

DISPLAY_SAFE="${DISPLAY:-0}"
DISPLAY_SAFE="${DISPLAY_SAFE//[^a-zA-Z0-9_-]/_}"
SCOPE_UNIT="lazuli-rdp-${DISPLAY_SAFE}-$$.scope"

# Prefer systemd user scope (cgroup v2) for clean per-session process isolation.
if command -v systemd-run >/dev/null 2>&1 \
   && [[ -n "${XDG_RUNTIME_DIR:-}" && -S "${XDG_RUNTIME_DIR}/bus" ]] \
   && systemctl --user is-system-running >/dev/null 2>&1; then
    export LAZULI_SYSTEMD_SCOPE="$SCOPE_UNIT"
    if command -v dbus-run-session >/dev/null 2>&1; then
        exec systemd-run --user --scope --quiet --unit="$SCOPE_UNIT" -- \
            dbus-run-session -- "$RUNNER"
    else
        exec systemd-run --user --scope --quiet --unit="$SCOPE_UNIT" -- "$RUNNER"
    fi
fi

# Fallback when systemd --user bus is unavailable: isolate in a dedicated session/PGID
export LAZULI_ISOLATED_PGID="1"
if command -v dbus-run-session >/dev/null 2>&1; then
    exec setsid -w dbus-run-session -- "$RUNNER"
else
    exec setsid -w "$RUNNER"
fi
