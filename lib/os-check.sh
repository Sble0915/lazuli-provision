#!/usr/bin/env bash
# OS & version check module.
# Designed so additional Ubuntu versions can be added cleanly in the future.

set -euo pipefail

check_target_os() {
    local force_os="${1:-false}"

    if [[ ! -r /etc/os-release ]]; then
        log_error "/etc/os-release not found; cannot detect OS."
        return 1
    fi

    # shellcheck source=/dev/null
    source /etc/os-release

    local detected_id="${ID:-unknown}"
    local detected_ver="${VERSION_ID:-unknown}"
    local detected_pretty="${PRETTY_NAME:-unknown}"

    log_info "Detected OS: ${detected_pretty} (ID=${detected_id}, VERSION_ID=${detected_ver})"

    if [[ "$detected_id" == "${LAZULI_TARGET_OS_ID}" && "$detected_ver" == "${LAZULI_TARGET_VERSION}" ]]; then
        export LAZULI_OS_ADAPTER="ubuntu-26.04"
        log_info "Matched supported target: ${LAZULI_OS_ADAPTER}"
        return 0
    fi

    if [[ "$force_os" == "true" ]]; then
        export LAZULI_OS_ADAPTER="ubuntu-26.04"
        log_warn "Unsupported OS (${detected_id} ${detected_ver}), continuing due to --force."
        return 0
    fi

    log_error "Unsupported OS: ${detected_id} ${detected_ver}."
    log_error "Lazuli currently targets Ubuntu ${LAZULI_TARGET_VERSION} (26.04.1 LTS)."
    log_error "Pass --force to bypass this check at your own risk."
    return 1
}
