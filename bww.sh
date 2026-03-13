#!/usr/bin/env bash

set -uf -o pipefail

readonly BW=$(which bw)
readonly BW_SESSION_FILE=$HOME/.bw-session

if ! which "$BW" > /dev/null; then
    echo "$BW binary not found" >&2
    exit 1
fi

function store_key {
    touch $BW_SESSION_FILE
    chmod 600 $BW_SESSION_FILE
    local KEY_ID=$(echo "$1" | keyctl padd user bw-session @u)
    keyctl timeout $KEY_ID 36000
    echo $KEY_ID > $BW_SESSION_FILE
}

function load_key {
    local KEY_ID=$(cat $BW_SESSION_FILE)
    keyctl pipe $KEY_ID
}

function unlock {
    local BW_SESSION=$("$BW" unlock --raw)
    local BW_STATUS=$?
    if [[ $BW_STATUS != 0 ]]; then
        exit $BW_STATUS
    fi
    store_key "$BW_SESSION"
}

function unlock_check {
    export BW_SESSION=$(load_key)
    if ! $("$BW" unlock --check &> /dev/null); then
        unlock
    fi
}

if [[ $# > 0 ]] && [[ "$1" == "unlock" ]]; then
    unlock
else
    unlock_check
    export BW_SESSION=$(load_key)
    "$BW" "$@"
fi
