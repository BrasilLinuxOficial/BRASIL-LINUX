#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUTPUT_DIR="${1:-$ROOT/build-output-packages}"

if [[ "$#" -gt 1 ]]; then
    echo "Uso: $0 [diretorio-de-saida]" >&2
    exit 2
fi

for command in dpkg-deb install sha256sum awk gpg tr python3; do
    command -v "$command" >/dev/null || {
        echo "Dependência ausente: $command" >&2
        exit 1
    }
done

mkdir -p "$OUTPUT_DIR"
OUTPUT_DIR="$(cd "$OUTPUT_DIR" && pwd)"
WORK="$(mktemp -d "${TMPDIR:-/tmp}/brasil-package-build.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT

control_field() {
    local control_file="$1"
    local field="$2"
    awk -F ': ' -v wanted="$field" '$1 == wanted { print substr($0, length(wanted) + 3); exit }' "$control_file"
}

prepare_package() {
    local name="$1"
    local package_root="$WORK/$name"
    mkdir -p "$package_root/DEBIAN"
    printf '%s\n' "$package_root"
}

build_package() {
    local package_root="$1"
    local expected_name="$2"
    local control_file="$package_root/DEBIAN/control"
    local package_name version architecture package_file

    [[ -s "$control_file" ]] || {
        echo "ERRO: arquivo control ausente para $expected_name." >&2
        exit 1
    }

    package_name="$(control_field "$control_file" Package)"
    version="$(control_field "$control_file" Version)"
    architecture="$(control_field "$control_file" Architecture)"

    [[ "$package_name" == "$expected_name" ]] || {
        echo "ERRO: pacote esperado $expected_name, encontrado $package_name." >&2
        exit 1
    }
    [[ -n "$version" && "$version" =~ ^[A-Za-z0-9.+:~_-]+$ ]] || {
        echo "ERRO: versão Debian ausente ou inválida para $package_name." >&2
        exit 1
    }
    [[ "$architecture" == "all" ]] || {
        echo "ERRO: $package_name deveria ser Architecture: all, encontrado $architecture." >&2
        exit 1
    }

    package_file="$OUTPUT_DIR/${package_name}_${version}_${architecture}.deb"
    dpkg-deb --build --root-owner-group "$package_root" "$package_file" >/dev/null

    [[ "$(dpkg-deb -f "$package_file" Package)" == "$expected_name" ]] || {
        echo "ERRO: metadados internos inválidos no pacote $package_file." >&2
        exit 1
    }
    [[ "$(dpkg-deb -f "$package_file" Version)" == "$version" ]] || {
        echo "ERRO: versão interna divergente no pacote $package_file." >&2
        exit 1
    }
    [[ "$(dpkg-deb -f "$package_file" Architecture)" == "$architecture" ]] || {
        echo "ERRO: arquitetura interna divergente no pacote $package_file." >&2
        exit 1
    }

    printf '%s\n' "$package_file"
}

echo "Preparando o pacote de identidade da distribuição BRASIL..."
RELEASE_ROOT="$(prepare_package brasil-release)"
install -m 0644 "$ROOT/build/brasil-release/control" "$RELEASE_ROOT/DEBIAN/control"
install -m 0755 "$ROOT/build/brasil-release/preinst" "$RELEASE_ROOT/DEBIAN/preinst"
install -m 0755 "$ROOT/build/brasil-release/postrm" "$RELEASE_ROOT/DEBIAN/postrm"
mkdir -p "$RELEASE_ROOT/usr/lib"
install -m 0644 "$ROOT/build/brasil-release/os-release" "$RELEASE_ROOT/usr/lib/os-release"

echo "Preparando o pacote de papel de parede BRASIL Linux..."
WALLPAPER_ROOT="$(prepare_package brasil-wallpaper)"
install -m 0644 "$ROOT/build/brasil-wallpaper/control" "$WALLPAPER_ROOT/DEBIAN/control"
install -m 0755 "$ROOT/build/brasil-wallpaper/postinst" "$WALLPAPER_ROOT/DEBIAN/postinst"
install -m 0755 "$ROOT/build/brasil-wallpaper/postrm" "$WALLPAPER_ROOT/DEBIAN/postrm"
mkdir -p "$WALLPAPER_ROOT/usr/libexec" "$WALLPAPER_ROOT/etc/xdg/autostart"
install -m 0755 "$ROOT/build/brasil-wallpaper/sync-wallpaper.py" "$WALLPAPER_ROOT/usr/libexec/brasil-wallpaper-sync"
install -m 0644 "$ROOT/build/brasil-wallpaper/brasil-wallpaper-sync.desktop" "$WALLPAPER_ROOT/etc/xdg/autostart/brasil-wallpaper-sync.desktop"
LIGHT_WALLPAPER_DEST="$WALLPAPER_ROOT/usr/share/desktop-base/brasil-theme/wallpaper"
DARK_WALLPAPER_DEST="$WALLPAPER_ROOT/usr/share/wallpapers/BRASIL-Linux-Dark"
mkdir -p \
    "$WALLPAPER_ROOT/usr/share/doc/brasil-wallpaper" \
    "$LIGHT_WALLPAPER_DEST/contents/images" \
    "$DARK_WALLPAPER_DEST/contents/images"
