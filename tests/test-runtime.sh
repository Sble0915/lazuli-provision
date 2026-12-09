#!/usr/bin/env bash
# Automated syntax, INI helper, and runtime simulation tests for Lazuli.
# Safe to run as a non-root user without an active X11/xrdp server.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

# shellcheck source=../lib/common.sh
source "${REPO_ROOT}/lib/common.sh"

TMP_ROOT="$(mktemp -d /tmp/lazuli-test.XXXXXX)"
trap 'rm -rf "$TMP_ROOT"' EXIT

TESTS_PASSED=0
TESTS_FAILED=0

assert_eq() {
    local expected="$1"
    local actual="$2"
    local msg="$3"
    if [[ "$expected" == "$actual" ]]; then
        TESTS_PASSED=$((TESTS_PASSED + 1))
        printf '[PASS] %s\n' "$msg"
    else
        TESTS_FAILED=$((TESTS_FAILED + 1))
        printf '[FAIL] %s (expected=%q, actual=%q)\n' "$msg" "$expected" "$actual" >&2
    fi
}

assert_contains() {
    local haystack="$1"
    local needle="$2"
    local msg="$3"
    if [[ "$haystack" == *"$needle"* ]]; then
        TESTS_PASSED=$((TESTS_PASSED + 1))
        printf '[PASS] %s\n' "$msg"
    else
        TESTS_FAILED=$((TESTS_FAILED + 1))
        printf '[FAIL] %s (missing %q in %q)\n' "$msg" "$needle" "$haystack" >&2
    fi
}

log_step "1. Bash syntax check (bash -n)"
while IFS= read -r script; do
    if bash -n "$script"; then
        TESTS_PASSED=$((TESTS_PASSED + 1))
        printf '[PASS] Syntax OK: %s\n' "${script#"$REPO_ROOT"/}"
    else
        TESTS_FAILED=$((TESTS_FAILED + 1))
        printf '[FAIL] Syntax error: %s\n' "${script#"$REPO_ROOT"/}" >&2
    fi
done < <(find "$REPO_ROOT" -type f \( -name '*.sh' -o -name 'lazuli-app' \) | sort)

if command -v shellcheck >/dev/null 2>&1; then
    log_step "1b. ShellCheck static analysis"
    while IFS= read -r script; do
        if shellcheck -x "$script"; then
            TESTS_PASSED=$((TESTS_PASSED + 1))
            printf '[PASS] ShellCheck OK: %s\n' "${script#"$REPO_ROOT"/}"
        else
            TESTS_FAILED=$((TESTS_FAILED + 1))
            printf '[FAIL] ShellCheck failed: %s\n' "${script#"$REPO_ROOT"/}" >&2
        fi
    done < <(find "$REPO_ROOT" -type f \( -name '*.sh' -o -name 'lazuli-app' \) | sort)
else
    log_warn "shellcheck not installed; skipping static lint."
fi

log_step "2. Testing ini_set / ini_get idempotency"
INI_SAMPLE="${TMP_ROOT}/sesman.ini"
cat <<'EOF' > "$INI_SAMPLE"
[Globals]
DefaultWindowManager=startwm.sh

[Sessions]
Policy=UBD
KillDisconnected=false
;DisconnectedTimeLimit=0
EOF

ini_set "$INI_SAMPLE" "Sessions" "Policy" "Default"
ini_set "$INI_SAMPLE" "Sessions" "KillDisconnected" "true"
ini_set "$INI_SAMPLE" "Sessions" "DisconnectedTimeLimit" "300"
ini_set "$INI_SAMPLE" "Sessions" "DisconnectedTimeLimit" "300"

