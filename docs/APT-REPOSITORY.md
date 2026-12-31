# Repositório APT oficial do BRASIL Linux

## Escopo e estado

O repositório APT público está ativo no GitHub Pages e publica somente pacotes de personalização e integração do BRASIL Linux para Debian 13 Trixie, arquitetura amd64. **O kernel não é compilado nem distribuído pelo repositório BRASIL:** o sistema usa o metapacote oficial Debian `linux-image-amd64`, atualizado pelos repositórios Debian assinados.

A geração local está implementada em `scripts/build-apt-repository.sh`. Os metadados `InRelease` e `Release.gpg` são assinados com a chave GPG exclusiva do arquivo BRASIL; a chave pública e a fingerprint são versionadas, mas a chave privada e a senha ficam somente nos Secrets do GitHub Actions.

A URL pública é:

```text
https://brasillinuxoficial.github.io/BRASIL-LINUX/
```

## Pacotes e formato

O arquivo publica oito pacotes próprios: identidade da distribuição, política de atualizações de segurança, branding XFCE, wallpaper, integração de energia T495, política OBEX Bluetooth, chaveiro público APT BRASIL e o componente legado KDE do T495. O pacote `brasil-xfce-branding` também distribui o aplicativo gráfico **BRASIL — Relatar um problema**, seu redator de privacidade e o respectivo atalho; upgrades desse pacote atualizam o aplicativo em instalações existentes. O pacote `brasil-security-updates` instala a política `unattended-upgrades` somente para origens Debian Security, depende de `powermgmt-base` para verificar alimentação AC e não habilita reinicialização automática. A lista exata é gerada a partir de `build/brasil-*/control` pela receita única `scripts/build-brasil-packages.sh`; o pacote KDE legado pode existir no repositório sem fazer parte da sessão XFCE.

A estrutura Debian é:

```text
dists/
└── trixie/
    ├── InRelease
    ├── Release
    ├── Release.gpg
    └── main/
        └── binary-amd64/
            ├── Packages
            └── Packages.gz
pool/
└── main/
    └── *.deb
brasil-linux-archive-keyring.gpg
index.html
```

O arquivo `InRelease` contém a assinatura clara do `Release`; `Release.gpg` é a assinatura destacada de compatibilidade. O arquivo Release lista os hashes SHA-256 dos índices Packages; cada registro Packages contém os hashes dos pacotes .deb. O APT valida essa cadeia a partir da chave pública previamente instalada no computador.

## Fonte Deb822

A chave pública oficial é instalada em:

```text
/usr/share/keyrings/brasil-linux-archive-keyring.gpg
```

A fonte Deb822 configurada pela ISO e preservada pelo helper final do Calamares usa:

```text
Types: deb
URIs: https://brasillinuxoficial.github.io/BRASIL-LINUX/
Suites: trixie
Components: main
Architectures: amd64
Signed-By: /usr/share/keyrings/brasil-linux-archive-keyring.gpg
```

Não usar `trusted=yes`, `allow-insecure`, `apt-key` nem adicionar a chave BRASIL ao conjunto global de chaves confiáveis. A diretiva `Signed-By` limita a confiança deste repositório à sua chave.

## Gerar e verificar localmente

Gere os pacotes BRASIL e confira os checksums:

```bash
bash scripts/build-brasil-packages.sh build-output-packages
(cd build-output-packages && sha256sum --check SHA256SUMS)
```

Com uma chave GPG de repositório já provisionada em um GNUPGHOME isolado e o respectivo chaveiro público exportado em formato binário:

```bash
GNUPGHOME=/caminho/para/gpg-home \
  bash scripts/build-apt-repository.sh \
    build-output-packages build-output-apt \
    build/apt/brasil-linux-archive-keyring.gpg \
    FINGERPRINT_COMPLETA_DA_CHAVE
```

