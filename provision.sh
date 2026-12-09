#!/usr/bin/env bash
# Lazuli — Ubuntu 24.04 / 26.04 LTS SSH(CLI) + RDP(Single-App / XFCE) Provisioning Script
# Usage: sudo ./provision.sh [--profile minimal|styled] [--force]

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# shellcheck source=config/defaults.env
source "${SCRIPT_DIR}/config/defaults.env"
# shellcheck source=lib/common.sh
source "${SCRIPT_DIR}/lib/common.sh"
# shellcheck source=lib/os-check.sh
source "${SCRIPT_DIR}/lib/os-check.sh"
# shellcheck source=lib/01-packages.sh
source "${SCRIPT_DIR}/lib/01-packages.sh"
# shellcheck source=lib/02-xrdp-config.sh
source "${SCRIPT_DIR}/lib/02-xrdp-config.sh"
# shellcheck source=lib/03-desktop-env.sh
source "${SCRIPT_DIR}/lib/03-desktop-env.sh"
# shellcheck source=lib/04-cli-tools.sh
source "${SCRIPT_DIR}/lib/04-cli-tools.sh"

FORCE_OS="false"
SKIP_PACKAGES="false"
PROFILE="minimal"
PROFILE_ONLY="false"

usage() {
    cat <<'EOF'
Usage: sudo ./provision.sh [OPTIONS]

Options:
  --profile <name>  Select provisioning profile: minimal (default) or styled
  --profile-only    Apply only the selected profile layer (skip core minimal steps)
  --force           Bypass Ubuntu 24.04 / 26.04 LTS OS version check
  --skip-packages   Skip apt package installation (re-apply configs and runtime only)
  -h, --help        Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --profile)
            if [[ $# -lt 2 || -z "$2" ]]; then
                log_error "--profile requires a profile name (e.g., minimal, styled)."
                exit 2
            fi
            PROFILE="$2"
            shift 2
            ;;
        --profile-only)
            PROFILE_ONLY="true"
            shift
            ;;
        --force)
            FORCE_OS="true"
            shift
            ;;
        --skip-packages)
            SKIP_PACKAGES="true"
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            log_error "Unknown option: $1"
            usage >&2
            exit 2
            ;;
    esac
done

validate_profile() {
    if [[ "$PROFILE" == "minimal" ]]; then
        return 0
    fi
    local profile_script="${SCRIPT_DIR}/profiles/${PROFILE}/profile.sh"
    if [[ ! -f "$profile_script" ]]; then
        log_error "Unknown profile '${PROFILE}' (missing ${profile_script})."
        exit 2
    fi
}

main() {
    validate_profile
    require_root
    log_step "Starting Lazuli Provisioning (profile: ${PROFILE})"
    check_target_os "$FORCE_OS"

    if [[ "$PROFILE_ONLY" != "true" ]]; then
        if [[ "$SKIP_PACKAGES" != "true" ]]; then
            install_packages
        else
            log_warn "Skipping package installation (--skip-packages)."
        fi

        configure_desktop_env "$SCRIPT_DIR"
        install_cli_tools "$SCRIPT_DIR"
        configure_xrdp "$SCRIPT_DIR"
    else
        log_info "Running in --profile-only mode (core minimal steps skipped)."
    fi

    if [[ "$PROFILE" != "minimal" ]]; then
        # shellcheck source=/dev/null
        source "${SCRIPT_DIR}/profiles/${PROFILE}/profile.sh"
        apply_profile "$SCRIPT_DIR" "$SKIP_PACKAGES"
    fi

    install -d -m 0755 "$LAZULI_ETC_DIR"
    printf '%s\n' "$PROFILE" > "${LAZULI_ETC_DIR}/profile"

    log_step "Lazuli provisioning completed successfully (profile: ${PROFILE})!"
    log_info "Run 'sudo ./verify.sh' to verify services, loopback binding, and session settings."
    log_info "Connect via SSH port forwarding:"
    log_info "  ssh -L ${LAZULI_RDP_PORT}:127.0.0.1:${LAZULI_RDP_PORT} <user>@<server>"
    log_info "Then connect your RDP client to 127.0.0.1:${LAZULI_RDP_PORT}."
}

main
