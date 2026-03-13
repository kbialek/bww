#!/usr/bin/env bash

set -uf -o pipefail

readonly BW=$(which -a bw | grep -v "$0" | head -1)
readonly BW_KEY_NAME=bw-session

if ! which "$BW" > /dev/null; then
    echo "$BW binary not found" >&2
    exit 1
fi

function key_id {
    keyctl list @u | grep "user: bw-session$" | cut -d ':' -f 1
}

function store_key {
    local KEY_ID=$(echo "$1" | keyctl padd user "$BW_KEY_NAME" @u)
    keyctl timeout $KEY_ID 36000
}

function load_key {
    local KEY_ID=$(key_id)
    if [[ -z "$KEY_ID" ]]; then
        return
    fi
    keyctl pipe "$KEY_ID"
}

function unlock {
    local BW_SESSION=$("$BW" unlock --raw)
    local BW_STATUS=$?
    if [[ $BW_STATUS != 0 ]]; then
        exit $BW_STATUS
    fi
    store_key "$BW_SESSION"
}

if [[ $# == 1 ]] && [[ "$1" == "unlock" ]]; then
    unlock
else
    export BW_SESSION=$(load_key)
    "$BW" "$@"
fi
