#!/usr/bin/env bash
set -Eeuo pipefail

SITE_ARG="${1:-}"
KEYRING_ARG="${2:-}"
APT_URL="${3:-https://brasillinuxoficial.github.io/BRASIL-LINUX}"

fail() {
    echo "ERRO: $*" >&2
    exit 1
}

[[ "$#" -ge 2 && "$#" -le 3 && "$EUID" -eq 0 ]] ||
    fail "Uso: $0 SITE_APT_ATUAL CHAVEIRO_BRASIL.gpg [URL_APT] (root)."

SITE="$(cd "$SITE_ARG" 2>/dev/null && pwd)" || fail "Site APT atual inexistente."
KEYRING="$(realpath -- "$KEYRING_ARG" 2>/dev/null)" || fail "Chaveiro BRASIL ausente."
[[ -s "$KEYRING" && ! -L "$KEYRING" ]] || fail "Chaveiro BRASIL inválido."
[[ -d "$SITE/pool/main" && ! -L "$SITE/pool/main" ]] || fail "Pool APT atual ausente."
[[ "$APT_URL" =~ ^https://[A-Za-z0-9./_-]+$ ]] || fail "URL APT anterior inválida."

TEMP_ROOT="$(mktemp -d /tmp/brasil-xfce-manifests.XXXXXX)"
chmod 0755 "$TEMP_ROOT"

# APT invokes its signature verifier in the _apt sandbox. Do not point
# Signed-By at the checked-out workspace: stage the already-reviewed public
# key in a readable temporary path and prove that _apt can use it.
APT_KEYRING="$TEMP_ROOT/brasil-linux-archive-keyring.gpg"
install -m 0644 -- "$KEYRING" "$APT_KEYRING"
chown root:root "$APT_KEYRING"

cleanup() {
    local status=$?
    trap - EXIT HUP INT TERM
    rm -rf --one-file-system "$TEMP_ROOT"
    exit "$status"
}
trap cleanup EXIT HUP INT TERM

echo "Verificando a publicação APT anterior para preservar manifestos usados por ISOs existentes..."
HTTP_STATUS="$(curl --silent --show-error --location \
    --connect-timeout 20 --max-time 60 \
    --proto '=https' --proto-redir '=https' \
    --output "$TEMP_ROOT/previous-InRelease" \
    --write-out '%{http_code}' \
    "$APT_URL/dists/trixie/InRelease")" ||
    fail "Não foi possível consultar o repositório APT publicado anteriormente."

case "$HTTP_STATUS" in
200) ;;
404 | 410)
    fail "O índice APT anterior não está publicado; não é seguro substituir o histórico de manifestos."
    ;;
*)
    fail "O repositório APT anterior respondeu HTTP $HTTP_STATUS; a publicação será interrompida."
    ;;
esac

APT_ROOT="$TEMP_ROOT/apt"
SOURCE_FILE="$TEMP_ROOT/brasil-linux.sources"
DOWNLOAD_DIR="$TEMP_ROOT/download"
install -d -m 0755 \
    "$APT_ROOT/lists" \
    "$APT_ROOT/cache/archives" \
    "$DOWNLOAD_DIR"
install -d -m 0700 \
    "$APT_ROOT/lists/partial" \
    "$APT_ROOT/cache/archives/partial"
chmod 1777 "$DOWNLOAD_DIR"
chown -R _apt:root "$APT_ROOT/lists" "$APT_ROOT/cache"
chmod 0755 "$APT_ROOT/lists" "$APT_ROOT/cache" "$APT_ROOT/cache/archives"

cat >"$SOURCE_FILE" <<EOF
Types: deb
URIs: $APT_URL
Suites: trixie
Components: main
Architectures: amd64
Signed-By: $APT_KEYRING
EOF
chmod 0644 "$SOURCE_FILE"

