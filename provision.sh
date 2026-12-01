#!/usr/bin/env bash
# Lazuli — Ubuntu 26.04.1 LTS SSH(CLI) + RDP(Single-App / XFCE) Provisioning Script
# Usage: sudo ./provision.sh [--force]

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

usage() {
    cat <<'EOF'
Usage: sudo ./provision.sh [OPTIONS]

Options:
  --force          Bypass Ubuntu 26.04 OS version check
  --skip-packages  Skip apt package installation (re-apply configs and runtime only)
  -h, --help       Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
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

main() {
    require_root
    log_step "Starting Lazuli Provisioning"
    check_target_os "$FORCE_OS"

    if [[ "$SKIP_PACKAGES" != "true" ]]; then
        install_packages
    else
        log_warn "Skipping package installation (--skip-packages)."
    fi

    configure_desktop_env "$SCRIPT_DIR"
    install_cli_tools "$SCRIPT_DIR"
    configure_xrdp "$SCRIPT_DIR"

    log_step "Lazuli provisioning completed successfully!"
    log_info "Run 'sudo ./verify.sh' to verify services, loopback binding, and session settings."
    log_info "Connect via SSH port forwarding:"
    log_info "  ssh -L ${LAZULI_RDP_PORT}:127.0.0.1:${LAZULI_RDP_PORT} <user>@<server>"
    log_info "Then connect your RDP client to 127.0.0.1:${LAZULI_RDP_PORT}."
}

main
