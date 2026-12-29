#!/usr/bin/env bash
set -Eeuo pipefail
PROFILE="${1:-}"
TARGET_ROOT_INPUT="${2:-}"
BRASIL_REPOSITORY="https://brasillinuxoficial.github.io/BRASIL-LINUX"
BRASIL_KEYRING="/usr/share/keyrings/brasil-linux-archive-keyring.gpg"
VERSION_FILE="/usr/share/brasil-linux/xfce-rootfs-version"
SELECTED_IMAGE="/run/calamares/selected-rootfs.squashfs"
TEMP_ROOT="" TEMP_LINK="" IMAGE_PART="" FINAL_IMAGE="" READY=false
fail() {
    echo "ERRO: $*" >&2
    exit 1
}
cleanup() {
    local status=$?
    trap - EXIT HUP INT TERM
    [[ -z "$TEMP_LINK" ]] || rm -f -- "$TEMP_LINK"
    [[ -z "$TEMP_ROOT" ]] || rm -rf --one-file-system "$TEMP_ROOT"
    [[ -z "$IMAGE_PART" ]] || rm -f -- "$IMAGE_PART"
    if [[ "$READY" != true && -n "$FINAL_IMAGE" ]]; then rm -f -- "$FINAL_IMAGE"; fi
    exit "$status"
}
trap cleanup EXIT HUP INT TERM
[[ "$EUID" -eq 0 ]] || fail "A preparação do destino precisa ser executada como root."
[[ "$PROFILE" == kde || "$PROFILE" == xfce ]] || fail "Perfil inválido: $PROFILE."
[[ -n "$TARGET_ROOT_INPUT" && -d "$TARGET_ROOT_INPUT" && ! -L "$TARGET_ROOT_INPUT" ]] || fail "Raiz do destino inválida."
TARGET_ROOT="$(realpath -- "$TARGET_ROOT_INPUT")"
[[ "$TARGET_ROOT" != "/" ]] || fail "O destino não pode ser a raiz do Live."
command -v mountpoint >/dev/null 2>&1 || fail "mountpoint ausente."
mountpoint -q "$TARGET_ROOT" || fail "A partição raiz não está montada."

# KDE is copied from the ISO. This branch must remain independent from APT/network.
MEDIA_ROOT=""
for candidate in /run/live/medium /lib/live/mount/medium /run/initramfs/live; do
    if [[ -s "$candidate/live/filesystem.squashfs" ]]; then
        MEDIA_ROOT="$candidate"
        break
    fi
done
[[ -n "$MEDIA_ROOT" ]] || fail "Imagem Live não encontrada na mídia."
install -d -m 0700 /run/calamares
TEMP_LINK="/run/calamares/.selected-rootfs.squashfs.$$"
if [[ "$PROFILE" == kde ]]; then
    SOURCE_IMAGE="$MEDIA_ROOT/live/filesystem.squashfs"
    [[ -s "$SOURCE_IMAGE" && ! -L "$SOURCE_IMAGE" ]] || fail "Imagem KDE ausente ou inválida."
    [[ ! -e "$SELECTED_IMAGE" && ! -L "$SELECTED_IMAGE" ]] || fail "Já existe imagem selecionada nesta sessão."
    ln -s "$SOURCE_IMAGE" "$TEMP_LINK"
    mv -Tf "$TEMP_LINK" "$SELECTED_IMAGE"
    TEMP_LINK="" READY=true
    trap - EXIT HUP INT TERM
    echo "Perfil KDE: instalação offline pela imagem Plasma incluída na ISO."
    exit 0
fi

# Only Xfce needs network utilities, signed APT metadata and its prebuilt image.
for command in findmnt apt-get apt-cache curl dpkg-deb sha256sum python3 unsquashfs df stat; do
    command -v "$command" >/dev/null 2>&1 || fail "Ferramenta necessária ao Xfce ausente: $command."