install -m 0644 "$ROOT/build/brasil-wallpaper/copyright" \
    "$WALLPAPER_ROOT/usr/share/doc/brasil-wallpaper/copyright"
install -m 0644 "$ROOT/build/brasil-wallpaper/wallpaper/metadata.json" \
    "$LIGHT_WALLPAPER_DEST/metadata.json"
LIGHT_WALLPAPER_ASSET="$ROOT/build/brasil-wallpaper/assets/brasil-linux-claro-4k.jpg"
DARK_WALLPAPER_ASSET="$ROOT/build/brasil-wallpaper/assets/brasil-linux-noturno-4k.jpg"
for wallpaper_asset in "$LIGHT_WALLPAPER_ASSET" "$DARK_WALLPAPER_ASSET"; do
    [[ -s "$wallpaper_asset" && -f "$wallpaper_asset" && ! -L "$wallpaper_asset" ]] || {
        echo "ERRO: arquivo JPEG 4K do wallpaper ausente, vazio ou inválido: $wallpaper_asset" >&2
        exit 1
    }
done

# Validate the original artwork as 3840x2160 JPEG before packaging it.
python3 - "$LIGHT_WALLPAPER_ASSET" "$DARK_WALLPAPER_ASSET" <<'PY'
import struct
import sys
from pathlib import Path

SOF_MARKERS = {
    0xC0, 0xC1, 0xC2, 0xC3, 0xC5, 0xC6, 0xC7,
    0xC9, 0xCA, 0xCB, 0xCD, 0xCE, 0xCF,
}

def jpeg_dimensions(path: Path) -> tuple[int, int]:
    with path.open("rb") as stream:
        if stream.read(2) != b"\\xff\\xd8":
            raise SystemExit(f"Arquivo não é JPEG: {path.name}")
        while True:
            byte = stream.read(1)
            if not byte:
                break
            if byte != b"\\xff":
                continue
            marker_byte = stream.read(1)
            while marker_byte == b"\\xff":
                marker_byte = stream.read(1)
            if not marker_byte:
                break
            marker = marker_byte[0]
            if marker in (0xD8, 0xD9) or 0xD0 <= marker <= 0xD7 or marker == 0x01:
                continue
            length_data = stream.read(2)
            if len(length_data) != 2:
                break
            segment_length = struct.unpack(">H", length_data)[0]
            if segment_length < 2:
                break
            if marker in SOF_MARKERS:
                segment = stream.read(segment_length - 2)
                if len(segment) < 5:
                    break
                height, width = struct.unpack(">HH", segment[1:5])
                return width, height
            if marker == 0xDA:
                break
            stream.seek(segment_length - 2, 1)
    raise SystemExit(f"Não foi possível validar as dimensões JPEG: {path.name}")

for filename in sys.argv[1:]:
    path = Path(filename)
    if jpeg_dimensions(path) != (3840, 2160):
        raise SystemExit(f"Wallpaper deve ter resolução 3840x2160: {path.name}")
PY

# Use the supplied 4K photographs as the only default image in each theme.
# Plasma scales this source image to the current display resolution.
install -m 0644 "$LIGHT_WALLPAPER_ASSET" "$LIGHT_WALLPAPER_DEST/contents/images/3840x2160.jpg"
install -m 0644 "$DARK_WALLPAPER_ASSET" "$DARK_WALLPAPER_DEST/contents/images/3840x2160.jpg"
python3 - "$DARK_WALLPAPER_DEST/metadata.json" <<'PY'
import json
import sys
from pathlib import Path

metadata = {
    "KPlugin": {
        "Name": "BRASIL Linux — Escuro",
        "Id": "BrasilLinuxDark",
        "License": "LicenseRef-BRASIL-Linux-Artwork",
        "Authors": [{"Name": "BRASIL Linux Project"}],
    }
}
Path(sys.argv[1]).write_text(json.dumps(metadata, ensure_ascii=False, indent=2) + "\\n")
PY

