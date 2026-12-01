#!/usr/bin/env bash
# Module 02: Configure xrdp & xrdp-sesman for loopback-only SSH tunneling,
# clipboard/audio redirection, Policy=Default, and 5-minute disconnect cleanup.

set -euo pipefail

configure_xrdp() {
    local project_root="$1"

    log_step "Configuring xrdp and xrdp-sesman"

    # Warn if GNOME Remote Desktop is active and might conflict with port 3389
    if systemctl is-active --quiet gnome-remote-desktop.service 2>/dev/null; then
        log_warn "gnome-remote-desktop.service is active and may conflict with xrdp on port ${LAZULI_RDP_PORT}."
    fi

    # Grant xrdp access to TLS snakeoil certificate
    if id -u xrdp >/dev/null 2>&1; then
        usermod -aG ssl-cert xrdp
        log_info "Added user 'xrdp' to group 'ssl-cert'."
    fi

    local xrdp_ini="/etc/xrdp/xrdp.ini"
    local sesman_ini="/etc/xrdp/sesman.ini"

    backup_file "$xrdp_ini"
    backup_file "$sesman_ini"

    # Bind strictly to loopback (SSH port forwarding only)
    ini_set "$xrdp_ini" "Globals" "port" "tcp://${LAZULI_RDP_BIND}:${LAZULI_RDP_PORT}"
    ini_set "$xrdp_ini" "Globals" "tcp_nodelay" "true"
    ini_set "$xrdp_ini" "Globals" "allow_channels" "true"
    ini_set "$xrdp_ini" "Globals" "security_layer" "negotiate"
    ini_set "$xrdp_ini" "Globals" "crypt_level" "high"
    ini_set "$xrdp_ini" "Globals" "max_bpp" "32"

    # Ensure clipboard and audio channels are enabled
    ini_set "$xrdp_ini" "Channels" "cliprdr" "true"
    ini_set "$xrdp_ini" "Channels" "rdpsnd" "true"
    ini_set "$xrdp_ini" "Channels" "rdpdr" "true"
    ini_set "$xrdp_ini" "Channels" "drdynvc" "true"

    # Session lifecycle: Policy=Default (5-min reconnect grace period) + auto kill
    ini_set "$sesman_ini" "Globals" "DefaultWindowManager" "/etc/xrdp/startwm.sh"
    ini_set "$sesman_ini" "Globals" "EnableUserWindowManager" "false"
    ini_set "$sesman_ini" "Sessions" "Policy" "Default"
    ini_set "$sesman_ini" "Sessions" "MaxSessions" "${LAZULI_MAX_SESSIONS}"
    ini_set "$sesman_ini" "Sessions" "KillDisconnected" "true"
    ini_set "$sesman_ini" "Sessions" "DisconnectedTimeLimit" "${LAZULI_DISCONNECT_LIMIT}"
    ini_set "$sesman_ini" "Sessions" "IdleTimeLimit" "${LAZULI_IDLE_LIMIT}"
    ini_set "$sesman_ini" "Chansrv" "RestrictOutboundClipboard" "none"
    ini_set "$sesman_ini" "Chansrv" "RestrictInboundClipboard" "none"

    # Deploy /etc/lazuli/defaults.env and /etc/xrdp/startwm.sh
    install -d -m 0755 "$LAZULI_ETC_DIR"
    install -m 0644 "${project_root}/config/defaults.env" "${LAZULI_ETC_DIR}/defaults.env"

    backup_file "/etc/xrdp/startwm.sh"
    install -m 0755 "${project_root}/runtime/startwm.sh" "/etc/xrdp/startwm.sh"

    # Enable and restart xrdp services
    systemctl enable xrdp-sesman xrdp
    systemctl restart xrdp-sesman xrdp

    log_info "xrdp configured on ${LAZULI_RDP_BIND}:${LAZULI_RDP_PORT} (Policy=Default, DisconnectedTimeLimit=${LAZULI_DISCONNECT_LIMIT}s)."
}
