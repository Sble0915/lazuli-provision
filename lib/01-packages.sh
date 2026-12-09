#!/usr/bin/env bash
# Module 01: Install required desktop, RDP, audio, and Korean IME/font packages.

set -euo pipefail

install_packages() {
    log_step "Installing packages (XFCE4, xrdp, xorgxrdp, Openbox, PipeWire, Korean fonts/IME)"

    export DEBIAN_FRONTEND=noninteractive
    # Ensure Ubuntu universe repository is enabled (required for xrdp, xfce4, openbox, pipewire-module-xrdp on 24.04/26.04 minimal images)
    if command -v add-apt-repository >/dev/null 2>&1; then
        add-apt-repository -y universe >/dev/null 2>&1 || true
    fi
    apt-get update -y

    local core_packages=(
        xfce4
        xfce4-terminal
        dbus-x11
        x11-xserver-utils
        openbox
        xrdp
        xorgxrdp
        ssl-cert
        pipewire
        pipewire-pulse
        wireplumber
        pipewire-module-xrdp
        fonts-noto-cjk
        fcitx5
        fcitx5-hangul
        fcitx5-frontend-gtk3
        fcitx5-frontend-gtk4
        fcitx5-frontend-qt5
        im-config
        locales
    )

    apt-get install -y --no-install-recommends "${core_packages[@]}"

    # Ensure screen lockers are not left active in remote sessions
    if dpkg -s xfce4-screensaver >/dev/null 2>&1 || dpkg -s light-locker >/dev/null 2>&1; then
        log_info "Disabling screen locker autostart entries if present"
        for locker in xfce4-screensaver.desktop light-locker.desktop; do
            if [[ -f "/etc/xdg/autostart/${locker}" ]]; then
                backup_file "/etc/xdg/autostart/${locker}"
                if grep -q '^Hidden=' "/etc/xdg/autostart/${locker}"; then
                    sed -i 's/^Hidden=.*/Hidden=true/' "/etc/xdg/autostart/${locker}"
                else
                    printf '\nHidden=true\n' >> "/etc/xdg/autostart/${locker}"
                fi
            fi
        done
    fi

    log_info "Package installation complete."
}
