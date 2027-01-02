#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
BUILDER="$ROOT/build/mint-27/build-iso.sh"

fail() {
    echo "ERRO: $*" >&2
    exit 1
}

bash -n "$BUILDER"
grep -Fq 'log_apt_step "Atualizar índices APT após configurar Google Chrome" 300s' "$BUILDER" ||
    fail "Atualização APT após Chrome sem diagnóstico/limite explícito."
grep -Fq 'Acquire::Retries=2' "$BUILDER" ||
    fail "APT sem política explícita de tentativas."
grep -Fq 'Acquire::http::Timeout=30' "$BUILDER" ||
    fail "APT sem timeout HTTP."
grep -Fq 'Acquire::https::Timeout=30' "$BUILDER" ||
    fail "APT sem timeout HTTPS."
grep -Fq 'log_step "Consultar política APT do Google Chrome"' "$BUILDER" ||
    fail "Consulta da política Chrome sem marcação de duração."
grep -Fq 'log_apt_step "Simular autoremove sem alterar o rootfs" 120s' "$BUILDER" ||
    fail "Simulação autoremove sem limite explícito."
grep -Fq 'Examinar uma única vez componentes legados e arquivos Snap' "$BUILDER" ||
    fail "Varredura combinada do rootfs ausente."
[[ "$(grep -Fc 'find "$root"' "$BUILDER")" -eq 1 ]] ||
    fail "A auditoria de componentes proibidos deve usar uma única varredura find."
grep -Fq 'cp "$WORKDIR/report/installed-packages.tsv" "$WORKDIR/casper/filesystem.manifest"' "$BUILDER" ||
    fail "Manifesto Casper não reutiliza o inventário já coletado."

grep -Fq 'case "${entry##*/}" in' "$BUILDER" ||
    fail "A varredura combinada não identifica corretamente os nomes encontrados."
grep -Fq 'du -sx --block-size=1 "$ROOTFS"' "$BUILDER" ||
    fail "filesystem.size não é regenerado a partir do rootfs."
grep -Fq 'filesystem.manifest-remove' "$BUILDER" ||
    fail "A proteção do manifesto de remoção Casper foi perdida."
grep -Fq 'duração: %ss)\n' "$BUILDER" ||
    fail "A duração das etapas não é registrada."
echo "Build Mint: diagnósticos, limites APT, varredura única e inventário reutilizado validados."