assert_eq "Default" "$(ini_get "$INI_SAMPLE" Sessions Policy)" "ini_set updates existing Policy"
assert_eq "true" "$(ini_get "$INI_SAMPLE" Sessions KillDisconnected)" "ini_set updates KillDisconnected"
assert_eq "300" "$(ini_get "$INI_SAMPLE" Sessions DisconnectedTimeLimit)" "ini_set inserts DisconnectedTimeLimit"
assert_eq "1" "$(grep -c '^DisconnectedTimeLimit=300$' "$INI_SAMPLE")" "ini_set is idempotent (no duplicates)"

log_step "3. Testing lazuli-app reservation, live log streaming, and exit code propagation"
STATE_DIR="${TMP_ROOT}/state"
MOCK_BIN="${TMP_ROOT}/bin"
mkdir -p "$STATE_DIR" "$MOCK_BIN"

# Mock openbox & startxfce4
cat <<'EOF' > "${MOCK_BIN}/mock-openbox"
#!/usr/bin/env bash
sleep 30
EOF
chmod +x "${MOCK_BIN}/mock-openbox"

cat <<'EOF' > "${MOCK_BIN}/mock-xfce"
#!/usr/bin/env bash
printf 'XFCE_STARTED\n' > "${LAZULI_TEST_MARKER}"
EOF
chmod +x "${MOCK_BIN}/mock-xfce"

# Start lazuli-app in background simulating foreground CLI waiting for RDP login
CLI_OUT="${TMP_ROOT}/cli.out"
LAZULI_STATE_DIR="$STATE_DIR" \
    "${REPO_ROOT}/runtime/lazuli-app" --timeout 10 -- \
    bash -c 'printf "HELLO_FROM_APP arg=%s\n" "$1"; exit 7' _ "space value & ok" \
    >"$CLI_OUT" 2>"${TMP_ROOT}/cli.err" &
CLI_PID=$!

# Wait for pending.env to appear
for _ in $(seq 1 20); do
    [[ -f "${STATE_DIR}/pending.env" ]] && break
    sleep 0.1
done
assert_eq "yes" "$([[ -f "${STATE_DIR}/pending.env" ]] && echo yes || echo no)" "lazuli-app creates pending.env"

# Start an unrelated CLI background process to verify process isolation
sleep 60 &
UNRELATED_CLI_PID=$!

# Simulate RDP login invoking lazuli-session-runner.sh
set +e
LAZULI_STATE_DIR="$STATE_DIR" \
LAZULI_OPENBOX_BIN="${MOCK_BIN}/mock-openbox" \
LAZULI_XFCE_BIN="${MOCK_BIN}/mock-xfce" \
DISPLAY="" \
    "${REPO_ROOT}/runtime/lazuli-session-runner.sh"
RUNNER_RC=$?

wait "$CLI_PID"
CLI_RC=$?
set -e

assert_eq "7" "$RUNNER_RC" "Session runner propagates single-app exit code (7)"
assert_eq "7" "$CLI_RC" "lazuli-app propagates single-app exit code (7)"
assert_contains "$(cat "$CLI_OUT")" "HELLO_FROM_APP arg=space value & ok" "CLI streams stdout with special-char args intact"

# Verify unrelated CLI process survived RDP session teardown
if kill -0 "$UNRELATED_CLI_PID" 2>/dev/null; then
    TESTS_PASSED=$((TESTS_PASSED + 1))
    printf '[PASS] Unrelated CLI background process survived RDP session teardown\n'
    kill "$UNRELATED_CLI_PID" 2>/dev/null || true
else
    TESTS_FAILED=$((TESTS_FAILED + 1))
    printf '[FAIL] Unrelated CLI background process was killed!\n' >&2
fi

log_step "4. Testing XFCE fallback when no reservation exists"
MARKER_FILE="${TMP_ROOT}/xfce.marker"
LAZULI_STATE_DIR="$STATE_DIR" \
LAZULI_XFCE_BIN="${MOCK_BIN}/mock-xfce" \
LAZULI_TEST_MARKER="$MARKER_FILE" \
DISPLAY="" \
    "${REPO_ROOT}/runtime/lazuli-session-runner.sh"