O construtor aceita apenas os pacotes BRASIL previstos pela receita compartilhada, verifica `SHA256SUMS`, confirma que a fingerprint corresponde à chave privada no GNUPGHOME e à chave pública fornecida, gera os índices Release e verifica as duas assinaturas. Ele não modifica as fontes APT do computador nem publica arquivos.

O teste `scripts/tests/test-build-apt-repository.sh` cria uma chave temporária, gera o repositório, executa `apt-get update` com uma fonte `file://` isolada e confirma que o APT rejeita um índice adulterado. A chave de teste nunca deve ser usada em produção.

## Criar a chave oficial

Quando for necessário provisionar ou rotacionar a chave de assinatura, execute na máquina administrativa:

```bash
bash scripts/create-apt-signing-key.sh
```

O script cria uma chave RSA de assinatura de 3072 bits, com validade limitada, em um GNUPGHOME exclusivo fora do repositório. Exporta somente a chave pública para `build/apt/brasil-linux-archive-keyring.gpg`, grava a fingerprint em `build/apt/brasil-linux-archive-keyring.fingerprint` e salva a chave privada criptografada fora do Git. Escolha uma senha forte e não vazia.

No GitHub, em Settings → Secrets and variables → Actions, configure:

- Secret `APT_REPO_SIGNING_PRIVATE_KEY`: conteúdo da exportação privada criptografada.
- Secret `APT_REPO_SIGNING_PASSPHRASE`: senha escolhida no GnuPG.
- Variable `APT_REPO_SIGNING_FINGERPRINT`: fingerprint pública exibida pelo script.

Somente o chaveiro público e a fingerprint são versionados. Nunca armazene a exportação privada, a senha ou o GNUPGHOME no Git, em issues, PRs ou artefatos.

## Publicação no GitHub Pages

O workflow `.github/workflows/publish-brasil-apt.yml` constrói e publica o repositório na branch `main`. Ele usa um container Debian Trixie, confere a identidade da chave APT, gera os pacotes BRASIL, valida os metadados assinados e publica o conteúdo pelo ambiente `github-pages`.

A publicação não ocorre em workflows de pull request. O job de build recebe somente permissão de leitura do conteúdo; o job de implantação recebe `pages: write` e `id-token: write`. A chave privada e sua senha são removidas do diretório temporário ao final do job.

Alterações distribuíveis devem incrementar a versão Debian correspondente nos arquivos `build/brasil-*/control`; não substitua silenciosamente um .deb mantendo o mesmo nome, versão e arquitetura.

Para migrar uma instalação existente com o repositório APT BRASIL já configurado e a chave pública instalada, atualize os índices e atualize o pacote de identidade:

```bash
sudo apt update
sudo apt install brasil-release
```

A versão `brasil-release 1.0.4` depende de `brasil-security-updates`. O APT instala também `unattended-upgrades` e `powermgmt-base` do Debian Trixie. O pós-instalação configura apenas as origens Debian Security e preserva uma desativação explícita das atualizações automáticas ou arquivos locais divergentes. A operação não altera o kernel, o ambiente gráfico, os aplicativos instalados nem a suite Debian.

Para atualizar o ambiente XFCE e o relator gráfico de problemas em uma instalação que já possui `brasil-xfce-branding`, use:

```bash
sudo apt update
sudo apt install --only-upgrade brasil-xfce-branding
```

O GNOME Software também deve apresentar essa atualização depois de atualizar os índices APT. Publicar uma ISO nova, por si só, não altera os pacotes APT; cada mudança destinada a instalações existentes precisa estar incluída em um `.deb` com versão Debian superior.

## Kernel

O repositório BRASIL **não publica pacotes de kernel**. O kernel e as atualizações de segurança são fornecidos exclusivamente pelos repositórios oficiais Debian, através de `linux-image-amd64`. Consulte [KERNEL.md](KERNEL.md) para a política de kernel, GRUB e Secure Boot.
