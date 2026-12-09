#!/usr/bin/env bash
# Module 03: Configure desktop UX (disable screen lock/sleep, Polkit rules,
# Korean fonts/fcitx5-hangul IME, and Openbox single-app config).

set -euo pipefail

configure_desktop_env() {
    local project_root="$1"

    log_step "Configuring desktop environment (Polkit, power management, Korean IME, Openbox)"

    # 1. Polkit JS rules for Ubuntu 24.04 / 26.04 LTS (polkitd >= 124)
    install -d -m 0755 /etc/polkit-1/rules.d
    install -m 0644 "${project_root}/config/polkit/45-lazuli-xrdp.rules" \
        /etc/polkit-1/rules.d/45-lazuli-xrdp.rules
    if systemctl is-active --quiet polkit.service 2>/dev/null; then
        systemctl reload-or-restart polkit.service || true
    fi

    # 2. XFCE4 power manager defaults (disable screen lock, DPMS, sleep)
    install -d -m 0755 /etc/xdg/xfce4/xfconf/xfce-perchannel-xml
    install -m 0644 "${project_root}/config/xfce4/xfce4-power-manager.xml" \
        /etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xfce4-power-manager.xml

    install -d -m 0755 /etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml
    install -m 0644 "${project_root}/config/xfce4/xfce4-power-manager.xml" \
        /etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml/xfce4-power-manager.xml

    # 3. Openbox single-app configuration
    install -d -m 0755 "$LAZULI_ETC_DIR"
    install -m 0644 "${project_root}/config/openbox/lazuli-rc.xml" \
        "${LAZULI_ETC_DIR}/openbox-rc.xml"

    # 3b. Redirect XDG user directories (Desktop, Documents, etc.) under ~/.xdg/
    install -d -m 0755 /etc/xdg
    backup_file /etc/xdg/user-dirs.defaults
    install -m 0644 "${project_root}/config/xdg/user-dirs.defaults" \
        /etc/xdg/user-dirs.defaults

    # 4. Generate Korean UTF-8 locale (without overriding default system CLI locale)
    if ! locale -a 2>/dev/null | grep -qiE '^ko_KR\.utf-?8$'; then
        if [[ -f /etc/locale.gen ]]; then
            sed -i 's/^#[[:space:]]*ko_KR\.UTF-8 UTF-8/ko_KR.UTF-8 UTF-8/' /etc/locale.gen
        fi
        locale-gen ko_KR.UTF-8 || log_warn "locale-gen ko_KR.UTF-8 returned non-zero."
    fi

    # 5. Default fcitx5-hangul profile for new users (/etc/skel) and shared template
    install -d -m 0755 "${LAZULI_ETC_DIR}/fcitx5" /etc/skel/.config/fcitx5
    cat <<'EOF' > "${LAZULI_ETC_DIR}/fcitx5/profile"
[Groups/0]
Name=Default
Default Layout=us
DefaultIM=hangul

[Groups/0/Items/0]
Name=keyboard-us
Layout=

[Groups/0/Items/1]
Name=hangul
Layout=

[GroupOrder]
0=Default
EOF
    chmod 0644 "${LAZULI_ETC_DIR}/fcitx5/profile"
    install -m 0644 "${LAZULI_ETC_DIR}/fcitx5/profile" /etc/skel/.config/fcitx5/profile

    # 6. System-wide IME environment profile for GUI sessions
    cat <<'EOF' > /etc/profile.d/lazuli-ime.sh
# Lazuli Korean IME (fcitx5) environment variables for X11/RDP GUI sessions
if [ -n "${DISPLAY:-}" ]; then
    export GTK_IM_MODULE=fcitx
    export QT_IM_MODULE=fcitx
    export XMODIFIERS=@im=fcitx
    export SDL_IM_MODULE=fcitx
    export GLFW_IM_MODULE=ibus
fi
EOF
    chmod 0644 /etc/profile.d/lazuli-ime.sh

    # Refresh font cache for Noto CJK
    fc-cache -f >/dev/null 2>&1 || true

    log_info "Desktop environment configuration complete."
}
