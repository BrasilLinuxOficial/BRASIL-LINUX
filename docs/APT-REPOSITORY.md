# Repositório APT do BRASIL-LINUX

## Escopo

O repositório APT do BRASIL-LINUX publica pacotes de identidade e integração destinados ao **Linux Mint 27 Xfce / Ubuntu 26.04 LTS (Resolute), amd64**. O repositório não distribui kernel. Os pacotes usam o formato DEB e são instalados pelo APT, compatível com a base Mint/Ubuntu.

URL pública:
```text
https://brasillinuxoficial.github.io/BRASIL-LINUX/
```

## Suite e componentes

A suite do arquivo é `resolute`, componente `main`, arquitetura `amd64`. Não publicar pacotes Mint/Ubuntu sob uma suite Debian antiga.

A estrutura publicada é:

```text
dists/
└── resolute/
    ├── InRelease
    ├── Release
    ├── Release.gpg
    └── main/binary-amd64/
        ├── Packages
        └── Packages.gz
pool/main/*.deb
brasil-linux-archive-keyring.gpg
index.html
```

O arquivo `InRelease` e a assinatura destacada `Release.gpg` autenticam os metadados. O Release lista hashes SHA-256 dos índices e cada registro Packages contém os hashes dos pacotes. A fonte APT deve usar `Signed-By` com o chaveiro BRASIL; nunca usar `trusted=yes`, `allow-insecure` ou `apt-key`.

Exemplo Deb822:

```text
Types: deb
URIs: https://brasillinuxoficial.github.io/BRASIL-LINUX/
Suites: resolute
Components: main
Architectures: amd64
Signed-By: /usr/share/keyrings/brasil-linux-archive-keyring.gpg
```

## Construção e publicação

A lista de pacotes é gerada pela receita `scripts/build-brasil-packages.sh`. O arquivo é montado e assinado por `scripts/build-apt-repository.sh`, que deve validar checksums, fingerprint e assinaturas antes de publicar.

A chave privada e sua senha nunca devem ser versionadas nem incluídas em artefatos públicos. Somente o chaveiro público e sua fingerprint podem ficar no repositório.

Para gerar pacotes e conferir checksums:

```bash
bash scripts/build-brasil-packages.sh build-output-packages
(cd build-output-packages && sha256sum --check SHA256SUMS)
```

A publicação deve usar a suite `resolute`. Alterações distribuíveis exigem incremento de versão dos pacotes; não substituir um DEB mantendo nome, versão e arquitetura.

## Segurança e compatibilidade

O APT deve validar TLS e assinaturas. O repositório BRASIL não substitui os repositórios oficiais Mint/Ubuntu e não deve publicar pacotes de kernel. Pacotes específicos da edição Xfce não devem puxar dependências KDE/Cinnamon.
