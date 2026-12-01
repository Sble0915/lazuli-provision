#!/usr/bin/env bash
# Lazuli "styled" profile — Design & CLI/GUI aesthetic layer.
# Kept strictly separate from core (minimal) functionality.
#
# Structure:
#   profiles/styled/lib/    - Modular installers (e.g., zsh, btm, fastfetch, XFCE themes)
#   profiles/styled/config/ - Dotfiles, colorschemes, GTK/icon/terminal configs

set -euo pipefail

STYLED_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

apply_profile() {
    local project_root="$1"
    local skip_packages="${2:-false}"

    log_step "Applying Lazuli profile: styled"

    local module
    for module in "${STYLED_DIR}/lib/"*.sh; do
        [[ -f "$module" ]] || continue
        # shellcheck source=/dev/null
        source "$module"
        if declare -F run_styled_module >/dev/null 2>&1; then
            run_styled_module "$project_root" "$STYLED_DIR" "$skip_packages"
            unset -f run_styled_module
        fi
    done

    log_info "Profile 'styled' applied."
}

verify_profile() {
    local project_root="$1"
    log_step "Verifying Lazuli profile: styled"

    local module
    for module in "${STYLED_DIR}/lib/"*.sh; do
        [[ -f "$module" ]] || continue
        # shellcheck source=/dev/null
        source "$module"
        if declare -F verify_styled_module >/dev/null 2>&1; then
            verify_styled_module "$project_root" "$STYLED_DIR"
            unset -f verify_styled_module
        fi
    done
}

uninstall_profile() {
    local project_root="$1"
    log_step "Removing Lazuli profile: styled"

    local module
    for module in "${STYLED_DIR}/lib/"*.sh; do
        [[ -f "$module" ]] || continue
        # shellcheck source=/dev/null
        source "$module"
        if declare -F uninstall_styled_module >/dev/null 2>&1; then
            uninstall_styled_module "$project_root" "$STYLED_DIR"
            unset -f uninstall_styled_module
        fi
    done

    log_info "Profile 'styled' removed."
}
