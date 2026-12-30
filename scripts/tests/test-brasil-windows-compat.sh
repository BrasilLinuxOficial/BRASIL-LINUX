#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
RUNNER="$ROOT/scripts/brasil-windows-run.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

for command in bash realpath mktemp grep; do
    command -v "$command" >/dev/null || {
        echo "Dependência ausente para o teste de compatibilidade Windows: $command" >&2
        exit 1
    }
done

FAKE_BIN="$TMP/bin"
HOME="$TMP/home"
export HOME
export XDG_CACHE_HOME="$HOME/cache"
export WINE_CAPTURE="$TMP/wine-arguments"
export ZENITY_CAPTURE="$TMP/zenity-arguments"
export ZENITY_DECISION="yes"
export WINE_EXIT_CODE=0
mkdir -p "$FAKE_BIN" "$HOME"

cat >"$FAKE_BIN/wine" <<'EOF_WINE'
#!/usr/bin/env bash
printf '%s\0' "$@" >"$WINE_CAPTURE"
printf 'simulated Wine output\n'
exit "${WINE_EXIT_CODE:-0}"
EOF_WINE

cat >"$FAKE_BIN/zenity" <<'EOF_ZENITY'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$ZENITY_CAPTURE"
case "$1" in
    --question)
        [[ "${ZENITY_DECISION:-yes}" == "yes" ]]
        ;;
    --error|--text-info)
        exit 0
        ;;
    *)
        exit 0
        ;;
esac
EOF_ZENITY

chmod 0755 "$FAKE_BIN/wine" "$FAKE_BIN/zenity"
export PATH="$FAKE_BIN:$PATH"

EXE="$TMP/instalador de teste.exe"
MSI="$TMP/pacote de teste.msi"
touch "$EXE" "$MSI"

"$RUNNER" "$EXE"
mapfile -d '' -t WINE_ARGS <"$WINE_CAPTURE"
[[ "${#WINE_ARGS[@]}" -eq 1 && "${WINE_ARGS[0]}" == "$EXE" ]] || {
    echo "O arquivo .exe precisa chegar ao Wine como um único argumento, preservando espaços." >&2
    exit 1
}

rm -f "$WINE_CAPTURE"
"$RUNNER" "$MSI"
mapfile -d '' -t WINE_ARGS <"$WINE_CAPTURE"
[[ "${#WINE_ARGS[@]}" -eq 3 &&
    "${WINE_ARGS[0]}" == "msiexec" &&
    "${WINE_ARGS[1]}" == "/i" &&
    "${WINE_ARGS[2]}" == "$MSI" ]] || {
    echo "O arquivo .msi precisa ser aberto por wine msiexec /i, preservando espaços." >&2
    exit 1
}

rm -f "$WINE_CAPTURE"
ZENITY_DECISION="no"
export ZENITY_DECISION
"$RUNNER" "$EXE"
[[ ! -e "$WINE_CAPTURE" ]] || {
    echo "Cancelar a confirmação não pode iniciar o Wine." >&2
    exit 1
}

ZENITY_DECISION="yes"
export ZENITY_DECISION
UNSUPPORTED="$TMP/documento.txt"
touch "$UNSUPPORTED"
if "$RUNNER" "$UNSUPPORTED"; then
    echo "Um arquivo que não é .exe/.msi foi aceito." >&2
    exit 1
else
    status=$?
    [[ "$status" -eq 2 ]] || {
        echo "O tipo não suportado deve retornar status 2; recebeu $status." >&2
        exit 1
    }
fi
[[ ! -e "$WINE_CAPTURE" ]] || {
    echo "Um arquivo de tipo não suportado não pode chegar ao Wine." >&2
    exit 1
}

WINE_EXIT_CODE=37
export WINE_EXIT_CODE
if "$RUNNER" "$EXE"; then
    echo "Uma falha simulada do Wine foi reportada como sucesso." >&2
    exit 1
else
    status=$?
    [[ "$status" -eq 37 ]] || {
        echo "O status original de falha do Wine não foi preservado: $status." >&2
        exit 1
    }
fi
grep -Fq -- "--error" "$ZENITY_CAPTURE"
grep -Fq -- "--text-info" "$ZENITY_CAPTURE"
find "$XDG_CACHE_HOME/brasil-linux/windows-compat" -type f -name 'wine-run.*.log' -print -quit | grep -q .

echo "Compatibilidade Windows: .exe, .msi, confirmação, cancelamento, rejeição de formatos e falhas gráficas verificados."
