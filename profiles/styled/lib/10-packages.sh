#!/usr/bin/env bash
# Styled Module 10: Install Glass UI & CLI aesthetic packages, Orchis-Dark-Compact theme,
# Oh My Zsh + zsh-autosuggestions, fastfetch, and bottom (btm).

set -euo pipefail

install_bottom_deb() {
    if command -v btm >/dev/null 2>&1; then
        log_info "bottom (btm) is already installed."
        return 0
    fi

    if apt-cache show btm >/dev/null 2>&1; then
        apt-get install -y --no-install-recommends btm && return 0
    fi
    if apt-cache show bottom >/dev/null 2>&1; then
        apt-get install -y --no-install-recommends bottom && return 0
    fi

    local arch deb_arch tmp_deb tag
    arch="$(dpkg --print-architecture)"
    case "$arch" in
        amd64|arm64) deb_arch="$arch" ;;
        *)
            log_warn "Unsupported architecture (${arch}) for upstream bottom .deb; skipping btm."
            return 0
            ;;
    esac

    log_info "Fetching latest bottom (btm) .deb from GitHub Releases (${deb_arch})..."
    tag="$(curl -fsSL https://api.github.com/repos/ClementTsang/bottom/releases/latest \
        | awk -F'"' '/"tag_name":/ {print $4; exit}' || true)"

    if [[ -z "$tag" ]]; then
        log_warn "Could not resolve latest bottom release tag; skipping btm."
        return 0
    fi

    local ver="${tag#v}"
    tmp_deb="$(mktemp /tmp/lazuli-bottom-XXXXXX.deb)"
    if curl -fsSL -o "$tmp_deb" \
        "https://github.com/ClementTsang/bottom/releases/download/${tag}/bottom_${ver}-1_${deb_arch}.deb" \
       || curl -fsSL -o "$tmp_deb" \
        "https://github.com/ClementTsang/bottom/releases/download/${tag}/bottom_${ver}_${deb_arch}.deb"; then
        dpkg -i "$tmp_deb" || apt-get install -f -y --no-install-recommends
        log_info "Installed bottom (btm) ${ver}."
    else
        log_warn "Failed to download bottom .deb for tag ${tag}."
    fi
    rm -f "$tmp_deb"
}

install_fastfetch_pkg() {
    if command -v fastfetch >/dev/null 2>&1; then
        log_info "fastfetch is already installed."
        return 0
    fi

    if apt-cache show fastfetch >/dev/null 2>&1; then
        apt-get install -y --no-install-recommends fastfetch && return 0
    fi

    local arch ff_arch tmp_deb
    arch="$(dpkg --print-architecture)"
    case "$arch" in
        amd64) ff_arch="amd64" ;;
        arm64) ff_arch="aarch64" ;;
        *)
            log_warn "Unsupported architecture (${arch}) for fastfetch .deb; skipping."
            return 0
            ;;
    esac

    log_info "Fetching fastfetch .deb from GitHub Releases (${ff_arch})..."
    tmp_deb="$(mktemp /tmp/lazuli-fastfetch-XXXXXX.deb)"
    if curl -fsSL -o "$tmp_deb" \
        "https://github.com/fastfetch-cli/fastfetch/releases/latest/download/fastfetch-linux-${ff_arch}.deb"; then
        dpkg -i "$tmp_deb" || apt-get install -f -y --no-install-recommends
        log_info "Installed fastfetch from upstream .deb."
    else
        log_warn "Failed to download fastfetch .deb."
    fi
    rm -f "$tmp_deb"
}

