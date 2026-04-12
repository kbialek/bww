#!/usr/bin/env bash

set -uf -o pipefail

readonly BW=$(which -a bw | grep -v "$0" | head -1)
readonly BW_KEY_NAME="bw-session"
readonly SESSION_TIMEOUT=36000 # 10 hours
readonly POSTUNLOCK_DIR="$HOME/.config/bww/postunlock.d"

if [[ -z "$BW" ]]; then
    echo "Error: 'bw' binary not found in PATH." >&2
    exit 1
fi

# Function to find the existing key ID in the user keyring
get_key_id() {
    keyctl request user "$BW_KEY_NAME" @u 2>/dev/null
}

# Function to store the session key
store_key() {
    local session_raw="$1"
    # padd reads from stdin and returns the key id
    local key_id
    key_id=$(echo -n "$session_raw" | keyctl padd user "$BW_KEY_NAME" @u)
    keyctl timeout "$key_id" "$SESSION_TIMEOUT"
}

# Function to retrieve the session key
load_key() {
    local key_id
    key_id=$(get_key_id)
    if [[ -n "$key_id" ]]; then
        keyctl pipe "$key_id"
    fi
}

# Function to perform the unlock and store the result
unlock_bw() {
    local session
    local script_path
    if session=$("$BW" unlock --raw); then
        store_key "$session"
        echo "Session stored in keyring for ${SESSION_TIMEOUT}s." >&2

        # Execute any post-unlock scripts/binaries in postunlock.d if it exists
        if [[ -d "$POSTUNLOCK_DIR" ]]; then
            while IFS= read -r script; do
		script_path="$POSTUNLOCK_DIR/$script"
                [[ -n "$script_path" && -x "$script_path" ]] && {
                    echo "Executing: $script_path" >&2
                    export BW_SESSION="$session"
                    "$script_path" || true
                }
            done < <(ls -1 "$POSTUNLOCK_DIR" 2>/dev/null)
        fi
    else
        echo "Unlock failed." >&2
        exit 1
    fi
}

# --- Main Logic ---

if [[ $# == 1 ]] && [[ "${1:-}" == "unlock" ]]; then
    unlock_bw
elif [[ $# == 1 ]] && [[ "${1:-}" == "session" ]]; then
    export BW_SESSION=$(load_key)
    if ("$BW" unlock --check &> /dev/null); then
        echo "$BW_SESSION"
    else
        exit 1
    fi
elif [[ "${1:-}" == "config" ]]; then
    exec "$BW" "$@"
else
    # Try to load session; if empty, BW_SESSION will just be unset/empty
    BW_SESSION=$(load_key)
    
    # If no session found and not a status check, remind the user
    if [[ -z "$BW_SESSION" ]] && [[ "${1:-}" != "login" && "${1:-}" != "status" ]]; then
        echo "No active session. Run '$0 unlock' first." >&2
    fi

    export BW_SESSION
    exec "$BW" "$@"
fi
