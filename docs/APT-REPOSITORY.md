# Repositório APT do BRASIL-LINUX

## Escopo e endereço

O repositório APT publica os pacotes próprios do **BRASIL-LINUX 27 Xfce**, destinado ao Linux Mint 27 Xfce / Ubuntu 26.04 LTS (Resolute), arquitetura amd64.

Endereço público do repositório APT no GitHub Pages:

```text
https://brasillinuxoficial.github.io/BRASIL-LINUX/
```

O GitHub Pages deste repositório deve usar **GitHub Actions** como fonte de implantação. O workflow publica o repositório APT diretamente na raiz deste endereço; não é uma página institucional nem uma publicação do README.

## Suite e estrutura

- Suite: `resolute`
- Componente: `main`
- Arquitetura: `amd64`
- Formato: DEB/APT
- Não distribui kernel nem pacotes Debian.

Estrutura publicada:

```text
dists/resolute/
  InRelease
  Release
  Release.gpg
  main/binary-amd64/Packages
  main/binary-amd64/Packages.gz
pool/main/*.deb
brasil-linux-archive-keyring.gpg
index.html
```

O arquivo `InRelease` e a assinatura destacada `Release.gpg` autenticam os metadados. O Release contém hashes SHA-256 dos índices e os registros Packages contêm hashes dos pacotes. Clientes devem usar `Signed-By`; nunca usar `trusted=yes`, `allow-insecure` ou `apt-key`.

## Publicação automática

O workflow `.github/workflows/publish-apt-repository.yml` gera os seis pacotes a partir dos fontes versionados, verifica os checksums, monta os índices APT, assina os metadados e publica o diretório no GitHub Pages.

A publicação é independente da compilação da ISO. Ela é acionada manualmente ou quando um arquivo que integra os pacotes publicados muda na branch `main`. Alterações apenas documentais ou no workflow da ISO não publicam pacotes nem recompilam a ISO.

### Configuração necessária no GitHub

Antes da primeira publicação, um administrador do repositório deve:

1. Em **Settings → Pages**, selecionar **GitHub Actions** como Build and deployment source.
2. Cadastrar o secret `APT_REPO_SIGNING_PRIVATE_KEY` com o conteúdo integral da exportação privada ASCII-armored criada por `scripts/create-apt-signing-key.sh`.
3. Cadastrar o secret `APT_REPO_SIGNING_PASSPHRASE` com a senha dessa chave.
4. Cadastrar a variável `APT_REPO_SIGNING_FINGERPRINT` com a fingerprint primária de 40 caracteres, igual a `build/apt/brasil-linux-archive-keyring.fingerprint`.
5. Confirmar que o ambiente `github-pages` permite a implantação pelo GitHub Actions.

A chave privada e a senha nunca devem ser versionadas, inseridas em artefatos ou enviadas por chat. Somente a chave pública e sua fingerprint ficam no Git. O workflow confere a correspondência da fingerprint antes de assinar e valida as assinaturas com o chaveiro público distribuído.

### Execução e validação

Execute **Actions → Publish BRASIL Linux APT repository → Run workflow** na branch `main`. A publicação só é considerada concluída quando o job termina com sucesso e os arquivos `InRelease`, `Release`, `Release.gpg`, `Packages.gz` e os seis `.deb` ficam acessíveis por HTTPS. Os arquivos e diretórios publicados precisam ter permissões públicas de leitura (`0644` e `0755`); um deploy verde, isoladamente, não comprova que o servidor HTTP entrega os arquivos corretamente.

Depois de cada publicação, valide os arquivos diretamente por HTTPS e, em uma instalação limpa de teste:

```bash
curl --fail --location https://brasillinuxoficial.github.io/BRASIL-LINUX/dists/resolute/InRelease
```

Em seguida, configure uma fonte APT Deb822 usando o chaveiro instalado pelo pacote `brasil-linux-archive-keyring`:

```text
Types: deb
URIs: https://brasillinuxoficial.github.io/BRASIL-LINUX/
Suites: resolute
Components: main
Architectures: amd64
Signed-By: /usr/share/keyrings/brasil-linux-archive-keyring.gpg
```

Execute `sudo apt update` e confirme que não há avisos de assinatura, suite ou arquitetura; depois instale ao menos um pacote publicado. Não habilite a fonte nas instalações dos usuários antes dessa validação.

## Versões e retenção

A publicação não deve substituir um DEB mantendo nome, versão e arquitetura. Toda alteração distribuível exige incremento da versão no respectivo arquivo `control`. O workflow publica o conjunto completo e coerente dos seis pacotes próprios; pacotes não instalados por padrão, como `brasil-t495-power`, continuam disponíveis para instalação opcional.

O GitHub Pages mantém a versão atualmente publicada. O histórico das alterações e das versões dos pacotes permanece no Git; a publicação não substitui um arquivo de releases versionadas nem um espelho de longo prazo.

## Segurança

- HTTPS e assinaturas OpenPGP são obrigatórios.
- O chaveiro público é distribuído pelo pacote `brasil-linux-archive-keyring`.
- A chave privada permanece somente nos GitHub Secrets e no armazenamento local protegido do operador.
- O repositório BRASIL complementa, mas não substitui, os repositórios oficiais Mint/Ubuntu.
- Não publicar pacotes de kernel nem dependências específicas de KDE/Cinnamon para a edição Xfce.
