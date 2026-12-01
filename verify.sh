#!/usr/bin/env bash
# Lazuli post-provisioning verification & health-check script.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# shellcheck source=config/defaults.env
source "${SCRIPT_DIR}/config/defaults.env"
# shellcheck source=lib/common.sh
source "${SCRIPT_DIR}/lib/common.sh"

PASS_COUNT=0
FAIL_COUNT=0

check_pass() {
    PASS_COUNT=$((PASS_COUNT + 1))
    printf '%b[PASS]%b %s\n' "$LAZULI_COLOR_GREEN" "$LAZULI_COLOR_RESET" "$*"
}

check_fail() {
    FAIL_COUNT=$((FAIL_COUNT + 1))
    printf '%b[FAIL]%b %s\n' "$LAZULI_COLOR_RED" "$LAZULI_COLOR_RESET" "$*"
}

log_step "Verifying Lazuli Provisioning"

# 1. Services
for svc in xrdp xrdp-sesman; do
    if systemctl is-active --quiet "$svc" 2>/dev/null; then
        check_pass "Service '${svc}' is active"
    else
        check_fail "Service '${svc}' is NOT active"
    fi
done

# 2. Loopback-only binding on port 3389
if ss -lntp 2>/dev/null | grep -qE "${LAZULI_RDP_BIND}:${LAZULI_RDP_PORT}[[:space:]]"; then
    check_pass "xrdp is listening on ${LAZULI_RDP_BIND}:${LAZULI_RDP_PORT}"
else
    check_fail "xrdp is NOT listening on ${LAZULI_RDP_BIND}:${LAZULI_RDP_PORT}"
fi

if ss -lntp 2>/dev/null | grep -qE "(\*|0\.0\.0\.0|\[::\]):${LAZULI_RDP_PORT}[[:space:]]"; then
    check_fail "Port ${LAZULI_RDP_PORT} is exposed on non-loopback interface!"
else
    check_pass "Port ${LAZULI_RDP_PORT} is not publicly exposed"
fi

# 3. ssl-cert group membership
if id -nG xrdp 2>/dev/null | tr ' ' '\n' | grep -qx 'ssl-cert'; then
    check_pass "User 'xrdp' is a member of 'ssl-cert'"
else
    check_fail "User 'xrdp' is NOT in group 'ssl-cert'"
fi

# 4. sesman.ini parameters
SESMAN_INI="/etc/xrdp/sesman.ini"
if [[ "$(ini_get "$SESMAN_INI" Sessions Policy 2>/dev/null || true)" == "Default" ]]; then
    check_pass "sesman.ini Policy=Default"
else
    check_fail "sesman.ini Policy is not Default"
fi

if [[ "$(ini_get "$SESMAN_INI" Sessions KillDisconnected 2>/dev/null || true)" == "true" ]]; then
    check_pass "sesman.ini KillDisconnected=true"
else
    check_fail "sesman.ini KillDisconnected is not true"
fi

if [[ "$(ini_get "$SESMAN_INI" Sessions DisconnectedTimeLimit 2>/dev/null || true)" == "${LAZULI_DISCONNECT_LIMIT}" ]]; then
    check_pass "sesman.ini DisconnectedTimeLimit=${LAZULI_DISCONNECT_LIMIT}"
else
    check_fail "sesman.ini DisconnectedTimeLimit != ${LAZULI_DISCONNECT_LIMIT}"
fi

# 5. Installed runtime & configs
for f in \
    /etc/xrdp/startwm.sh \
    "${LAZULI_LIB_DIR}/lazuli-session-runner.sh" \
    "${LAZULI_BIN_DIR}/lazuli-app" \
    "${LAZULI_ETC_DIR}/openbox-rc.xml" \
    /etc/polkit-1/rules.d/45-lazuli-xrdp.rules \
    /etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xfce4-power-manager.xml \
    /etc/profile.d/lazuli-ime.sh; do
    if [[ -e "$f" ]]; then
        check_pass "File exists: ${f}"
    else
        check_fail "Missing file: ${f}"
    fi
done

if grep -qx 'DESKTOP=.xdg/Desktop' /etc/xdg/user-dirs.defaults 2>/dev/null; then
    check_pass "XDG user directories redirected under ~/.xdg/"
else
    check_fail "XDG user directories not configured under ~/.xdg/"
fi

# 6. Packages (PipeWire xrdp audio & Korean IME/fonts)
for pkg in xfce4 xrdp xorgxrdp openbox pipewire-module-xrdp fonts-noto-cjk fcitx5-hangul; do
    if dpkg -s "$pkg" >/dev/null 2>&1; then
        check_pass "Package installed: ${pkg}"
    else
        check_fail "Package missing: ${pkg}"
    fi
done

# 7. Active profile verification (if non-minimal)
ACTIVE_PROFILE="minimal"
if [[ "${1:-}" == "--profile" && -n "${2:-}" ]]; then
    ACTIVE_PROFILE="$2"
elif [[ -r "${LAZULI_ETC_DIR}/profile" ]]; then
    ACTIVE_PROFILE="$(cat "${LAZULI_ETC_DIR}/profile")"
fi

if [[ "$ACTIVE_PROFILE" != "minimal" && -f "${SCRIPT_DIR}/profiles/${ACTIVE_PROFILE}/profile.sh" ]]; then
    # shellcheck source=/dev/null
    source "${SCRIPT_DIR}/profiles/${ACTIVE_PROFILE}/profile.sh"
    verify_profile "$SCRIPT_DIR"
fi

printf '\nVerification summary (profile=%s): %d passed, %d failed.\n' "$ACTIVE_PROFILE" "$PASS_COUNT" "$FAIL_COUNT"
[[ "$FAIL_COUNT" -eq 0 ]]
