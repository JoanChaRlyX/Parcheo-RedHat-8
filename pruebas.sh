#!/bin/bash

exclude(){
    for arg in "$@"; do
        case "$arg" in
            --exclude=*) EXCLUDES+=("$arg");;
        esac
    done
}

exclude