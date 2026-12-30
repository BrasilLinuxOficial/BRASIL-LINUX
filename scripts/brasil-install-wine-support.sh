#!/usr/bin/env bash
set -Eeuo pipefail

if [[ "$EUID" -ne 0 ]]; then
    printf '%s\n' "Este instalador deve ser executado por pkexec." >&2
    exit 77
fi

if [[ "$#" -ne 0 ]]; then
    printf '%s\n' "Este instalador não aceita argumentos." >&2
    exit 2
fi

/usr/bin/apt-get -o APT::Update::Error-Mode=any update
/usr/bin/apt-get install --yes --no-install-recommends wine
