# Repositório APT oficial do BRASIL Linux

## Estado

A geração local do repositório está implementada em **scripts/build-apt-repository.sh** e é testada com uma chave GPG temporária. **Isso ainda não significa que o repositório público esteja publicado ou habilitado nos sistemas instalados.**

A chave GPG exclusiva de produção já foi criada. A chave privada criptografada e sua senha estão cadastradas nos Secrets do GitHub Actions; somente a chave pública e sua fingerprint são versionadas.

Antes de habilitar atualizações APT nos sistemas, ainda é necessário:

1. Concluir e validar a ISO principal com o pacote **brasil-linux-archive-keyring** incluído, mantendo a fonte BRASIL desativada até a publicação.
2. Preparar separadamente o pacote da fonte Deb822 para instalações existentes e novas.
3. Habilitar GitHub Pages com a origem **GitHub Actions** em Settings → Pages.
4. Integrar o workflow de publicação depois de validar a geração, assinatura, implantação e atualização real do repositório.

A URL planejada é:

~~~text
https://gustavoaraujodemelo2-hue.github.io/BRASIL-LINUX/
~~~

Não configure essa URL nos computadores antes da publicação e da distribuição do chaveiro público oficial.

## Formato do repositório

O primeiro repositório atende Debian GNU/Linux 13 Trixie, arquitetura amd64, suite **trixie**, componente **main**:

~~~text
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
    ├── brasil-release_*.deb
    ├── brasil-wallpaper_*.deb
    ├── brasil-t495-power_*.deb
    └── brasil-linux-archive-keyring_*.deb
brasil-linux-archive-keyring.gpg
index.html
~~~

O arquivo **InRelease** contém a assinatura clara do arquivo **Release**; **Release.gpg** é a assinatura destacada de compatibilidade. O arquivo Release lista os hashes SHA256 dos índices Packages; cada registro Packages contém os hashes dos pacotes .deb. Assim o APT valida a cadeia de integridade a partir da chave pública previamente instalada no computador.

## Gerar e verificar localmente

A receita compartilhada produz quatro pacotes Debian. Além dos pacotes de identidade, wallpaper e integração de energia, ela gera **brasil-linux-archive-keyring**, que instala a chave pública em `/usr/share/keyrings/brasil-linux-archive-keyring.gpg`. A chave e a fingerprint são conferidas antes da criação do pacote. O pacote não cria uma fonte APT nem ativa o repositório.

~~~bash
bash scripts/build-brasil-packages.sh build-output-packages
(cd build-output-packages && sha256sum --check SHA256SUMS)
~~~

Com uma chave GPG de repositório já provisionada em um GNUPGHOME isolado e o respectivo chaveiro público exportado em formato binário:

~~~bash
GNUPGHOME=/caminho/para/gpg-home \
  bash scripts/build-apt-repository.sh \
    build-output-packages build-output-apt \
    /caminho/brasil-linux-archive-keyring.gpg \
    FINGERPRINT_COMPLETA_DA_CHAVE
~~~

O construtor:

- aceita somente os quatro pacotes BRASIL esperados, um por nome, com arquitetura **all**;
- verifica o **SHA256SUMS** emitido pelo construtor compartilhado;
- exige que a fingerprint completa corresponda à chave privada disponível no GNUPGHOME e à chave pública exportada;
- gera Packages, Packages.gz, Release, InRelease e Release.gpg;
- verifica as duas assinaturas usando somente o chaveiro público fornecido;
- não publica arquivos nem modifica configurações APT do computador.

O teste automatizado cria uma chave efêmera, gera o repositório, executa **apt-get update** com uma fonte file:// isolada e confirma que o APT rejeita um índice adulterado. A chave temporária do teste nunca deve ser usada em produção.

## Fonte Deb822 esperada

Depois de publicar a chave pública oficial e distribuí-la em **/usr/share/keyrings/brasil-linux-archive-keyring.gpg**, a fonte terá este formato:

~~~text
Types: deb
URIs: https://gustavoaraujodemelo2-hue.github.io/BRASIL-LINUX/
Suites: trixie
Components: main
Architectures: amd64
Signed-By: /usr/share/keyrings/brasil-linux-archive-keyring.gpg
~~~

Não usar **trusted=yes**, **allow-insecure**, **apt-key** nem adicionar a chave de terceiros ao conjunto global de chaves confiáveis. A diretiva **Signed-By** limita a confiança desse repositório à sua própria chave.

## Criar a chave oficial

Quando estiver pronto para provisionar a assinatura de produção, execute na própria máquina de administração:

~~~bash
bash scripts/create-apt-signing-key.sh
~~~

O script cria uma chave RSA de assinatura de 3072 bits, com validade de três anos, em um GNUPGHOME exclusivo fora do repositório. Ele exporta somente a chave pública para **build/apt/brasil-linux-archive-keyring.gpg**, grava sua fingerprint em **build/apt/brasil-linux-archive-keyring.fingerprint** e exporta a chave privada criptografada para um arquivo com permissão restrita dentro de **~/.local/share/brasil-linux-apt-signing/**. Escolha uma senha forte e não vazia no prompt do GnuPG.

No GitHub, em Settings → Secrets and variables → Actions, cadastre:

- Secret **APT_REPO_SIGNING_PRIVATE_KEY**: conteúdo do arquivo **apt-signing-private.asc**.
- Secret **APT_REPO_SIGNING_PASSPHRASE**: senha escolhida no GnuPG.
- Variable **APT_REPO_SIGNING_FINGERPRINT**: fingerprint pública exibida pelo script.

Somente **build/apt/brasil-linux-archive-keyring.gpg** e **build/apt/brasil-linux-archive-keyring.fingerprint** são versionados; a exportação privada, a senha e o GNUPGHOME continuam fora do Git. Não envie o arquivo privado nem a senha por chat, issue, PR ou commit. O pacote **brasil-linux-archive-keyring** instala a chave na ISO e no repositório, mas não habilita a fonte. A fonte Deb822 será distribuída separadamente, somente depois que o site do repositório estiver publicado e validado.

## Proteção das chaves

- A chave de assinatura APT é distinta da MOK usada para assinar o kernel Zabbly.
- Nunca armazenar a chave privada, passphrase, exportação secreta ou arquivos do GNUPGHOME no Git.
- Usar segredos do GitHub Actions para o material privado e uma variável protegida para a fingerprint esperada.
- Distribuir somente o chaveiro público; validar sua fingerprint antes de incluí-lo na ISO.
- Planejar rotação de chave antes de expirar, perder ou comprometer a chave atual.

## Política de versões

O APT só oferece uma atualização quando o campo **Version** do pacote publicado é superior ao que está instalado. Portanto, toda alteração distribuível deve incrementar a versão Debian correspondente no arquivo **build/brasil-*/control**. Não substituir silenciosamente um .deb mantendo o mesmo nome, versão e arquitetura.

O repositório inicial publica uma versão atual por pacote. Builds antigos ficam preservados nos artefatos de CI quando aplicável; não manter o histórico completo de ISOs ou kernels grandes no GitHub Pages.

## Publicação no GitHub Pages

O GitHub Pages ainda precisa ser habilitado manualmente em Settings → Pages → Build and deployment → Source → GitHub Actions. O futuro workflow deverá separar geração e implantação, usar o ambiente **github-pages** e conceder somente **pages: write** e **id-token: write** ao job de implantação. A implantação precisa depender do job que gerou e verificou o repositório.

A publicação deve ocorrer somente na branch padrão e depois de validar as assinaturas e o conjunto completo de arquivos. Não executar implantação automática em workflows de pull request.
