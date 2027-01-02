#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

usage() {
    cat >&2 <<'EOF'
Uso:
  scripts/build-apt-repository.sh PACOTE_DIR SAIDA_DIR CHAVE_PUBLICA.gpg FINGERPRINT

Pré-requisitos:
  - PACOTE_DIR contém os pacotes .deb e SHA256SUMS gerados por build-brasil-packages.sh.
  - GNUPGHOME aponta para um diretório isolado com a chave privada de assinatura.
  - CHAVE_PUBLICA.gpg contém a chave pública correspondente.
  - FINGERPRINT é a impressão digital completa da chave principal.
EOF
}

if [[ "$#" -ne 4 ]]; then
    usage
    exit 2
fi

PACKAGE_DIR="$(cd "$1" 2>/dev/null && pwd)" || {
    echo "ERRO: diretório de pacotes inexistente: $1" >&2
    exit 1
}
OUTPUT_DIR="$2"
PUBLIC_KEYRING="$3"
SIGNING_FINGERPRINT="${4^^}"
GNUPG_HOME="${GNUPGHOME:-}"

for command in apt-ftparchive dpkg-deb gpg gpgv gzip install sha256sum awk find; do
    command -v "$command" >/dev/null || {
        echo "Dependência ausente: $command" >&2
        exit 1
    }
done

[[ -n "$GNUPG_HOME" && -d "$GNUPG_HOME" ]] || {
    echo "ERRO: GNUPGHOME deve apontar para um diretório GnuPG isolado." >&2
    exit 1
}
[[ -s "$PUBLIC_KEYRING" && -f "$PUBLIC_KEYRING" && ! -L "$PUBLIC_KEYRING" ]] || {
    echo "ERRO: chaveiro público .gpg ausente, vazio ou inválido." >&2
    exit 1
}
[[ "$SIGNING_FINGERPRINT" =~ ^[A-F0-9]{40,64}$ ]] || {
    echo "ERRO: informe a impressão digital completa da chave GPG (40 ou 64 caracteres hexadecimais)." >&2
    exit 1
}

if [[ -e "$OUTPUT_DIR" ]]; then
    [[ -d "$OUTPUT_DIR" && ! -L "$OUTPUT_DIR" ]] || {
        echo "ERRO: a saída existente precisa ser um diretório real, não um link simbólico." >&2
        exit 1
    }
    OUTPUT_DIR="$(cd "$OUTPUT_DIR" && pwd)"
else
    OUTPUT_PARENT="$(dirname "$OUTPUT_DIR")"
    mkdir -p "$OUTPUT_PARENT"
    OUTPUT_PARENT="$(cd "$OUTPUT_PARENT" && pwd)"
    OUTPUT_DIR="$OUTPUT_PARENT/$(basename "$OUTPUT_DIR")"
fi

if [[ "$OUTPUT_DIR" == "/" || "$OUTPUT_DIR" == "$ROOT" || "$OUTPUT_DIR" == "$PACKAGE_DIR" ]]; then
    echo "ERRO: diretório de saída perigoso ou igual ao diretório de pacotes." >&2
    exit 1
fi
case "$PACKAGE_DIR/" in
"$OUTPUT_DIR/"*)
    echo "ERRO: a origem não pode estar dentro da saída do repositório." >&2
    exit 1
    ;;
esac
case "$OUTPUT_DIR/" in
"$PACKAGE_DIR/"*)
    echo "ERRO: a saída não pode estar dentro do diretório de pacotes." >&2
    exit 1
    ;;
esac

# Verify that the private signing key and the public keyring are the same key.
SECRET_FINGERPRINT="$(
    gpg --batch --homedir "$GNUPG_HOME" --with-colons --list-secret-keys "$SIGNING_FINGERPRINT" |
        awk -F: '$1 == "fpr" { print toupper($10); exit }'
)"
PUBLIC_FINGERPRINT="$(
    gpg --batch --show-keys --with-colons "$PUBLIC_KEYRING" |
        awk -F: '$1 == "fpr" { print toupper($10); exit }'
)"
if [[ "$SECRET_FINGERPRINT" != "$SIGNING_FINGERPRINT" ||
    "$PUBLIC_FINGERPRINT" != "$SIGNING_FINGERPRINT" ]]; then
    echo "ERRO: impressão digital da chave privada, da chave pública e argumento não correspondem." >&2
    exit 1
