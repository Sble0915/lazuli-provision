#!/usr/bin/env bash
# Styled Module 20: Deploy Frosted Glass UI configs (picom, top pill gtk.css,
# single top panel + genmon status pill, Plank left dock, Catppuccin terminal,
# wallpaper) and CLI shell environment (zsh + fastfetch + btm + rdp-app alias).

set -euo pipefail

STYLED_ETC="/etc/lazuli/styled"

apply_styled_to_user_home() {
    local user_name="$1"
    local home_dir="$2"
    local user_group

    [[ -d "$home_dir" ]] || return 0
    user_group="$(id -gn "$user_name" 2>/dev/null || echo "$user_name")"

    install -d -m 0755 -o "$user_name" -g "$user_group" \
        "${home_dir}/.config" \
        "${home_dir}/.config/gtk-3.0" \
        "${home_dir}/.config/xfce4" \
        "${home_dir}/.config/xfce4/terminal" \
        "${home_dir}/.config/xfce4/xfconf" \
        "${home_dir}/.config/xfce4/xfconf/xfce-perchannel-xml" \
        "${home_dir}/.config/plank" \
        "${home_dir}/.config/plank/dock1" \
        "${home_dir}/.config/plank/dock1/launchers" \
        "${home_dir}/.config/bottom" \
        "${home_dir}/.config/btop" \
        "${home_dir}/.config/btop/themes" \
        "${home_dir}/.local" \
        "${home_dir}/.local/state" \
        "${home_dir}/.local/state/lazuli"

    install -m 0644 -o "$user_name" -g "$user_group" \
        "${STYLED_ETC}/gtk.css" "${home_dir}/.config/gtk-3.0/gtk.css"
    install -m 0644 -o "$user_name" -g "$user_group" \
        "${STYLED_ETC}/terminalrc" "${home_dir}/.config/xfce4/terminal/terminalrc"
    install -m 0644 -o "$user_name" -g "$user_group" \
        "${STYLED_ETC}/bottom.toml" "${home_dir}/.config/bottom/bottom.toml"
    install -m 0644 -o "$user_name" -g "$user_group" \
        "${STYLED_ETC}/btop/btop.conf" "${home_dir}/.config/btop/btop.conf"
    install -m 0644 -o "$user_name" -g "$user_group" \
        "${STYLED_ETC}/btop/themes/catppuccin_mocha.theme" \
        "${home_dir}/.config/btop/themes/catppuccin_mocha.theme"

    local xml
    for xml in xfce4-panel.xml xfwm4.xml xsettings.xml xfce4-desktop.xml; do
        install -m 0644 -o "$user_name" -g "$user_group" \
            "/etc/xdg/xfce4/xfconf/xfce-perchannel-xml/${xml}" \
            "${home_dir}/.config/xfce4/xfconf/xfce-perchannel-xml/${xml}"
    done

    local item
    for item in "${STYLED_ETC}/plank/dock1/launchers/"*.dockitem; do
        [[ -f "$item" ]] || continue
        install -m 0644 -o "$user_name" -g "$user_group" \
            "$item" "${home_dir}/.config/plank/dock1/launchers/$(basename "$item")"
    done

    if [[ ! -f "${home_dir}/.zshrc" ]]; then
        install -m 0644 -o "$user_name" -g "$user_group" \
            /etc/skel/.zshrc "${home_dir}/.zshrc"
    fi

    # Remove stale stamps so styled-user-sync refreshes dconf/xfconf on next XFCE login
    rm -f "${home_dir}/.local/state/lazuli/styled-v1.applied" \
          "${home_dir}/.local/state/lazuli/styled-v2.applied"
}

