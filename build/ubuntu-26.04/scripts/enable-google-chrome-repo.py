#!/usr/bin/env python3
"""Install Google's official, signature-scoped Chrome APT source in a rootfs."""

from __future__ import annotations

import argparse
import os
import subprocess
import sys
import tempfile
import urllib.request
from pathlib import Path
from urllib.parse import urlparse

KEY_URL = "https://dl.google.com/linux/linux_signing_key.pub"
KEY_FINGERPRINT = "EB4C1BFD4F042F6DDDCCEC917721F63BD38B4796"
KEY_PATH = Path("usr/share/keyrings/google-chrome.asc")
SOURCE_PATH = Path("etc/apt/sources.list.d/google-chrome.sources")
SOURCE = """Types: deb
URIs: https://dl.google.com/linux/chrome/deb/
Suites: stable
Components: main
Architectures: amd64
Signed-By: /usr/share/keyrings/google-chrome.asc
"""


def validate_key(data: bytes, gpg: str = "gpg") -> None:
    if not data or len(data) > 256_000:
        raise ValueError("A chave Google está vazia ou tem tamanho inesperado.")
    with tempfile.NamedTemporaryFile() as key_file:
        key_file.write(data)
        key_file.flush()
        result = subprocess.run(
            [gpg, "--batch", "--with-colons", "--show-keys", key_file.name],
            check=False, text=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
        )
    if result.returncode:
        raise ValueError("Não foi possível interpretar a chave OpenPGP oficial do Google.")
    fingerprints = {
        line.split(":")[9].upper()
        for line in result.stdout.splitlines()
        if line.startswith("fpr:") and len(line.split(":")) > 9
    }
    if KEY_FINGERPRINT not in fingerprints:
        raise ValueError(
            "Fingerprint primária oficial do Google não encontrada; "
            "a chave não será instalada."
        )


def install(root: Path, key_data: bytes, gpg: str = "gpg") -> None:
    validate_key(key_data, gpg)
    key = root / KEY_PATH
    source = root / SOURCE_PATH
    key.parent.mkdir(parents=True, exist_ok=True)
    source.parent.mkdir(parents=True, exist_ok=True)

    # Atomic writes prevent APT from seeing a partially downloaded key/source.
    for destination, data in ((key, key_data), (source, SOURCE.encode("utf-8"))):
        fd, temporary = tempfile.mkstemp(prefix=f".{destination.name}.", dir=destination.parent)
        try:
            with os.fdopen(fd, "wb") as stream:
                stream.write(data)
            os.chmod(temporary, 0o644)
            os.replace(temporary, destination)
        finally:
            if os.path.exists(temporary):
                os.unlink(temporary)


def self_test() -> None:
    assert KEY_URL.startswith("https://dl.google.com/")
    assert "URIs: https://dl.google.com/linux/chrome/deb/" in SOURCE
    assert "Suites: stable" in SOURCE
    assert "Components: main" in SOURCE
    assert "Architectures: amd64" in SOURCE
    assert f"Signed-By: /{KEY_PATH.as_posix()}" in SOURCE
    assert KEY_FINGERPRINT == "EB4C1BFD4F042F6DDDCCEC917721F63BD38B4796"
    print("Configuração do repositório Chrome: 6 verificações aprovadas.")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("rootfs", nargs="?", type=Path)
    parser.add_argument("--self-test", action="store_true")
    parser.add_argument("--gpg", default="gpg")
    args = parser.parse_args()

    if args.self_test:
        self_test()
    if args.rootfs is None:
        return 0 if args.self_test else parser.error("informe a raiz do rootfs")
    root = args.rootfs.resolve()
    if not root.is_dir():
        print(f"Raiz do sistema inexistente: {root}", file=sys.stderr)
        return 2

    try:
        request = urllib.request.Request(
            KEY_URL, headers={"User-Agent": "BRASIL-LINUX-build/1"}
        )
        with urllib.request.urlopen(request, timeout=30) as response:
            final_url = urlparse(response.geturl())
            if (
                final_url.scheme != "https"
                or final_url.hostname not in {"dl.google.com", "dl-ssl.google.com"}
                or final_url.path != "/linux/linux_signing_key.pub"
            ):
                raise ValueError("Redirecionamento inesperado ao obter a chave Google.")
            key_data = response.read(256_001)
        install(root, key_data, args.gpg)
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        print(f"Falha ao configurar o repositório oficial Google Chrome: {error}", file=sys.stderr)
        return 1

    print(f"Repositório oficial Google Chrome configurado em {SOURCE_PATH}.")
    print(f"Chave verificada por fingerprint e instalada em {KEY_PATH}.")
    print("O navegador não foi instalado automaticamente.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
