#!/bin/bash

exclude(){
    for arg in "$@"; do
        case "$arg" in
            --exclude=*) EXCLUDES+=("$arg");;
        esac
    done
}
dnf update -y "${EXCLUDES[@]}" 2>&1 | tee "$TMP_LOG"
exclude