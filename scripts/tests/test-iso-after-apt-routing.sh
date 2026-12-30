#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
WORKFLOW="$ROOT/.github/workflows/iso-base.yml"

[[ -s "$WORKFLOW" ]] || {
    echo "ERRO: workflow da ISO não encontrado." >&2
    exit 1
}

ROUTE_BLOCK="$(sed -n '/case "$changed_path" in/,/esac/p' "$WORKFLOW")"
[[ -n "$ROUTE_BLOCK" ]] || {
    echo "ERRO: bloco de roteamento de alterações APT não encontrado." >&2
    exit 1
}

for required in \
    'build/brasil-xfce-branding/*' \
    'scripts/generate-brasil-xfwm-theme.py' \
    'build/brasil-t495-power-kde/*'; do
    grep -Fq "$required" <<<"$ROUTE_BLOCK" || {
        echo "ERRO: alteração de pacote publicada precisa esperar a publicação APT antes da ISO: $required" >&2
        exit 1
    }
done

echo "Roteamento de publicação: a ISO aguarda o APT assinado para alterações nos pacotes BRASIL de desktop."