run_styled_module() {
    local _project_root="$1"
    local styled_dir="$2"
    local _skip_packages="$3"

    log_step "[styled] Configuring Glass UI XFCE layout, Plank dock, and Zsh CLI environment"

    # Ensure headless boot target (pure CLI until RDP connection)
    if command -v systemctl >/dev/null 2>&1; then
        systemctl set-default multi-user.target >/dev/null 2>&1 || true
    fi

    # 1. Shared styled assets & configs under /etc/lazuli/styled and /usr/share/backgrounds/lazuli
    install -d -m 0755 \
        "$STYLED_ETC" \
        "${STYLED_ETC}/plank/dock1/launchers" \
        "${STYLED_ETC}/btop/themes" \
        /usr/share/backgrounds/lazuli \
        /usr/share/plank/themes/Lazuli-Glass
    install -m 0644 "${styled_dir}/assets/glass-bg.png" /usr/share/backgrounds/lazuli/glass-bg.png
    install -m 0644 "${styled_dir}/config/picom/picom.conf" "${STYLED_ETC}/picom.conf"
    install -m 0644 "${styled_dir}/config/gtk-3.0/gtk.css" "${STYLED_ETC}/gtk.css"
    install -m 0644 "${styled_dir}/config/xfce4/terminal/terminalrc" "${STYLED_ETC}/terminalrc"
    install -m 0644 "${styled_dir}/config/bottom/bottom.toml" "${STYLED_ETC}/bottom.toml"
    install -m 0644 "${styled_dir}/config/btop/btop.conf" "${STYLED_ETC}/btop/btop.conf"
    install -m 0644 "${styled_dir}/config/btop/themes/catppuccin_mocha.theme" \
        "${STYLED_ETC}/btop/themes/catppuccin_mocha.theme"
    install -m 0644 "${styled_dir}/config/fastfetch/config.jsonc" "${STYLED_ETC}/fastfetch.jsonc"
    install -m 0644 "${styled_dir}/config/plank/themes/Lazuli-Glass/dock.theme" \
        /usr/share/plank/themes/Lazuli-Glass/dock.theme
    cp -rf "${styled_dir}/config/plank/dock1/launchers/." "${STYLED_ETC}/plank/dock1/launchers/"

    # 2. Helper binaries & spec-compatible 'rdp-app' symlink -> lazuli-app
    install -d -m 0755 "$LAZULI_BIN_DIR" "$LAZULI_LIB_DIR"
    install -m 0755 "${styled_dir}/bin/lazuli-status-pill" "${LAZULI_BIN_DIR}/lazuli-status-pill"
    install -m 0755 "${styled_dir}/bin/styled-user-sync.sh" "${LAZULI_LIB_DIR}/styled-user-sync.sh"
    ln -sf "${LAZULI_BIN_DIR}/lazuli-app" "${LAZULI_BIN_DIR}/rdp-app"

    # 3. System-wide XFCE per-channel XML defaults (with backups)
    install -d -m 0755 /etc/xdg/xfce4/xfconf/xfce-perchannel-xml
    local xml
    for xml in xfce4-panel.xml xfwm4.xml xsettings.xml xfce4-desktop.xml; do
        backup_file "/etc/xdg/xfce4/xfconf/xfce-perchannel-xml/${xml}"
        install -m 0644 "${styled_dir}/config/xfce4/xfconf/xfce-perchannel-xml/${xml}" \
            "/etc/xdg/xfce4/xfconf/xfce-perchannel-xml/${xml}"
    done

    # 4. System-wide XFCE autostart entries (picom, plank, styled-user-sync) + monitor desktop entry
    install -d -m 0755 /etc/xdg/autostart /usr/share/applications
    install -m 0644 "${styled_dir}/config/autostart/lazuli-picom.desktop" /etc/xdg/autostart/lazuli-picom.desktop
    install -m 0644 "${styled_dir}/config/autostart/lazuli-plank.desktop" /etc/xdg/autostart/lazuli-plank.desktop
    install -m 0644 "${styled_dir}/config/autostart/lazuli-styled-sync.desktop" /etc/xdg/autostart/lazuli-styled-sync.desktop
    install -m 0644 "${styled_dir}/config/applications/lazuli-system-monitor.desktop" \
        /usr/share/applications/lazuli-system-monitor.desktop

    # 5. System-wide dconf profile for Plank left frosted-glass dock
    install -d -m 0755 /etc/dconf/profile /etc/dconf/db/local.d
    if [[ ! -f /etc/dconf/profile/user ]]; then
        printf 'user-db:user\nsystem-db:local\n' > /etc/dconf/profile/user
        chmod 0644 /etc/dconf/profile/user
    fi
    install -m 0644 "${styled_dir}/config/dconf/90-lazuli-plank" /etc/dconf/db/local.d/90-lazuli-plank
    if command -v dconf >/dev/null 2>&1; then
        dconf update || true
    fi

    # 6. /etc/skel templates for newly created users + Zsh default shell
    install -d -m 0755 \
        /etc/skel/.config/gtk-3.0 \
        /etc/skel/.config/xfce4/terminal \
        /etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml \
        /etc/skel/.config/plank/dock1/launchers \
        /etc/skel/.config/bottom \
        /etc/skel/.config/btop/themes
    install -m 0644 "${STYLED_ETC}/gtk.css" /etc/skel/.config/gtk-3.0/gtk.css
    install -m 0644 "${STYLED_ETC}/terminalrc" /etc/skel/.config/xfce4/terminal/terminalrc
    install -m 0644 "${STYLED_ETC}/bottom.toml" /etc/skel/.config/bottom/bottom.toml
    install -m 0644 "${STYLED_ETC}/btop/btop.conf" /etc/skel/.config/btop/btop.conf
    install -m 0644 "${STYLED_ETC}/btop/themes/catppuccin_mocha.theme" \
        /etc/skel/.config/btop/themes/catppuccin_mocha.theme
    cp -rf "${STYLED_ETC}/plank/dock1/launchers/." /etc/skel/.config/plank/dock1/launchers/
    for xml in xfce4-panel.xml xfwm4.xml xsettings.xml xfce4-desktop.xml; do
        install -m 0644 "/etc/xdg/xfce4/xfconf/xfce-perchannel-xml/${xml}" \
            "/etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml/${xml}"
    done

    backup_file /etc/skel/.zshrc
    install -m 0644 "${styled_dir}/config/zsh/zshrc.tpl" /etc/skel/.zshrc

    if command -v zsh >/dev/null 2>&1; then
        local zsh_path
        zsh_path="$(command -v zsh)"
        if [[ -f /etc/default/useradd ]]; then
            backup_file /etc/default/useradd
            if grep -q '^SHELL=' /etc/default/useradd; then
                sed -i "s|^SHELL=.*|SHELL=${zsh_path}|" /etc/default/useradd
            else
                printf 'SHELL=%s\n' "$zsh_path" >> /etc/default/useradd
            fi
        fi

        # Provision existing human user accounts (UID >= 1000, excluding nobody)
        local uname uid uhome ushell
        while IFS=: read -r uname _ uid _ _ uhome ushell; do
            if [[ "$uid" -ge 1000 && "$uname" != "nobody" && -d "$uhome" ]]; then
                apply_styled_to_user_home "$uname" "$uhome"
                if [[ "$ushell" == */bash || "$ushell" == */sh ]]; then
                    chsh -s "$zsh_path" "$uname" >/dev/null 2>&1 || true
                fi
            fi
        done < /etc/passwd
    fi

    fc-cache -f >/dev/null 2>&1 || true
}

