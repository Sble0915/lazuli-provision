#!/usr/bin/env bash
# Lazuli uninstall / configuration rollback script.
# Restores backed-up system files and removes Lazuli runtime binaries/configs.
# Installed apt packages (xfce4, xrdp, etc.) are left intact by default.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# shellcheck source=config/defaults.env
source "${SCRIPT_DIR}/config/defaults.env"
# shellcheck source=lib/common.sh
source "${SCRIPT_DIR}/lib/common.sh"

restore_backup() {
    local target="$1"
    local rel_path="${target#/}"
    local src="${LAZULI_BACKUP_DIR}/${rel_path}.orig"

    if [[ -f "$src" ]]; then
        cp -a "$src" "$target"
        log_info "Restored ${target} from ${src}"
    fi
}

main() {
    local profile_only="false"
    if [[ "${1:-}" == "--profile-only" ]]; then
        profile_only="true"
    fi

    require_root

    local active_profile="minimal"
    if [[ -r "${LAZULI_ETC_DIR}/profile" ]]; then
        active_profile="$(cat "${LAZULI_ETC_DIR}/profile")"
    fi

    if [[ "$active_profile" != "minimal" && -f "${SCRIPT_DIR}/profiles/${active_profile}/profile.sh" ]]; then
        # shellcheck source=/dev/null
        source "${SCRIPT_DIR}/profiles/${active_profile}/profile.sh"
        uninstall_profile "$SCRIPT_DIR"
        printf 'minimal\n' > "${LAZULI_ETC_DIR}/profile" 2>/dev/null || true
    fi

    if [[ "$profile_only" == "true" ]]; then
        log_info "Removed profile '${active_profile}' only; core minimal setup preserved."
        return 0
    fi

    log_step "Rolling back Lazuli configurations and removing runtime files"

    restore_backup /etc/xrdp/xrdp.ini
    restore_backup /etc/xrdp/sesman.ini
    restore_backup /etc/xrdp/startwm.sh
    restore_backup /etc/xdg/autostart/xfce4-screensaver.desktop
    restore_backup /etc/xdg/autostart/light-locker.desktop
    restore_backup /etc/xdg/user-dirs.defaults

    rm -f "${LAZULI_BIN_DIR}/lazuli-app"
    rm -rf "${LAZULI_LIB_DIR}"
    rm -rf "${LAZULI_ETC_DIR}"
    rm -f /etc/polkit-1/rules.d/45-lazuli-xrdp.rules
    rm -f /etc/profile.d/lazuli-ime.sh
    rm -f /etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xfce4-power-manager.xml
    rm -f /etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml/xfce4-power-manager.xml

    if systemctl is-active --quiet xrdp 2>/dev/null; then
        systemctl restart xrdp-sesman xrdp || true
    fi

    log_info "Lazuli runtime and configuration rollback complete."
}

main "$@"
