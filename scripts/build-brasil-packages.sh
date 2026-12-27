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
wallpaper_count=0
for wallpaper_svg in "$ROOT"/build/brasil-wallpaper/wallpaper/contents/images/*.svg; do
    [[ -f "$wallpaper_svg" ]] || continue
    install -m 0644 "$wallpaper_svg" \
        "$LIGHT_WALLPAPER_DEST/contents/images/$(basename "$wallpaper_svg")"
    wallpaper_count=$((wallpaper_count + 1))
done
[[ "$wallpaper_count" -eq 10 ]] || {
    echo "ERRO: o tema claro deve conter exatamente dez resoluções SVG." >&2
    exit 1
}

# Build a matching dark-theme wallpaper from the same reviewed vector artwork.
python3 - "$LIGHT_WALLPAPER_DEST" "$DARK_WALLPAPER_DEST" <<'PY'
import json
import re
import sys
from pathlib import Path

source = Path(sys.argv[1])
destination = Path(sys.argv[2])
images = destination / "contents" / "images"
images.mkdir(parents=True, exist_ok=True)

dark_gradients = {
    "paper": """<linearGradient id="paper" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0" stop-color="#071421"/><stop offset=".52" stop-color="#0b1b2c"/><stop offset="1" stop-color="#12263c"/>
    </linearGradient>""",
    "glow": """<radialGradient id="glow" cx="50%" cy="46%" r="60%">
      <stop offset="0" stop-color="#1b4566" stop-opacity=".78"/><stop offset=".72" stop-color="#14334e" stop-opacity=".55"/><stop offset="1" stop-color="#142941" stop-opacity="0"/>
    </radialGradient>""",
    "sky": """<linearGradient id="sky" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0" stop-color="#46b9e9" stop-opacity=".22"/><stop offset="1" stop-color="#a8d8f0" stop-opacity=".05"/>
    </linearGradient>""",
}
metadata = {
    "KPlugin": {
        "Name": "BRASIL Linux — Escuro",
        "Id": "BrasilLinuxDark",
        "License": "LicenseRef-BRASIL-Linux-Artwork",
        "Authors": [{"Name": "BRASIL Linux Project"}],
    }
}
(destination / "metadata.json").write_text(json.dumps(metadata, ensure_ascii=False, indent=2) + "\n")

source_files = sorted((source / "contents" / "images").glob("*.svg"))
if len(source_files) != 10:
    raise SystemExit(f"Esperadas dez variantes claras, encontradas {len(source_files)}.")

for svg_path in source_files:
    text = svg_path.read_text()
    for gradient_id, replacement in dark_gradients.items():
        pattern = rf'<(?:linear|radial)Gradient id="{gradient_id}"[\s\S]*?</(?:linear|radial)Gradient>'
        text, count = re.subn(pattern, replacement, text, count=1)
        if count != 1:
            raise SystemExit(f"Gradiente {gradient_id} ausente em {svg_path.name}.")
    text = re.sub(r"<title>[\s\S]*?</title>", "<title>BRASIL Linux — tema escuro</title>", text, count=1)
    text = re.sub(r"<desc>[\s\S]*?</desc>", "<desc>Versão para tema escuro com fundo azul-noite e detalhes verde e dourado.</desc>", text, count=1)
    text = text.replace('fill="#98b8c9" opacity=".22"', 'fill="#24415b" opacity=".42"')
    text = text.replace('fill="#09245f" font-family="DejaVu Sans, Noto Sans, sans-serif" font-size="164"',
                        'fill="#e7f0fb" font-family="DejaVu Sans, Noto Sans, sans-serif" font-size="164"')
    text = text.replace('fill="#111" font-family="DejaVu Sans, Noto Sans, sans-serif"',
                        'fill="#e3edf8" font-family="DejaVu Sans, Noto Sans, sans-serif"')
    text = text.replace('fill="#252525" font-family="DejaVu Sans, Noto Sans, sans-serif"',
                        'fill="#b2c4d8" font-family="DejaVu Sans, Noto Sans, sans-serif"')
    (images / svg_path.name).write_text(text)

if len(list(images.glob("*.svg"))) != len(source_files):
    raise SystemExit("A geração do tema escuro não preservou todas as resoluções.")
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
