#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SOURCE_RUNNER="$ROOT/scripts/brasil-windows-run.sh"
TMP="$(mktemp -d)"
RUNNER="$TMP/brasil-windows-run.sh"
trap 'rm -rf "$TMP"' EXIT

for command in bash realpath mktemp grep find sed; do
    command -v "$command" >/dev/null || {
        echo "Dependência ausente para o teste de compatibilidade Windows: $command" >&2
        exit 1
    }
done

FAKE_BIN="$TMP/bin"
export FAKE_BIN
HOME="$TMP/home"
export HOME
export XDG_CACHE_HOME="$HOME/cache"
export WINE_CAPTURE="$TMP/wine-arguments"
export ZENITY_CAPTURE="$TMP/zenity-arguments"
export PKEXEC_CAPTURE="$TMP/pkexec-arguments"
export ZENITY_INSTALL_DECISION="yes"
export ZENITY_EXEC_DECISION="yes"
export PKEXEC_EXIT_CODE=0
export WINE_EXIT_CODE=0
INSTALL_HELPER="$TMP/install-wine-support"
export INSTALL_HELPER
mkdir -p "$FAKE_BIN" "$HOME"

sed "s|/usr/libexec/brasil-linux/install-wine-support|$INSTALL_HELPER|g" "$SOURCE_RUNNER" >"$RUNNER"
printf '%s\n' '#!/usr/bin/env bash' 'exit 0' >"$INSTALL_HELPER"
chmod 0755 "$RUNNER" "$INSTALL_HELPER"

cat >"$FAKE_BIN/wine" <<'EOF_WINE'
#!/usr/bin/env bash
printf '%s\0' "$@" >"$WINE_CAPTURE"
printf 'simulated Wine output\n'
exit "${WINE_EXIT_CODE:-0}"
EOF_WINE

cat >"$FAKE_BIN/pkexec" <<'EOF_PKEXEC'
#!/usr/bin/env bash
printf '%s\0' "$@" >"$PKEXEC_CAPTURE"
[[ "$#" -eq 1 && "$1" == "$INSTALL_HELPER" ]] || exit 98
printf 'simulated apt update and wine installation\n'
status="${PKEXEC_EXIT_CODE:-0}"
if [[ "$status" -ne 0 ]]; then
    exit "$status"
fi
cp "$FAKE_BIN/wine.saved" "$FAKE_BIN/wine"
chmod 0755 "$FAKE_BIN/wine"
EOF_PKEXEC

cat >"$FAKE_BIN/zenity" <<'EOF_ZENITY'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$ZENITY_CAPTURE"
case "$1" in
    --question)
        case "$*" in
            *"Instalar compatibilidade"*)
                [[ "${ZENITY_INSTALL_DECISION:-yes}" == "yes" ]]
                ;;
            *)
                [[ "${ZENITY_EXEC_DECISION:-yes}" == "yes" ]]
                ;;
        esac
        ;;
    --progress)
        cat >/dev/null
        ;;
    --error|--text-info)
        exit 0
        ;;
    *)
        exit 0
        ;;
esac
EOF_ZENITY

chmod 0755 "$FAKE_BIN/wine" "$FAKE_BIN/pkexec" "$FAKE_BIN/zenity"
export PATH="$FAKE_BIN:$PATH"

EXE="$TMP/instalador de teste.exe"
MSI="$TMP/pacote de teste.msi"
touch "$EXE" "$MSI"

bash "$RUNNER" "$EXE"
mapfile -d '' -t WINE_ARGS <"$WINE_CAPTURE"
[[ "${#WINE_ARGS[@]}" -eq 1 && "${WINE_ARGS[0]}" == "$EXE" ]] || {
    echo "O arquivo .exe precisa chegar ao Wine como um único argumento, preservando espaços." >&2
    exit 1
}

rm -f "$WINE_CAPTURE"
bash "$RUNNER" "$MSI"
mapfile -d '' -t WINE_ARGS <"$WINE_CAPTURE"
[[ "${#WINE_ARGS[@]}" -eq 3 &&
    "${WINE_ARGS[0]}" == "msiexec" &&
    "${WINE_ARGS[1]}" == "/i" &&
    "${WINE_ARGS[2]}" == "$MSI" ]] || {
    echo "O arquivo .msi precisa ser aberto por wine msiexec /i, preservando espaços." >&2
    exit 1
}

rm -f "$WINE_CAPTURE"
ZENITY_EXEC_DECISION="no"
export ZENITY_EXEC_DECISION
bash "$RUNNER" "$EXE"
[[ ! -e "$WINE_CAPTURE" ]] || {
    echo "Cancelar a confirmação de execução não pode iniciar o Wine." >&2
    exit 1
}

ZENITY_EXEC_DECISION="yes"
export ZENITY_EXEC_DECISION
UNSUPPORTED="$TMP/documento.txt"
touch "$UNSUPPORTED"
if bash "$RUNNER" "$UNSUPPORTED"; then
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

mv "$FAKE_BIN/wine" "$FAKE_BIN/wine.saved"
ZENITY_INSTALL_DECISION="no"
export ZENITY_INSTALL_DECISION
rm -f "$PKEXEC_CAPTURE"
bash "$RUNNER" "$EXE"
[[ ! -e "$PKEXEC_CAPTURE" ]] || {
    echo "Cancelar a instalação não pode executar pkexec." >&2
    exit 1
}
[[ ! -e "$WINE_CAPTURE" ]] || {
    echo "Cancelar a instalação não pode executar o arquivo Windows." >&2
    exit 1
}

ZENITY_INSTALL_DECISION="yes"
export ZENITY_INSTALL_DECISION
PKEXEC_EXIT_CODE=42
export PKEXEC_EXIT_CODE
if bash "$RUNNER" "$EXE"; then
    echo "Uma falha simulada na instalação do Wine foi reportada como sucesso." >&2
    exit 1
else
    status=$?
    [[ "$status" -eq 42 ]] || {
        echo "O status da falha de instalação não foi preservado: $status." >&2
        exit 1
    }
fi
[[ -s "$PKEXEC_CAPTURE" ]]
grep -Fq -- "--text-info" "$ZENITY_CAPTURE"

PKEXEC_EXIT_CODE=0
export PKEXEC_EXIT_CODE
rm -f "$WINE_CAPTURE"
bash "$RUNNER" "$EXE"
mapfile -d '' -t WINE_ARGS <"$WINE_CAPTURE"
[[ "${#WINE_ARGS[@]}" -eq 1 && "${WINE_ARGS[0]}" == "$EXE" ]] || {
    echo "Após instalar o Wine pela interface, o arquivo .exe deve ser executado." >&2
    exit 1
}

WINE_EXIT_CODE=37
export WINE_EXIT_CODE
if bash "$RUNNER" "$EXE"; then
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

echo "Compatibilidade Windows: .exe, .msi, instalação gráfica sob demanda, cancelamento, caminhos com espaços e falhas verificados."