fi

# Require the exact package set produced by the shared BRASIL package builder.
(
    cd "$PACKAGE_DIR"
    [[ -s SHA256SUMS ]] || {
        echo "ERRO: SHA256SUMS ausente no diretório de pacotes." >&2
        exit 1
    }
    sha256sum --check --strict SHA256SUMS
)

EXPECTED_PACKAGES=(brasil-release brasil-wallpaper brasil-xfce-branding brasil-t495-power brasil-linux-archive-keyring brasil-security-updates)
PACKAGE_FILES=("$PACKAGE_DIR"/*.deb)
if [[ "${#PACKAGE_FILES[@]}" -ne "${#EXPECTED_PACKAGES[@]}" ]]; then
    echo "ERRO: o repositório BRASIL deve conter exatamente seis pacotes." >&2
    exit 1
fi

for expected in "${EXPECTED_PACKAGES[@]}"; do
    matches=("$PACKAGE_DIR/${expected}_"*.deb)
    [[ "${#matches[@]}" -eq 1 && -s "${matches[0]}" && ! -L "${matches[0]}" ]] || {
        echo "ERRO: esperado exatamente um pacote .deb para $expected." >&2
        exit 1
    }

    package_file="${matches[0]}"
    package_name="$(dpkg-deb -f "$package_file" Package)"
    package_version="$(dpkg-deb -f "$package_file" Version)"
    package_architecture="$(dpkg-deb -f "$package_file" Architecture)"
    expected_filename="${package_name}_${package_version}_${package_architecture}.deb"

    [[ "$package_name" == "$expected" &&
        "$package_architecture" == "all" &&
        "$(basename "$package_file")" == "$expected_filename" ]] || {
        echo "ERRO: nome, versão, arquitetura ou filename inconsistente em $package_file." >&2
        exit 1
    }
done

mkdir -p "$OUTPUT_DIR"
# Rebuild only the dedicated repository tree; leave unrelated sibling files alone.
rm -rf "$OUTPUT_DIR/dists" "$OUTPUT_DIR/pool"
rm -f "$OUTPUT_DIR/index.html" "$OUTPUT_DIR/brasil-linux-archive-keyring.gpg" \
    "$OUTPUT_DIR/README" "$OUTPUT_DIR/README.md" "$OUTPUT_DIR/README.txt" \
    "$OUTPUT_DIR/readme" "$OUTPUT_DIR/readme.md" "$OUTPUT_DIR/readme.txt"
install -d -m 0755 \
    "$OUTPUT_DIR/dists/resolute/main/binary-amd64" \
    "$OUTPUT_DIR/pool/main"
install -m 0644 "$PACKAGE_DIR"/*.deb "$OUTPUT_DIR/pool/main/"
install -m 0644 "$PUBLIC_KEYRING" "$OUTPUT_DIR/brasil-linux-archive-keyring.gpg"

DIST_DIR="$OUTPUT_DIR/dists/resolute"
PACKAGE_INDEX="$DIST_DIR/main/binary-amd64/Packages"
gzip_index="$PACKAGE_INDEX.gz"

echo "Gerando índice Packages para Ubuntu Resolute amd64..."
(
    cd "$OUTPUT_DIR"
    apt-ftparchive packages pool/main >"$PACKAGE_INDEX"
)
[[ -s "$PACKAGE_INDEX" ]] || {
    echo "ERRO: apt-ftparchive produziu um índice Packages vazio." >&2
    exit 1
}
gzip -n -9c "$PACKAGE_INDEX" >"$gzip_index"

RELEASE_CONFIG="$(mktemp "${TMPDIR:-/tmp}/brasil-apt-release.XXXXXX.conf")"
trap 'rm -f "$RELEASE_CONFIG"' EXIT
cat >"$RELEASE_CONFIG" <<'EOF'
APT::FTPArchive::Release {
    Origin "BRASIL Linux";
    Label "BRASIL Linux";
    Suite "resolute";
    Codename "resolute";
    Architectures "amd64";
    Components "main";
    Description "BRASIL Linux packages for Linux Mint 27 / Ubuntu 26.04 LTS (Resolute)";
};
EOF

echo "Gerando metadados Release..."
(
    cd "$OUTPUT_DIR"
    apt-ftparchive -c "$RELEASE_CONFIG" release dists/resolute >"$DIST_DIR/Release"
)
[[ -s "$DIST_DIR/Release" ]] || {
    echo "ERRO: metadados Release não foram gerados." >&2
    exit 1
}

GPG_ARGS=(--batch --yes --homedir "$GNUPG_HOME" --local-user "$SIGNING_FINGERPRINT")
if [[ -n "${APT_REPO_GPG_PASSPHRASE_FILE:-}" ]]; then
    [[ -s "$APT_REPO_GPG_PASSPHRASE_FILE" && ! -L "$APT_REPO_GPG_PASSPHRASE_FILE" ]] || {
        echo "ERRO: arquivo de senha GPG ausente ou inválido." >&2
        exit 1
    }
    GPG_ARGS+=(--pinentry-mode loopback --passphrase-file "$APT_REPO_GPG_PASSPHRASE_FILE")
fi

echo "Assinando InRelease e Release.gpg com a chave GPG exclusiva do repositório..."
gpg "${GPG_ARGS[@]}" --digest-algo SHA256 \
    --clearsign --output "$DIST_DIR/InRelease" "$DIST_DIR/Release"
gpg "${GPG_ARGS[@]}" --digest-algo SHA256 \
    --detach-sign --output "$DIST_DIR/Release.gpg" "$DIST_DIR/Release"

echo "Verificando as duas assinaturas com o chaveiro público distribuído..."
gpgv --keyring "$OUTPUT_DIR/brasil-linux-archive-keyring.gpg" "$DIST_DIR/InRelease"
gpgv --keyring "$OUTPUT_DIR/brasil-linux-archive-keyring.gpg" \
    "$DIST_DIR/Release.gpg" "$DIST_DIR/Release"

for metadata in \
    "Origin: BRASIL Linux" \
    "Label: BRASIL Linux" \
    "Suite: resolute" \
    "Codename: resolute" \
    "Architectures: amd64" \
    "Components: main"; do
    grep -Fqx "$metadata" "$DIST_DIR/Release" || {
        echo "ERRO: campo Release ausente ou incorreto: $metadata" >&2
        exit 1
    }
done

cat >"$OUTPUT_DIR/index.html" <<EOF
<!doctype html>
<html lang="pt-BR">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>Repositório oficial BRASIL Linux</title>
</head>
<body>
  <h1>Repositório oficial BRASIL Linux</h1>
  <p>Pacotes para Linux Mint 27 / Ubuntu 26.04 LTS (Resolute), arquitetura amd64.</p>
  <p>Suite: <code>resolute</code> · Componente: <code>main</code></p>
  <p>Os metadados APT são assinados digitalmente. Configure o chaveiro
  <a href="brasil-linux-archive-keyring.gpg">brasil-linux-archive-keyring.gpg</a>
  e use o campo <code>Signed-By</code> na fonte Deb822.</p>
  <p>Fingerprint da chave de assinatura: <code>$SIGNING_FINGERPRINT</code></p>
</body>
</html>
EOF
# GitHub Pages serves static files as an unprivileged HTTP client. The restrictive
# umask used while handling signing secrets must not leave repository files at 0600.
find "$OUTPUT_DIR" -type d -exec chmod 0755 {} +
find "$OUTPUT_DIR" -type f -exec chmod 0644 {} +

echo "Repositório APT BRASIL Linux gerado e verificado em: $OUTPUT_DIR"
echo "Suite: resolute | Componente: main | Arquitetura: amd64"
