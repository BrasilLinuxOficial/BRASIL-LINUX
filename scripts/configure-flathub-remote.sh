#!/usr/bin/env bash
set -Eeuo pipefail

if [[ $# -ne 1 || ! -d "$1" ]]; then
    echo "Uso: $0 CAMINHO_DO_ROOTFS" >&2
    exit 2
fi

TARGET_ROOT="$(realpath -- "$1")"
FLATHUB_REPO_FILE_URL="https://dl.flathub.org/repo/flathub.flatpakrepo"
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

echo "Baixando a configuração oficial do Flathub por HTTPS..."
chroot "$TARGET_ROOT" /usr/bin/curl \
    --fail --location --silent --show-error \
    --retry 5 --retry-connrefused --connect-timeout 20 --max-time 180 \
    --proto '=https' --proto-redir '=https' \
    "$FLATHUB_REPO_FILE_URL" --output "$TEMP_RELATIVE"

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
if section.get("Title", "").strip().casefold() != "flathub":
    raise SystemExit("O arquivo .flatpakrepo não identifica o Flathub.")
url = section.get("Url", "").strip()
parsed = urlsplit(url)
if (
    parsed.scheme != "https"
    or parsed.netloc != "dl.flathub.org"
    or parsed.path.rstrip("/") != "/repo"
    or parsed.query
    or parsed.fragment
):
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
if [[ ! -s "$REMOTE_FILE" || -L "$REMOTE_FILE" ]] || ! cmp -s "$TEMP_FILE" "$REMOTE_FILE"; then
    echo "ERRO: a configuração estática do Flathub não foi instalada corretamente." >&2
    exit 1
fi

echo "Flathub pré-configurado como remoto Flatpak system-wide em $REMOTE_RELATIVE."
