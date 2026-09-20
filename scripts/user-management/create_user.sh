#!/usr/bin/env bash
#
# create_user.sh
# ----------------------------------------------------------------------------
# Purpose : Create a new local Linux user with sane defaults, validation,
#           and logging — the kind of repeatable, auditable process a
#           sysadmin would actually want instead of a bare `useradd`.
#
# Usage   : sudo ./create_user.sh <username> [--admin] [--shell /bin/bash]
#
# Notes   : - Must be run as root (or via sudo).
#           - Logs every action to /var/log/create_user.log for audit trail.
#           - Generates a temporary password and forces change on first login.
# ----------------------------------------------------------------------------

set -euo pipefail

LOG_FILE="/var/log/create_user.log"
DEFAULT_SHELL="/bin/bash"

log() {
    local msg="$1"
    echo "$(date '+%Y-%m-%d %H:%M:%S') - ${msg}" | tee -a "$LOG_FILE"
}

usage() {
    echo "Usage: $0 <username> [--admin] [--shell /path/to/shell]"
    echo
    echo "  --admin           Add user to sudo group"
    echo "  --shell <path>    Set a custom login shell (default: ${DEFAULT_SHELL})"
    exit 1
}

# ---- Argument parsing -------------------------------------------------------
if [[ $# -lt 1 ]]; then
    usage
fi

USERNAME="$1"
shift

IS_ADMIN=false
SHELL_PATH="$DEFAULT_SHELL"

while [[ $# -gt 0 ]]; do
    case "$1" in
        --admin)
            IS_ADMIN=true
            shift
            ;;
        --shell)
            SHELL_PATH="${2:-}"
            if [[ -z "$SHELL_PATH" ]]; then
                echo "Error: --shell requires a path argument." >&2
                exit 1
            fi
            shift 2
            ;;
        *)
            echo "Unknown option: $1" >&2
            usage
            ;;
    esac
done

# ---- Pre-flight checks -------------------------------------------------------
if [[ "$EUID" -ne 0 ]]; then
    echo "Error: This script must be run as root (try: sudo $0 ...)" >&2
    exit 1
fi

if [[ ! "$USERNAME" =~ ^[a-z_][a-z0-9_-]{0,31}$ ]]; then
    echo "Error: '$USERNAME' is not a valid Linux username." >&2
    exit 1
fi

if id "$USERNAME" &>/dev/null; then
    echo "Error: User '$USERNAME' already exists." >&2
    exit 1
fi

if [[ ! -x "$SHELL_PATH" ]]; then
    echo "Error: Shell '$SHELL_PATH' does not exist or is not executable." >&2
    exit 1
fi

# ---- Create the user ---------------------------------------------------------
log "Creating user '${USERNAME}' (admin=${IS_ADMIN}, shell=${SHELL_PATH})"

useradd -m -s "$SHELL_PATH" "$USERNAME"

# Generate a random temporary password
TEMP_PASSWORD=$(tr -dc 'A-Za-z0-9!@#$%^&*' < /dev/urandom | head -c 16)
echo "${USERNAME}:${TEMP_PASSWORD}" | chpasswd

# Force password change on first login
chage -d 0 "$USERNAME"

if [[ "$IS_ADMIN" == true ]]; then
    usermod -aG sudo "$USERNAME"
    log "Added '${USERNAME}' to sudo group"
fi

log "User '${USERNAME}' created successfully"

# ---- Output summary -----------------------------------------------------------
echo
echo "-------------------------------------------"
echo " User created: ${USERNAME}"
echo " Temp password: ${TEMP_PASSWORD}"
echo " Shell: ${SHELL_PATH}"
echo " Admin: ${IS_ADMIN}"
echo " User must change password at next login."
echo "-------------------------------------------"
