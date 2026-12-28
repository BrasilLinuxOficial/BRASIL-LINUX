#!/usr/bin/env bash
set -Eeuo pipefail

fail() {
    printf 'ERRO: limpeza do diagnóstico APT: %s\n' "$*" >&2
    exit 1
}

if [[ "$#" -ne 2 ]]; then
    fail "uso: cleanup-build-apt-diagnostics.sh --live-root|--system-root <raiz>"
fi

MODE="$1"
TARGET_ROOT="${2%/}"
[[ -n "$TARGET_ROOT" ]] || TARGET_ROOT="/"

case "$MODE" in
    --live-root)
        [[ "$TARGET_ROOT" != "/" && "$TARGET_ROOT" == /* && ! -L "$TARGET_ROOT" ]] ||
            fail "a raiz da sessão live deve ser um diretório absoluto próprio, diferente de /: $2"
        ;;
    --system-root)
        [[ "$TARGET_ROOT" == "/" || ( "$TARGET_ROOT" == /* && ! -L "$TARGET_ROOT" ) ]] ||
            fail "a raiz do sistema instalado deve ser / ou um diretório absoluto próprio: $2"
        ;;
    *)
        fail "modo desconhecido: $MODE"
        ;;
esac

if [[ "$TARGET_ROOT" == "/" ]]; then
    APT_CONFIG_ROOT="/etc/apt"
else
    APT_CONFIG_ROOT="$TARGET_ROOT/etc/apt"
fi
[[ -d "$APT_CONFIG_ROOT" && ! -L "$APT_CONFIG_ROOT" ]] ||
    fail "diretório APT da raiz selecionada ausente ou inválido: $APT_CONFIG_ROOT"

MARKER='BRASIL_BINARY_APT_POLICY_BEGIN'
declare -a matches=()
SCAN_LIST="$(mktemp)" || fail "não foi possível criar a lista temporária de verificação."
trap 'rm -f -- "$SCAN_LIST"' EXIT

if ! find "$APT_CONFIG_ROOT" -maxdepth 3 -type f -print0 >"$SCAN_LIST"; then
    fail "não foi possível examinar todos os arquivos de configuração APT."
fi

while IFS= read -r -d '' candidate; do
    if grep -Fq -- "$MARKER" "$candidate" 2>/dev/null; then
        matches+=("$candidate")
    else
        grep_status=$?
        ((grep_status == 1)) ||
            fail "não foi possível ler um arquivo de configuração APT: $candidate"
    fi
done <"$SCAN_LIST"

if ((${#matches[@]} > 1)); then
    printf 'ERRO: mais de um arquivo contém o hook de diagnóstico APT:\n' >&2
    printf ' - %s\n' "${matches[@]}" >&2
    fail "não foi possível identificar um único arquivo para remoção segura."
fi

if ((${#matches[@]} == 1)); then
    DIAGNOSTIC_FILE="${matches[0]}"
    grep -Fq 'APT::Update::Post-Invoke-Success' "$DIAGNOSTIC_FILE" ||
        fail "o marcador foi encontrado em um arquivo sem o hook APT esperado: $DIAGNOSTIC_FILE"
    grep -Fq 'apt-get -s -V' "$DIAGNOSTIC_FILE" ||
        fail "o arquivo marcado não corresponde ao diagnóstico APT conhecido: $DIAGNOSTIC_FILE"

    rm -f -- "$DIAGNOSTIC_FILE"
    [[ ! -e "$DIAGNOSTIC_FILE" && ! -L "$DIAGNOSTIC_FILE" ]] ||
        fail "não foi possível remover o hook temporário: $DIAGNOSTIC_FILE"
    printf 'Hook temporário de diagnóstico APT removido: %s\n' "${DIAGNOSTIC_FILE#"$TARGET_ROOT"}"
else
    echo "Nenhum hook de diagnóstico APT foi encontrado."
fi

if grep -R -Fq -- "$MARKER" "$APT_CONFIG_ROOT" 2>/dev/null; then
    fail "o marcador de diagnóstico APT continua presente em /etc/apt."
else
    grep_status=$?
    ((grep_status == 1)) ||
        fail "não foi possível verificar integralmente as configurações em /etc/apt."
fi

echo "Configuração APT limpa: apt update não executará o relatório BRASIL_BINARY_APT_POLICY."