echo "Preparando o pacote Debian de integração de energia do ThinkPad T495..."
T495_ROOT="$(prepare_package brasil-t495-power)"
install -m 0644 "$ROOT/build/brasil-t495-power/control" "$T495_ROOT/DEBIAN/control"
install -m 0755 "$ROOT/build/brasil-t495-power/postinst" "$T495_ROOT/DEBIAN/postinst"
install -m 0755 "$ROOT/build/brasil-t495-power/prerm" "$T495_ROOT/DEBIAN/prerm"
install -m 0755 "$ROOT/build/brasil-t495-power/postrm" "$T495_ROOT/DEBIAN/postrm"
mkdir -p \
    "$T495_ROOT/usr/libexec" \
    "$T495_ROOT/usr/lib/systemd/system" \
    "$T495_ROOT/usr/share/applications"
install -m 0755 "$ROOT/scripts/blackstar-t495-power.py" "$T495_ROOT/usr/libexec/brasil-t495-power"
install -m 0644 "$ROOT/build/brasil-t495-power/systemd/brasil-t495-amdgpu-dpm-default.service" \
    "$T495_ROOT/usr/lib/systemd/system/brasil-t495-amdgpu-dpm-default.service"
install -m 0644 "$ROOT/build/brasil-t495-power/desktop/blackstar-t495-power.desktop" \
    "$T495_ROOT/usr/share/applications/blackstar-t495-power.desktop"

echo "Preparando o pacote de chave pública do repositório APT BRASIL Linux..."
APT_KEYRING_ROOT="$(prepare_package brasil-linux-archive-keyring)"
install -m 0644 "$ROOT/build/brasil-linux-archive-keyring/control" "$APT_KEYRING_ROOT/DEBIAN/control"
mkdir -p "$APT_KEYRING_ROOT/usr/share/keyrings"
PUBLIC_KEYRING="$ROOT/build/apt/brasil-linux-archive-keyring.gpg"
FINGERPRINT_FILE="$ROOT/build/apt/brasil-linux-archive-keyring.fingerprint"
[[ -s "$PUBLIC_KEYRING" && ! -L "$PUBLIC_KEYRING" ]] || {
    echo "ERRO: chave pública APT ausente, vazia ou inválida." >&2
    exit 1
}
[[ -s "$FINGERPRINT_FILE" && ! -L "$FINGERPRINT_FILE" ]] || {
    echo "ERRO: fingerprint pública APT ausente, vazia ou inválida." >&2
    exit 1
}
EXPECTED_FINGERPRINT="$(tr -d '[:space:]' <"$FINGERPRINT_FILE")"
ACTUAL_FINGERPRINT="$(
    gpg --batch --show-keys --with-colons "$PUBLIC_KEYRING" |
        awk -F: '$1 == "fpr" { print toupper($10); exit }'
)"
[[ "$EXPECTED_FINGERPRINT" =~ ^[A-F0-9]{40}$ &&
    "$ACTUAL_FINGERPRINT" == "$EXPECTED_FINGERPRINT" ]] || {
    echo "ERRO: a chave pública APT não corresponde à fingerprint fixada no repositório." >&2
    exit 1
}
install -m 0644 "$PUBLIC_KEYRING" \
    "$APT_KEYRING_ROOT/usr/share/keyrings/brasil-linux-archive-keyring.gpg"

# Remove only previous versions of these four packages; never touch other
# artifacts that may share an output directory.
rm -f "$OUTPUT_DIR"/brasil-release_*.deb \
    "$OUTPUT_DIR"/brasil-wallpaper_*.deb \
    "$OUTPUT_DIR"/brasil-t495-power_*.deb \
    "$OUTPUT_DIR"/brasil-linux-archive-keyring_*.deb

PACKAGE_FILES=()
PACKAGE_FILES+=("$(build_package "$RELEASE_ROOT" brasil-release)")
PACKAGE_FILES+=("$(build_package "$WALLPAPER_ROOT" brasil-wallpaper)")
PACKAGE_FILES+=("$(build_package "$T495_ROOT" brasil-t495-power)")
PACKAGE_FILES+=("$(build_package "$APT_KEYRING_ROOT" brasil-linux-archive-keyring)")

(
    cd "$OUTPUT_DIR"
    basenames=()
    for package_file in "${PACKAGE_FILES[@]}"; do
        basenames+=("$(basename "$package_file")")
    done
    sha256sum "${basenames[@]}" >SHA256SUMS
)

[[ "$(find "$OUTPUT_DIR" -maxdepth 1 -type f -name 'brasil-*.deb' | wc -l)" -eq 4 ]] || {
    echo "ERRO: o conjunto deve conter exatamente os quatro pacotes próprios do BRASIL Linux." >&2
    exit 1
}

echo "Pacotes BRASIL Linux construídos e verificados:"
printf ' - %s\n' "${PACKAGE_FILES[@]}"
echo "SHA256SUMS: $OUTPUT_DIR/SHA256SUMS"