install_orchis_theme() {
    if [[ -d /usr/share/themes/Orchis-Dark-Compact ]]; then
        log_info "Orchis-Dark-Compact theme is already installed."
        return 0
    fi

    log_info "Installing Orchis-Dark-Compact GTK/XFWM4 theme to /usr/share/themes..."
    local tmp_dir
    tmp_dir="$(mktemp -d /tmp/lazuli-orchis.XXXXXX)"
    if git clone --depth=1 https://github.com/vinceliuice/Orchis-theme.git "$tmp_dir/Orchis-theme"; then
        (
            cd "$tmp_dir/Orchis-theme"
            ./install.sh --dest /usr/share/themes --theme default --color dark --size compact
        )
        log_info "Installed Orchis-Dark-Compact theme."
    else
        log_warn "Failed to clone Orchis-theme repository."
    fi
    rm -rf "$tmp_dir"
}

install_oh_my_zsh_shared() {
    local omz_dir="/usr/local/share/oh-my-zsh"
    if [[ ! -d "$omz_dir" ]]; then
        log_info "Installing shared Oh My Zsh to ${omz_dir}..."
        git clone --depth=1 https://github.com/ohmyzsh/ohmyzsh.git "$omz_dir"
    fi

    local autosug_dir="${omz_dir}/custom/plugins/zsh-autosuggestions"
    if [[ ! -d "$autosug_dir" ]]; then
        log_info "Installing zsh-autosuggestions plugin..."
        git clone --depth=1 https://github.com/zsh-users/zsh-autosuggestions.git "$autosug_dir"
    fi

    chmod -R a+rX "$omz_dir"
}

run_styled_module() {
    local _project_root="$1"
    local _styled_dir="$2"
    local skip_packages="$3"

    if [[ "$skip_packages" == "true" ]]; then
        log_info "[styled/10-packages] Skipping package & upstream downloads (--skip-packages)."
        return 0
    fi

    log_step "[styled] Installing Glass UI & CLI aesthetic packages"
    export DEBIAN_FRONTEND=noninteractive

    # Ensure universe repository is enabled on Ubuntu for plank, papirus-icon-theme, fastfetch, etc.
    if command -v add-apt-repository >/dev/null 2>&1; then
        add-apt-repository -y universe >/dev/null 2>&1 || true
    fi
    apt-get update -y

    local apt_pkgs=(
        xfce4-goodies
        xfce4-genmon-plugin
        picom
        plank
        dconf-cli
        papirus-icon-theme
        fonts-jetbrains-mono
        gtk2-engines-murrine
        gnome-themes-extra
        sassc
        zsh
        btop
        tmux
        curl
        git
        ca-certificates
    )

    apt-get install -y --no-install-recommends "${apt_pkgs[@]}"

    install_fastfetch_pkg
    install_bottom_deb
    install_orchis_theme
    install_oh_my_zsh_shared
}

verify_styled_module() {
    local pkg
    for pkg in xfce4-genmon-plugin picom plank papirus-icon-theme fonts-jetbrains-mono zsh btop; do
        if dpkg -s "$pkg" >/dev/null 2>&1; then
            check_pass "[styled] Package installed: ${pkg}"
        else
            check_fail "[styled] Package missing: ${pkg}"
        fi
    done

    for cmd in zsh btop fastfetch btm; do
        if command -v "$cmd" >/dev/null 2>&1; then
            check_pass "[styled] CLI tool available: ${cmd}"
        else
            check_fail "[styled] CLI tool missing: ${cmd}"
        fi
    done

    if [[ -d /usr/share/themes/Orchis-Dark-Compact ]]; then
        check_pass "[styled] Theme installed: Orchis-Dark-Compact"
    else
        check_fail "[styled] Theme missing: Orchis-Dark-Compact"
    fi

    if [[ -f /usr/local/share/oh-my-zsh/oh-my-zsh.sh ]]; then
        check_pass "[styled] Shared Oh My Zsh installed"
    else
        check_fail "[styled] Shared Oh My Zsh missing"
    fi
}

uninstall_styled_module() {
    rm -rf /usr/share/themes/Orchis-Dark-Compact /usr/share/themes/Orchis-Dark-Compact-*
    rm -rf /usr/local/share/oh-my-zsh
}
