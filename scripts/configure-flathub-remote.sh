#!/usr/bin/env bash
set -Eeuo pipefail

if [[ $# -ne 1 || ! -d "$1" ]]; then
    echo "Uso: $0 CAMINHO_DO_ROOTFS" >&2
    exit 2
fi

TARGET_ROOT="$(realpath "$1")"
FLATHUB_REPO_URL="https://dl.flathub.org/repo/flathub.flatpakrepo"
REMOTE_RELATIVE="/etc/flatpak/remotes.d/flathub.flatpakrepo"
REMOTE_FILE="$TARGET_ROOT$REMOTE_RELATIVE"
TEMP_RELATIVE="/var/tmp/flathub.flatpakrepo.$$"
TEMP_FILE="$TARGET_ROOT$TEMP_RELATIVE"

for package in flatpak plasma-discover-backend-flatpak; do
    status="$(chroot "$TARGET_ROOT" /usr/bin/dpkg-query -W -f='${Status}' "$package" 2>/dev/null || true)"
    if [[ "$status" != "install ok installed" ]]; then
        echo "ERRO: pacote obrigatório do Flatpak/Discover ausente: $package" >&2
        exit 1
    fi
done

install -d -m 0755 "$TARGET_ROOT/var/tmp" "$(dirname "$REMOTE_FILE")"
cleanup() {
    rm -f "$TEMP_FILE"
}
trap cleanup EXIT

echo "Baixando a configuração oficial assinada do repositório Flathub..."
chroot "$TARGET_ROOT" /usr/bin/curl \
    --fail --location --silent --show-error \
    --retry 5 --retry-connrefused --connect-timeout 20 --max-time 180 \
    --proto '=https' --proto-redir '=https' \
    "$FLATHUB_REPO_URL" --output "$TEMP_RELATIVE"

python3 - "$TEMP_FILE" <<'PY'
import base64
import configparser
import sys
from pathlib import Path
from urllib.parse import urlsplit

path = Path(sys.argv[1])
parser = configparser.ConfigParser(interpolation=None)
try:
    loaded = parser.read(path, encoding="utf-8")
except (OSError, UnicodeError, configparser.Error) as error:
    raise SystemExit(f"Arquivo .flatpakrepo inválido: {error}")
if not loaded or not parser.has_section("Flatpak Repo"):
    raise SystemExit("O arquivo baixado não contém a seção [Flatpak Repo].")

section = parser["Flatpak Repo"]
if section.get("Title", "").strip().lower() != "flathub":
    raise SystemExit("O arquivo .flatpakrepo não identifica o Flathub.")
url = section.get("Url", "").strip()
parsed = urlsplit(url)
if parsed.scheme != "https" or parsed.hostname != "dl.flathub.org" or parsed.path.rstrip("/") != "/repo":
    raise SystemExit("A URL do Flathub não corresponde ao endpoint HTTPS oficial.")
encoded_key = "".join(section.get("GPGKey", "").split())
try:
    public_key = base64.b64decode(encoded_key, validate=True)
except (ValueError, base64.binascii.Error) as error:
    raise SystemExit(f"A chave GPG do Flathub está ausente ou inválida: {error}")
if not public_key:
    raise SystemExit("A chave GPG do Flathub está vazia.")
PY

install -m 0644 "$TEMP_FILE" "$REMOTE_FILE"
remote_list="$(chroot "$TARGET_ROOT" /usr/bin/flatpak remotes --system --columns=name,url)"
if ! grep -Eq '(^|[[:space:]])flathub([[:space:]]|$)' <<<"$remote_list" ||
    ! grep -Fq 'https://dl.flathub.org/repo/' <<<"$remote_list"; then
    echo "ERRO: o Flathub não apareceu como repositório Flatpak system-wide." >&2
    printf '%s\n' "$remote_list" >&2
    exit 1
fi

echo "Flathub habilitado como repositório Flatpak system-wide para todos os usuários."
