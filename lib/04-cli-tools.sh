#!/usr/bin/env bash
# Module 04: Install Lazuli CLI wrapper (lazuli-app) and session runner.

set -euo pipefail

install_cli_tools() {
    local project_root="$1"

    log_step "Installing Lazuli CLI tools and session runner"

    install -d -m 0755 "$LAZULI_LIB_DIR" "$LAZULI_BIN_DIR"

    install -m 0755 "${project_root}/runtime/lazuli-session-runner.sh" \
        "${LAZULI_LIB_DIR}/lazuli-session-runner.sh"
    install -m 0755 "${project_root}/runtime/lazuli-app" \
        "${LAZULI_BIN_DIR}/lazuli-app"

    log_info "Installed ${LAZULI_BIN_DIR}/lazuli-app and ${LAZULI_LIB_DIR}/lazuli-session-runner.sh"
}