assert_eq "XFCE_STARTED" "$(cat "$MARKER_FILE" 2>/dev/null || true)" "Direct RDP without reservation launches XFCE"

log_step "5. Testing reservation timeout expiration"
set +e
LAZULI_STATE_DIR="$STATE_DIR" \
    "${REPO_ROOT}/runtime/lazuli-app" --timeout 1 -- true >/dev/null 2>&1
TIMEOUT_RC=$?
set -e
assert_eq "124" "$TIMEOUT_RC" "lazuli-app exits with 124 on timeout"
assert_eq "no" "$([[ -f "${STATE_DIR}/pending.env" ]] && echo yes || echo no)" "pending.env removed after timeout"

log_step "6. Testing styled profile helper scripts"
if bash -n "${REPO_ROOT}/profiles/styled/bin/lazuli-status-pill"; then
    TESTS_PASSED=$((TESTS_PASSED + 1))
    printf '[PASS] Syntax OK: profiles/styled/bin/lazuli-status-pill\n'
else
    TESTS_FAILED=$((TESTS_FAILED + 1))
    printf '[FAIL] Syntax error: profiles/styled/bin/lazuli-status-pill\n' >&2
fi

PILL_OUT="$("${REPO_ROOT}/profiles/styled/bin/lazuli-status-pill")"
assert_contains "$PILL_OUT" "<txt>  CPU " "lazuli-status-pill outputs genmon <txt> CPU metric"
assert_contains "$PILL_OUT" "<txtclick>xfce4-terminal" "lazuli-status-pill outputs genmon <txtclick> popup action"

log_step "7. Testing OS version detection (Ubuntu 24.04 & 26.04 LTS)"
# shellcheck source=../config/defaults.env
source "${REPO_ROOT}/config/defaults.env"
# shellcheck source=../lib/os-check.sh
source "${REPO_ROOT}/lib/os-check.sh"

OS_REL_24="${TMP_ROOT}/os-release-24.04"
cat <<'EOF' > "$OS_REL_24"
ID=ubuntu
VERSION_ID="24.04"
PRETTY_NAME="Ubuntu 24.04.5 LTS"
EOF

OS_REL_26="${TMP_ROOT}/os-release-26.04"
cat <<'EOF' > "$OS_REL_26"
ID=ubuntu
VERSION_ID="26.04"
PRETTY_NAME="Ubuntu 26.04.1 LTS"
EOF

OS_REL_22="${TMP_ROOT}/os-release-22.04"
cat <<'EOF' > "$OS_REL_22"
ID=ubuntu
VERSION_ID="22.04"
PRETTY_NAME="Ubuntu 22.04.5 LTS"
EOF

LAZULI_OS_RELEASE_FILE="$OS_REL_24" check_target_os false >/dev/null 2>&1
assert_eq "ubuntu-24.04" "${LAZULI_OS_ADAPTER:-}" "check_target_os accepts Ubuntu 24.04 LTS"

LAZULI_OS_RELEASE_FILE="$OS_REL_26" check_target_os false >/dev/null 2>&1
assert_eq "ubuntu-26.04" "${LAZULI_OS_ADAPTER:-}" "check_target_os accepts Ubuntu 26.04 LTS"

set +e
LAZULI_OS_RELEASE_FILE="$OS_REL_22" check_target_os false >/dev/null 2>&1
UNSUPPORTED_RC=$?
set -e
assert_eq "1" "$UNSUPPORTED_RC" "check_target_os rejects unsupported Ubuntu 22.04 without --force"

LAZULI_OS_RELEASE_FILE="$OS_REL_22" check_target_os true >/dev/null 2>&1
assert_eq "0" "$?" "check_target_os allows unsupported OS with --force"

printf '\nTest summary: %d passed, %d failed.\n' "$TESTS_PASSED" "$TESTS_FAILED"
[[ "$TESTS_FAILED" -eq 0 ]]