verify_styled_module() {
    local f
    for f in \
        /usr/share/backgrounds/lazuli/glass-bg.png \
        "${STYLED_ETC}/picom.conf" \
        "${STYLED_ETC}/gtk.css" \
        "${STYLED_ETC}/terminalrc" \
        "${STYLED_ETC}/bottom.toml" \
        "${STYLED_ETC}/btop/btop.conf" \
        "${STYLED_ETC}/fastfetch.jsonc" \
        /usr/share/plank/themes/Lazuli-Glass/dock.theme \
        "${LAZULI_BIN_DIR}/lazuli-status-pill" \
        "${LAZULI_BIN_DIR}/rdp-app" \
        "${LAZULI_LIB_DIR}/styled-user-sync.sh" \
        /etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xfce4-panel.xml \
        /etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xfwm4.xml \
        /etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xsettings.xml \
        /etc/xdg/autostart/lazuli-picom.desktop \
        /etc/xdg/autostart/lazuli-plank.desktop \
        /etc/dconf/db/local.d/90-lazuli-plank \
        /etc/skel/.zshrc; do
        if [[ -e "$f" ]]; then
            check_pass "[styled] File exists: ${f}"
        else
            check_fail "[styled] Missing file: ${f}"
        fi
    done

    if [[ "$(systemctl get-default 2>/dev/null || true)" == "multi-user.target" ]]; then
        check_pass "[styled] Default boot target is multi-user.target (0% idle GUI)"
    else
        check_fail "[styled] Default boot target is not multi-user.target"
    fi
}

uninstall_styled_module() {
    local xml
    for xml in xfce4-panel.xml xfwm4.xml xsettings.xml xfce4-desktop.xml; do
        rm -f "/etc/xdg/xfce4/xfconf/xfce-perchannel-xml/${xml}"
        restore_backup "/etc/xdg/xfce4/xfconf/xfce-perchannel-xml/${xml}"
        rm -f "/etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml/${xml}"
    done

    restore_backup /etc/skel/.zshrc
    restore_backup /etc/default/useradd

    rm -rf "$STYLED_ETC" /usr/share/backgrounds/lazuli /usr/share/plank/themes/Lazuli-Glass /etc/skel/.config/btop
    rm -f "${LAZULI_BIN_DIR}/lazuli-status-pill" \
          "${LAZULI_BIN_DIR}/rdp-app" \
          "${LAZULI_LIB_DIR}/styled-user-sync.sh" \
          /etc/xdg/autostart/lazuli-picom.desktop \
          /etc/xdg/autostart/lazuli-plank.desktop \
          /etc/xdg/autostart/lazuli-styled-sync.desktop \
          /usr/share/applications/lazuli-system-monitor.desktop \
          /etc/dconf/db/local.d/90-lazuli-plank \
          /etc/skel/.config/gtk-3.0/gtk.css \
          /etc/skel/.config/xfce4/terminal/terminalrc \
          /etc/skel/.config/bottom/bottom.toml
    rm -rf /etc/skel/.config/plank

    if command -v dconf >/dev/null 2>&1; then
        dconf update || true
    fi

    # Revert human user shells back to /bin/bash if they were set to zsh
    if [[ -x /bin/bash ]]; then
        local uname uid uhome ushell
        while IFS=: read -r uname _ uid _ _ uhome ushell; do
            if [[ "$uid" -ge 1000 && "$uname" != "nobody" && "$ushell" == */zsh ]]; then
                chsh -s /bin/bash "$uname" >/dev/null 2>&1 || true
            fi
        done < /etc/passwd
    fi
}
