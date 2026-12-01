#!/usr/bin/env bash
# Common helper functions for Lazuli provisioning scripts.

set -euo pipefail

LAZULI_COLOR_RED='\033[0;31m'
LAZULI_COLOR_GREEN='\033[0;32m'
LAZULI_COLOR_YELLOW='\033[0;33m'
LAZULI_COLOR_BLUE='\033[0;34m'
LAZULI_COLOR_RESET='\033[0m'

log_info()  { printf '%b[INFO]%b  %s\n' "$LAZULI_COLOR_GREEN" "$LAZULI_COLOR_RESET" "$*"; }
log_warn()  { printf '%b[WARN]%b  %s\n' "$LAZULI_COLOR_YELLOW" "$LAZULI_COLOR_RESET" "$*" >&2; }
log_error() { printf '%b[ERROR]%b %s\n' "$LAZULI_COLOR_RED" "$LAZULI_COLOR_RESET" "$*" >&2; }
log_step()  { printf '\n%b==> %s%b\n' "$LAZULI_COLOR_BLUE" "$*" "$LAZULI_COLOR_RESET"; }

require_root() {
    if [[ "${EUID:-$(id -u)}" -ne 0 ]]; then
        log_error "This script must be run as root (use sudo)."
        exit 1
    fi
}

# Create a one-time pristine backup of a system file before Lazuli modifies it.
backup_file() {
    local target="$1"
    local backup_dir="${LAZULI_BACKUP_DIR:-/var/backups/lazuli}"

    [[ -f "$target" ]] || return 0
    local rel_path="${target#/}"
    local dest="${backup_dir}/${rel_path}.orig"

    if [[ ! -f "$dest" ]]; then
        mkdir -p "$(dirname "$dest")"
        cp -a "$target" "$dest"
        log_info "Backed up ${target} -> ${dest}"
    fi
}

# Idempotently set key=value inside [section] of an INI file.
# Usage: ini_set <file> <section> <key> <value>
ini_set() {
    local file="$1"
    local section="$2"
    local key="$3"
    local value="$4"
    local tmp_file

    if [[ ! -f "$file" ]]; then
        log_error "INI file not found: ${file}"
        return 1
    fi

    tmp_file="$(mktemp "${file}.lazuli.XXXXXX")"

    awk -v target_sec="$section" -v target_key="$key" -v target_val="$value" '
    BEGIN {
        in_sec = 0
        sec_found = 0
        key_written = 0
    }
    /^[[:space:]]*\[[^]]+\][[:space:]]*$/ {
        if (in_sec && !key_written) {
            print target_key "=" target_val
            key_written = 1
        }
        sec_name = $0
        sub(/^[[:space:]]*\[/, "", sec_name)
        sub(/\][[:space:]]*$/, "", sec_name)
        if (sec_name == target_sec) {
            in_sec = 1
            sec_found = 1
        } else {
            in_sec = 0
        }
        print $0
        next
    }
    {
        if (in_sec) {
            # Match active key=value line (case-insensitive key match)
            line = $0
            if (match(line, /^[[:space:]]*[^#;[:space:]=]+[[:space:]]*=/)) {
                k = substr(line, RSTART, RLENGTH - 1)
                gsub(/^[[:space:]]+|[[:space:]]+$/, "", k)
                if (tolower(k) == tolower(target_key)) {
                    if (!key_written) {
                        print target_key "=" target_val
                        key_written = 1
                    }
                    next
                }
            }
        }
        print $0
    }
    END {
        if (!sec_found) {
            print ""
            print "[" target_sec "]"
            print target_key "=" target_val
        } else if (in_sec && !key_written) {
            print target_key "=" target_val
        }
    }
    ' "$file" > "$tmp_file"

    chmod --reference="$file" "$tmp_file" 2>/dev/null || chmod 0644 "$tmp_file"
    mv -f "$tmp_file" "$file"
}

# Read a key from an INI file under [section]. Prints value if found.
ini_get() {
    local file="$1"
    local section="$2"
    local key="$3"

    [[ -f "$file" ]] || return 1
    awk -v target_sec="$section" -v target_key="$key" '
    BEGIN { in_sec = 0 }
    /^[[:space:]]*\[[^]]+\][[:space:]]*$/ {
        sec_name = $0
        sub(/^[[:space:]]*\[/, "", sec_name)
        sub(/\][[:space:]]*$/, "", sec_name)
        in_sec = (sec_name == target_sec)
        next
    }
    in_sec && /^[[:space:]]*[^#;[:space:]=]+[[:space:]]*=/ {
        pos = index($0, "=")
        k = substr($0, 1, pos - 1)
        v = substr($0, pos + 1)
        gsub(/^[[:space:]]+|[[:space:]]+$/, "", k)
        gsub(/^[[:space:]]+|[[:space:]]+$/, "", v)
        if (tolower(k) == tolower(target_key)) {
            val = v
            found = 1
        }
    }
    END {
        if (found) {
            print val
            exit 0
        }
        exit 1
    }
    ' "$file"
}
