#!/usr/bin/env bash
# OS & version check module.
# Designed so additional Ubuntu versions can be added cleanly in the future.

set -euo pipefail

check_target_os() {
    local force_os="${1:-false}"
    local os_release_file="${LAZULI_OS_RELEASE_FILE:-/etc/os-release}"

    if [[ ! -r "$os_release_file" ]]; then
        log_error "${os_release_file} not found; cannot detect OS."
        return 1
    fi

    # shellcheck source=/dev/null
    source "$os_release_file"

    local detected_id="${ID:-unknown}"
    local detected_ver="${VERSION_ID:-unknown}"
    local detected_pretty="${PRETTY_NAME:-unknown}"
    local supported_versions="${LAZULI_SUPPORTED_VERSIONS:-${LAZULI_TARGET_VERSION:-24.04 26.04}}"

    log_info "Detected OS: ${detected_pretty} (ID=${detected_id}, VERSION_ID=${detected_ver})"

    if [[ "$detected_id" == "${LAZULI_TARGET_OS_ID}" ]]; then
        local ver
        for ver in $supported_versions; do
            if [[ "$detected_ver" == "$ver" ]]; then
                export LAZULI_OS_ADAPTER="ubuntu-${detected_ver}"
                log_info "Matched supported target: ${LAZULI_OS_ADAPTER}"
                return 0
            fi
        done
    fi

    if [[ "$force_os" == "true" ]]; then
        export LAZULI_OS_ADAPTER="ubuntu-26.04"
        log_warn "Unsupported OS (${detected_id} ${detected_ver}), continuing due to --force."
        return 0
    fi

    log_error "Unsupported OS: ${detected_id} ${detected_ver}."
    log_error "Lazuli supports Ubuntu LTS versions: ${supported_versions} (e.g., 24.04 LTS, 26.04 LTS)."
    log_error "Pass --force to bypass this check at your own risk."
    return 1
}
