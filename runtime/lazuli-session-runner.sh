#!/usr/bin/env bash
# Lazuli RDP Session Runner
# Dispatches between CLI-reserved Single-App mode (Openbox + app) and XFCE4 desktop mode.
# Ensures Korean IME, PipeWire audio, no screen lock/sleep, and clean session-scoped teardown.

set -euo pipefail

if [[ -r /etc/lazuli/defaults.env ]]; then
    # shellcheck source=/dev/null
    . /etc/lazuli/defaults.env
fi

lazuli_state_dir() {
    local uid
    uid="$(id -u)"
    if [[ -n "${LAZULI_STATE_DIR:-}" ]]; then
        printf '%s\n' "$LAZULI_STATE_DIR"
    elif [[ -d "/run/user/${uid}" && -w "/run/user/${uid}" ]]; then
        printf '/run/user/%s/lazuli\n' "$uid"
    else
        printf '/tmp/lazuli-%s\n' "$uid"
    fi
}

STATE_DIR="$(lazuli_state_dir)"
mkdir -p "$STATE_DIR"
chmod 0700 "$STATE_DIR" 2>/dev/null || true

OPENBOX_PID=""
FCITX_PID=""
APP_PID=""
CLAIMED_FILE=""
STATUS_FILE=""
SESSION_EXIT_CODE=0
CLEANUP_DONE=0

cleanup_session() {
    if [[ "$CLEANUP_DONE" -eq 1 ]]; then
        return 0
    fi
    CLEANUP_DONE=1

    # Notify waiting CLI wrapper before tearing down session processes
    if [[ -n "${STATUS_FILE:-}" && -d "$(dirname "$STATUS_FILE")" ]]; then
        printf 'DONE:%s\n' "$SESSION_EXIT_CODE" > "$STATUS_FILE" 2>/dev/null || true
    fi

    if [[ -n "${CLAIMED_FILE:-}" && -f "$CLAIMED_FILE" ]]; then
        rm -f "$CLAIMED_FILE" 2>/dev/null || true
    fi

    # Terminate only processes launched within this RDP session
    local pid
    for pid in "$APP_PID" "$OPENBOX_PID" "$FCITX_PID"; do
        if [[ -n "$pid" ]] && kill -0 "$pid" 2>/dev/null; then
            kill -TERM "$pid" 2>/dev/null || true
        fi
    done

    sleep 0.2

    for pid in "$APP_PID" "$OPENBOX_PID" "$FCITX_PID"; do
        if [[ -n "$pid" ]] && kill -0 "$pid" 2>/dev/null; then
            kill -KILL "$pid" 2>/dev/null || true
        fi
    done

    # If isolated in a dedicated systemd user scope, stop only this scope (never touches SSH/CLI)
    if [[ -n "${LAZULI_SYSTEMD_SCOPE:-}" ]] && command -v systemctl >/dev/null 2>&1; then
        systemctl --user stop "$LAZULI_SYSTEMD_SCOPE" >/dev/null 2>&1 || true
    fi
}

trap cleanup_session EXIT INT TERM HUP

init_session_environment() {
    # Disable X11 screen saver and DPMS power saving
    if [[ -n "${DISPLAY:-}" ]] && command -v xset >/dev/null 2>&1; then
        xset s off -dpms s noblank >/dev/null 2>&1 || true
    fi

    # Configure Korean IME (fcitx5) environment variables
    export GTK_IM_MODULE="${GTK_IM_MODULE:-fcitx}"
    export QT_IM_MODULE="${QT_IM_MODULE:-fcitx}"
    export XMODIFIERS="${XMODIFIERS:-@im=fcitx}"
    export SDL_IM_MODULE="${SDL_IM_MODULE:-fcitx}"
    export GLFW_IM_MODULE="${GLFW_IM_MODULE:-ibus}"

    # Ensure hidden XDG user-dirs parent exists so Desktop/Documents stay out of $HOME
    if [[ -n "${HOME:-}" && -d "$HOME" ]]; then
        mkdir -p "${HOME}/.xdg" 2>/dev/null || true
    fi

    # Ensure user has default fcitx5 hangul profile if none exists
    local fcitx_profile="${HOME}/.config/fcitx5/profile"
    local default_fcitx_profile="${LAZULI_ETC_DIR:-/etc/lazuli}/fcitx5/profile"
    if [[ ! -f "$fcitx_profile" && -f "$default_fcitx_profile" ]]; then
        mkdir -p "$(dirname "$fcitx_profile")"
        cp "$default_fcitx_profile" "$fcitx_profile" 2>/dev/null || true
    fi

    # Ensure PipeWire user services are active for xrdp audio redirection
    if [[ -n "${XDG_RUNTIME_DIR:-}" && -S "${XDG_RUNTIME_DIR}/bus" ]] \
       && command -v systemctl >/dev/null 2>&1; then
        systemctl --user start pipewire.socket pipewire-pulse.socket wireplumber.service >/dev/null 2>&1 || true
    fi

    # Start fcitx5 daemon scoped to this X11 session
    if [[ -n "${DISPLAY:-}" ]] && command -v fcitx5 >/dev/null 2>&1; then
        fcitx5 -d --replace >/dev/null 2>&1 &
        FCITX_PID=$!
    fi
}