done
[[ -s "$BRASIL_KEYRING" && ! -L "$BRASIL_KEYRING" ]] || fail "Chave pública APT BRASIL ausente."
[[ -s "$VERSION_FILE" && ! -L "$VERSION_FILE" ]] || fail "Versão Xfce não registrada nesta ISO."
EXPECTED_VERSION="$(tr -d '\r\n' <"$VERSION_FILE")"
[[ "$EXPECTED_VERSION" =~ ^[0-9][A-Za-z0-9.+~_-]*$ ]] || fail "Versão Xfce inválida."
[[ "$(dpkg --print-architecture)" == amd64 ]] || fail "SquashFS Xfce disponível somente para amd64."
[[ ! -e "$SELECTED_IMAGE" && ! -L "$SELECTED_IMAGE" ]] || fail "Já existe imagem selecionada nesta sessão."
if [[ -s "$TARGET_ROOT/var/lib/dpkg/status" || -e "$TARGET_ROOT/etc/os-release" ]]; then
    fail "O destino contém um sistema instalado. Formate a partição raiz ou escolha outra."
fi
mapfile -t TARGET_SUBMOUNTS < <(findmnt -rn -o TARGET | awk -v root="$TARGET_ROOT/" 'index($0,root)==1')
for entry in "$TARGET_ROOT"/* "$TARGET_ROOT"/.[!.]* "$TARGET_ROOT"/..?*; do
    [[ -e "$entry" || -L "$entry" ]] || continue
    [[ "$(basename "$entry")" == lost+found ]] && continue
    allowed=false
    for mount_target in "${TARGET_SUBMOUNTS[@]}"; do
        case "$mount_target" in "$entry" | "$entry"/*) allowed=true ;; esac
    done
    [[ "$allowed" == true ]] || fail "A partição raiz contém dados fora dos pontos de montagem. Formate-a ou escolha outra."
done

TEMP_ROOT="$(mktemp -d /run/calamares/xfce-download.XXXXXX)"
chmod 0755 "$TEMP_ROOT"
APT_ROOT="$TEMP_ROOT/apt"
SOURCE_FILE="$TEMP_ROOT/brasil-linux.sources"
DOWNLOAD_DIR="$TEMP_ROOT/download"
MANIFEST_ROOT="$TEMP_ROOT/manifest"
install -d -m 0755 "$APT_ROOT/lists" "$APT_ROOT/cache/archives" "$MANIFEST_ROOT"
install -d -m 0700 "$APT_ROOT/lists/partial" "$APT_ROOT/cache/archives/partial"
install -d -m 1777 "$DOWNLOAD_DIR"
chown -R _apt:root "$APT_ROOT/lists" "$APT_ROOT/cache"
chmod 0755 "$APT_ROOT/lists" "$APT_ROOT/cache" "$APT_ROOT/cache/archives"
cat >"$SOURCE_FILE" <<EOF
Types: deb
URIs: $BRASIL_REPOSITORY
Suites: trixie
Components: main
Architectures: amd64
Signed-By: $BRASIL_KEYRING
EOF
chmod 0644 "$SOURCE_FILE"
APT_OPTIONS=(
    -o "Dir::Etc::sourcelist=$SOURCE_FILE"
    -o "Dir::Etc::sourceparts=-"
    -o "Dir::State::lists=$APT_ROOT/lists"
    -o "Dir::Cache::archives=$APT_ROOT/cache/archives"
    -o "APT::Architecture=amd64"
    -o "APT::Update::Error-Mode=any"
    -o "Acquire::Retries=5"
    -o "Acquire::https::Timeout=30"
    -o "Acquire::ForceIPv4=true"
)
echo "Consultando o repositório APT BRASIL assinado..."
apt-get "${APT_OPTIONS[@]}" update || fail "Não foi possível acessar o APT BRASIL. Verifique a conexão."
POLICY="$(apt-cache "${APT_OPTIONS[@]}" policy brasil-xfce-rootfs 2>&1)" || fail "Falha ao consultar a política APT Xfce."
if ! printf '%s\n' "$POLICY" | grep -Fq "$BRASIL_REPOSITORY"; then
    printf '%s\n' "$POLICY" >&2
    fail "O manifesto Xfce não está disponível no APT BRASIL assinado."
fi
VERSIONS="$(apt-cache "${APT_OPTIONS[@]}" madison brasil-xfce-rootfs 2>&1)" ||
    fail "Não foi possível consultar as versões publicadas do manifesto Xfce."
if ! printf '%s\n' "$VERSIONS" | awk -F '|' -v requested="$EXPECTED_VERSION" -v repository="$BRASIL_REPOSITORY" '
    {
        version = $2
        origin = $3
        gsub(/^[[:space:]]+|[[:space:]]+$/, "", version)
        gsub(/^[[:space:]]+|[[:space:]]+$/, "", origin)
        if (version == requested && index(origin, repository) == 1) {
            found = 1
        }
    }
    END { exit !found }
'; then
    printf '%s\n' "$VERSIONS" >&2
    fail "A versão $EXPECTED_VERSION fixada por esta ISO não está mais disponível no APT BRASIL."
fi
(
    cd "$DOWNLOAD_DIR"
    apt-get "${APT_OPTIONS[@]}" download "brasil-xfce-rootfs=$EXPECTED_VERSION"
) || fail "Falha ao baixar o manifesto Xfce autenticado pelo APT."
chmod 0755 "$DOWNLOAD_DIR"
MANIFEST_DEB="$DOWNLOAD_DIR/brasil-xfce-rootfs_${EXPECTED_VERSION}_all.deb"
[[ -s "$MANIFEST_DEB" && ! -L "$MANIFEST_DEB" ]] || fail "Pacote-manifest Xfce ausente."
[[ "$(dpkg-deb -f "$MANIFEST_DEB" Package)" == brasil-xfce-rootfs ]] || fail "Pacote APT inesperado."
[[ "$(dpkg-deb -f "$MANIFEST_DEB" Version)" == "$EXPECTED_VERSION" ]] || fail "Versão do manifesto diverge da ISO."
[[ "$(dpkg-deb -f "$MANIFEST_DEB" Architecture)" == all ]] || fail "Manifesto não é Architecture: all."
dpkg-deb --extract "$MANIFEST_DEB" "$MANIFEST_ROOT"
MANIFEST_FILE="$MANIFEST_ROOT/usr/share/brasil-linux/xfce-rootfs.manifest"
[[ -s "$MANIFEST_FILE" && ! -L "$MANIFEST_FILE" ]] || fail "Manifesto da imagem Xfce ausente."

VALUES="$(
    python3 - "$MANIFEST_FILE" "$EXPECTED_VERSION" <<'PY'
import re,sys
from pathlib import Path
path,expected=sys.argv[1:]
d={}
for line in Path(path).read_text(encoding="utf-8").splitlines():
    if not line or "=" not in line: raise SystemExit("Linha inválida no manifesto.")
    k,v=line.split("=",1)
    if k in d: raise SystemExit("Campo duplicado: "+k)
    d[k]=v
required={"format","version","architecture","asset","sha256","size","expanded_size","url","source_commit"}
if set(d)!=required: raise SystemExit("Campos ausentes/inesperados no manifesto.")
v=d["version"]; asset=f"brasil-xfce-rootfs_{v}_amd64.squashfs"; tag=f"brasil-xfce-rootfs-{v}"
url=f"https://github.com/BrasilLinuxOficial/BRASIL-LINUX/releases/download/{tag}/{asset}"
if d["format"]!="1" or v!=expected or d["architecture"]!="amd64": raise SystemExit("Versão/formato/arquitetura incompatível.")
if d["asset"]!=asset or d["url"]!=url: raise SystemExit("URL/nome do asset fora do padrão.")
if not re.fullmatch(r"[a-f0-9]{64}",d["sha256"]): raise SystemExit("SHA-256 inválido.")
if not d["size"].isdigit() or not 0<int(d["size"])<1900000000: raise SystemExit("Tamanho compacto inválido.")
if not d["expanded_size"].isdigit() or int(d["expanded_size"])<=0: raise SystemExit("Tamanho expandido inválido.")
if d["source_commit"]!="local" and not re.fullmatch(r"[a-f0-9]{40}",d["source_commit"]): raise SystemExit("Commit de origem inválido.")
for k in ("url","sha256","size","expanded_size","asset"): print(d[k])
PY
)" || fail "Manifesto Xfce não passou na validação."
ROOTFS_URL="$(printf '%s\n' "$VALUES" | sed -n '1p')"
EXPECTED_SHA256="$(printf '%s\n' "$VALUES" | sed -n '2p')"
EXPECTED_SIZE="$(printf '%s\n' "$VALUES" | sed -n '3p')"
EXPANDED_SIZE="$(printf '%s\n' "$VALUES" | sed -n '4p')"
ASSET_NAME="$(printf '%s\n' "$VALUES" | sed -n '5p')"
[[ -n "$ROOTFS_URL" && -n "$EXPECTED_SHA256" && -n "$EXPECTED_SIZE" && -n "$EXPANDED_SIZE" && -n "$ASSET_NAME" ]] || fail "Manifesto incompleto."

AVAILABLE_BYTES="$(df -PB1 "$TARGET_ROOT" | awk 'NR==2 {print $4}')"
[[ "$AVAILABLE_BYTES" =~ ^[0-9]+$ ]] || fail "Não foi possível verificar espaço livre."
REQUIRED_BYTES=$((EXPECTED_SIZE + EXPANDED_SIZE + 536870912))
((AVAILABLE_BYTES >= REQUIRED_BYTES)) || fail "Espaço insuficiente: a partição precisa do tamanho compactado, do sistema expandido e de 512 MiB livres adicionais."

CANDIDATE_IMAGE_PART="$TARGET_ROOT/.brasil-xfce-rootfs-${EXPECTED_VERSION}.squashfs.part"
CANDIDATE_FINAL_IMAGE="$TARGET_ROOT/.brasil-xfce-rootfs-${EXPECTED_VERSION}.squashfs"
for path in "$CANDIDATE_IMAGE_PART" "$CANDIDATE_FINAL_IMAGE"; do
    [[ ! -L "$path" && ! -d "$path" && ! -e "$path" ]] || fail "Arquivo temporário Xfce já existe ou o caminho é inseguro."
done
IMAGE_PART="$CANDIDATE_IMAGE_PART"
FINAL_IMAGE="$CANDIDATE_FINAL_IMAGE"
echo "Baixando o SquashFS Xfce pré-construído diretamente para o destino..."
curl --fail --location --silent --show-error --retry 5 --retry-all-errors \
    --connect-timeout 30 --max-time 7200 --proto '=https' --proto-redir '=https' \
    "$ROOTFS_URL" --output "$IMAGE_PART" || fail "Falha no download Xfce. Verifique a conexão."
ACTUAL_SIZE="$(stat -c '%s' "$IMAGE_PART")"
[[ "$ACTUAL_SIZE" == "$EXPECTED_SIZE" ]] || fail "Tamanho do SquashFS diverge do manifesto."
ACTUAL_SHA256="$(sha256sum "$IMAGE_PART" | awk '{print $1}')"
[[ "$ACTUAL_SHA256" == "$EXPECTED_SHA256" ]] || fail "SHA-256 do SquashFS não confere."
unsquashfs -s "$IMAGE_PART" >/dev/null || fail "O arquivo baixado não é SquashFS válido."
mv -- "$IMAGE_PART" "$FINAL_IMAGE"
IMAGE_PART=""
ln -s "$FINAL_IMAGE" "$TEMP_LINK"
mv -Tf "$TEMP_LINK" "$SELECTED_IMAGE"
TEMP_LINK="" READY=true
rm -rf --one-file-system "$TEMP_ROOT"
TEMP_ROOT=""
trap - EXIT HUP INT TERM
echo "Imagem Xfce autenticada e pronta. O Calamares fará somente a extração pelo unpackfs."