APT_OPTIONS=(
    -o "Dir::Etc::sourcelist=$SOURCE_FILE"
    -o "Dir::Etc::sourceparts=-"
    -o "Dir::State::lists=$APT_ROOT/lists"
    -o "Dir::Cache::archives=$APT_ROOT/cache/archives"
    -o "APT::Architecture=amd64"
    -o "APT::Update::Error-Mode=any"
    -o "APT::Get::AllowUnauthenticated=false"
    -o "Acquire::AllowInsecureRepositories=false"
    -o "Acquire::Retries=5"
    -o "Acquire::https::Timeout=30"
)

echo "Validando a chave pública no mesmo contexto de leitura do sandbox APT..."
runuser -u _apt -- test -r "$APT_KEYRING" ||
    fail "O usuário _apt não consegue ler o keyring público temporário."
runuser -u _apt -- gpgv --keyring "$APT_KEYRING" "$TEMP_ROOT/previous-InRelease" ||
    fail "O keyring público não autenticou o InRelease anterior no sandbox _apt."

echo "Atualizando somente o índice APT BRASIL anterior com verificação de assinatura..."
apt-get "${APT_OPTIONS[@]}" update

MADISON="$(apt-cache "${APT_OPTIONS[@]}" madison brasil-xfce-rootfs)"
mapfile -t VERSIONS < <(
    printf '%s\n' "$MADISON" |
        awk -F '|' -v repository="$APT_URL" '
            {
                version = $2
                origin = $3
                gsub(/^[[:space:]]+|[[:space:]]+$/, "", version)
                gsub(/^[[:space:]]+|[[:space:]]+$/, "", origin)
                if (version != "" && index(origin, repository) == 1) {
                    print version
                }
            }
        ' |
        sort -u
)

if [[ "${#VERSIONS[@]}" -eq 0 ]]; then
    echo "O índice APT anterior não contém manifestos de SquashFS Xfce."
    exit 0
fi

echo "Preservando ${#VERSIONS[@]} versão(ões) de manifesto já utilizadas por ISOs publicadas..."
for version in "${VERSIONS[@]}"; do
    [[ "$version" =~ ^[0-9][A-Za-z0-9.+~_-]*$ ]] ||
        fail "Versão histórica inválida no índice APT: $version."

    (
        cd "$DOWNLOAD_DIR"
        apt-get "${APT_OPTIONS[@]}" download "brasil-xfce-rootfs=$version"
    ) || fail "Não foi possível baixar o manifesto histórico Xfce $version pelo APT assinado."

    PACKAGE_FILE="$DOWNLOAD_DIR/brasil-xfce-rootfs_${version}_all.deb"
    [[ -s "$PACKAGE_FILE" && ! -L "$PACKAGE_FILE" ]] ||
        fail "Arquivo do manifesto histórico ausente para a versão $version."
    [[ "$(dpkg-deb -f "$PACKAGE_FILE" Package)" == brasil-xfce-rootfs ]] ||
        fail "Pacote histórico inesperado para a versão $version."
    [[ "$(dpkg-deb -f "$PACKAGE_FILE" Version)" == "$version" ]] ||
        fail "Versão interna do manifesto histórico diverge de $version."
    [[ "$(dpkg-deb -f "$PACKAGE_FILE" Architecture)" == all ]] ||
        fail "Manifesto histórico não é Architecture: all."

    DESTINATION="$SITE/pool/main/$(basename "$PACKAGE_FILE")"
    if [[ -e "$DESTINATION" || -L "$DESTINATION" ]]; then
        [[ -f "$DESTINATION" && ! -L "$DESTINATION" ]] ||
            fail "Destino inseguro para o manifesto histórico $version."
        cmp -s "$PACKAGE_FILE" "$DESTINATION" ||
            fail "Já existe outro arquivo para o manifesto histórico $version."
    else
        install -m 0644 "$PACKAGE_FILE" "$DESTINATION"
    fi
done

echo "Manifestos históricos Xfce preservados no pool; o índice será refeito e assinado após a nova imagem."