run_single_app_mode() {
    local rc_file="${LAZULI_OPENBOX_RC:-${LAZULI_ETC_DIR:-/etc/lazuli}/openbox-rc.xml}"
    local openbox_bin="${LAZULI_OPENBOX_BIN:-openbox}"

    # Mark session as RUNNING so CLI wrapper starts streaming logs
    if [[ -n "${STATUS_FILE:-}" ]]; then
        printf 'RUNNING:%s:%s\n' "$$" "${DISPLAY:-none}" > "$STATUS_FILE"
    fi

    # Start lightweight Openbox WM for dialogs, popups, and maximized main window
    if command -v "$openbox_bin" >/dev/null 2>&1; then
        if [[ -f "$rc_file" ]]; then
            "$openbox_bin" --config-file "$rc_file" >/dev/null 2>&1 &
        else
            "$openbox_bin" >/dev/null 2>&1 &
        fi
        OPENBOX_PID=$!
        sleep 0.3
    fi

    # Switch to the directory where the user invoked lazuli-app
    if [[ -n "${APP_CWD:-}" && -d "$APP_CWD" ]]; then
        cd "$APP_CWD"
    fi

    # Execute the serialized command and redirect stdout/stderr to the session log
    set +e
    if [[ -n "${LOG_FILE:-}" ]]; then
        eval "$APP_CMD_SERIALIZED" >> "$LOG_FILE" 2>&1 &
        APP_PID=$!
    else
        eval "$APP_CMD_SERIALIZED" &
        APP_PID=$!
    fi
    wait "$APP_PID"
    SESSION_EXIT_CODE=$?
    set -e

    APP_PID=""
    return "$SESSION_EXIT_CODE"
}

run_xfce_mode() {
    local xfce_bin="${LAZULI_XFCE_BIN:-startxfce4}"
    set +e
    "$xfce_bin"
    SESSION_EXIT_CODE=$?
    set -e
    return "$SESSION_EXIT_CODE"
}

main() {
    init_session_environment

    local pending_file="${STATE_DIR}/pending.env"
    local candidate="${STATE_DIR}/claimed-$$.env"
    local use_single_app=0

    # Atomically claim pending reservation if present
    if mv -f "$pending_file" "$candidate" 2>/dev/null; then
        CLAIMED_FILE="$candidate"
        # shellcheck source=/dev/null
        source "$CLAIMED_FILE"

        local now
        now="$(date +%s)"
        if [[ -n "${APP_CMD_SERIALIZED:-}" && -n "${EXPIRES_AT:-}" && "$now" -le "$EXPIRES_AT" ]]; then
            use_single_app=1
        else
            if [[ -n "${STATUS_FILE:-}" ]]; then
                printf 'EXPIRED\n' > "$STATUS_FILE" 2>/dev/null || true
            fi
            STATUS_FILE=""
            rm -f "$CLAIMED_FILE" 2>/dev/null || true
            CLAIMED_FILE=""
        fi
    fi

    if [[ "$use_single_app" -eq 1 ]]; then
        run_single_app_mode
    else
        run_xfce_mode
    fi
}

main "$@"
