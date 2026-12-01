#!/usr/bin/env bash
# First-login / one-time user synchronization for Lazuli "styled" Glass UI profile.
# Ensures existing users (not just new /etc/skel accounts) get the pill gtk.css,
# transparent terminalrc, Plank launchers, and dynamic RDP monitor wallpaper.

set -euo pipefail

STAMP_DIR="${HOME}/.local/state/lazuli"
STAMP_FILE="${STAMP_DIR}/styled-v2.applied"
STYLED_SHARE="/etc/lazuli/styled"
WALLPAPER="/usr/share/backgrounds/lazuli/glass-bg.png"

mkdir -p "$STAMP_DIR"

if [[ ! -f "$STAMP_FILE" ]]; then
    # 1. GTK-3.0 frosted-glass pill CSS
    mkdir -p "${HOME}/.config/gtk-3.0"
    if [[ -f "${STYLED_SHARE}/gtk.css" ]]; then
        cp -f "${STYLED_SHARE}/gtk.css" "${HOME}/.config/gtk-3.0/gtk.css"
    fi

    # 2. Transparent Catppuccin xfce4-terminal config
    mkdir -p "${HOME}/.config/xfce4/terminal"
    if [[ -f "${STYLED_SHARE}/terminalrc" ]]; then
        cp -f "${STYLED_SHARE}/terminalrc" "${HOME}/.config/xfce4/terminal/terminalrc"
    fi

    # 3. XFCE per-channel XML defaults (panel, xfwm4, xsettings, desktop)
    mkdir -p "${HOME}/.config/xfce4/xfconf/xfce-perchannel-xml"
    for xml in xfce4-panel.xml xfwm4.xml xsettings.xml xfce4-desktop.xml; do
        if [[ -f "/etc/xdg/xfce4/xfconf/xfce-perchannel-xml/${xml}" ]]; then
            cp -f "/etc/xdg/xfce4/xfconf/xfce-perchannel-xml/${xml}" \
                "${HOME}/.config/xfce4/xfconf/xfce-perchannel-xml/${xml}"
        fi
    done

    # 4. Plank dock1 launchers & GSettings defaults (Lazuli-Glass pill dock, 48px icons)
    if [[ -d "${STYLED_SHARE}/plank/dock1/launchers" ]]; then
        mkdir -p "${HOME}/.config/plank/dock1/launchers"
        cp -rf "${STYLED_SHARE}/plank/dock1/launchers/." "${HOME}/.config/plank/dock1/launchers/"
    fi

    if command -v gsettings >/dev/null 2>&1; then
        SCHEMA="net.launchpad.plank.dock.settings:/net/launchpad/plank/docks/dock1/"
        gsettings set "$SCHEMA" position 'left' 2>/dev/null || true
        gsettings set "$SCHEMA" theme 'Lazuli-Glass' 2>/dev/null || true
        gsettings set "$SCHEMA" icon-size 48 2>/dev/null || true
        gsettings set "$SCHEMA" show-dock-item false 2>/dev/null || true
        gsettings set "$SCHEMA" zoom-enabled true 2>/dev/null || true
        gsettings set "$SCHEMA" dock-items "['xfce4-terminal.dockitem', 'thunar.dockitem', 'lazuli-monitor.dockitem', 'xfce-settings-manager.dockitem']" 2>/dev/null || true
    fi

    # 5. Zsh template if user doesn't have a custom ~/.zshrc yet
    if [[ ! -f "${HOME}/.zshrc" && -f "/etc/skel/.zshrc" ]]; then
        cp -f "/etc/skel/.zshrc" "${HOME}/.zshrc"
    fi

    # 6. Bottom (btm) & transparent block-graph btop configs
    if [[ -f "${STYLED_SHARE}/bottom.toml" ]]; then
        mkdir -p "${HOME}/.config/bottom"
        cp -f "${STYLED_SHARE}/bottom.toml" "${HOME}/.config/bottom/bottom.toml"
    fi
    if [[ -f "${STYLED_SHARE}/btop/btop.conf" ]]; then
        mkdir -p "${HOME}/.config/btop/themes"
        cp -f "${STYLED_SHARE}/btop/btop.conf" "${HOME}/.config/btop/btop.conf"
        cp -f "${STYLED_SHARE}/btop/themes/catppuccin_mocha.theme" \
            "${HOME}/.config/btop/themes/catppuccin_mocha.theme"
    fi

    date -Iseconds > "$STAMP_FILE"

    # Reload panel, fonts, & window manager so changes apply immediately
    if command -v xfconf-query >/dev/null 2>&1; then
        xfconf-query -c xfwm4 -p /general/use_compositing -s false 2>/dev/null || true
        xfconf-query -c xfwm4 -p /general/theme -s "Orchis-Dark-Compact" 2>/dev/null || true
        xfconf-query -c xfwm4 -p /general/title_font -s "Noto Sans CJK KR Bold 11" 2>/dev/null || true
        xfconf-query -c xsettings -p /Net/ThemeName -s "Orchis-Dark-Compact" 2>/dev/null || true
        xfconf-query -c xsettings -p /Net/IconThemeName -s "Papirus-Dark" 2>/dev/null || true
        xfconf-query -c xsettings -p /Gtk/FontName -s "Noto Sans CJK KR 11" 2>/dev/null || true
        xfconf-query -c xsettings -p /Gtk/MonospaceFontName -s "JetBrains Mono 11" 2>/dev/null || true
        xfconf-query -c xfce4-panel -p /panels/panel-1/size -s 42 2>/dev/null || true
        xfconf-query -c xfce4-panel -p /panels/panel-1/icon-size -s 22 2>/dev/null || true
    fi
    xfce4-panel -r >/dev/null 2>&1 || true
fi

# Always ensure any dynamically named xorgxrdp monitor (e.g., monitorrdp0) uses the Glass wallpaper
if [[ -f "$WALLPAPER" ]] && command -v xfconf-query >/dev/null 2>&1; then
    sleep 1
    while IFS= read -r prop; do
        [[ -n "$prop" ]] || continue
        xfconf-query -c xfce4-desktop -p "$prop" -s "$WALLPAPER" 2>/dev/null || true
    done < <(xfconf-query -c xfce4-desktop -l 2>/dev/null | grep -E '/last-image$' || true)
fi
