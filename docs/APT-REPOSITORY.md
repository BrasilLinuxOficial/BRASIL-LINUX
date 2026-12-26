# Repositório APT oficial do BRASIL Linux

## Estado

A geração local do repositório está implementada em **scripts/build-apt-repository.sh** e é testada com uma chave GPG temporária. **Isso ainda não significa que o repositório público esteja publicado ou habilitado nos sistemas instalados.**

Antes de publicar, ainda é necessário:

1. Criar uma chave GPG exclusiva para assinar os metadados do APT.
2. Manter a chave privada somente nos segredos do GitHub Actions.
3. Adicionar ao código apenas o chaveiro público **brasil-linux-archive-keyring.gpg**, depois de verificar sua fingerprint.
4. Preparar o pacote de chaveiro/fonte para a ISO e para as instalações existentes.
5. Habilitar GitHub Pages com a origem **GitHub Actions** em Settings → Pages.
6. Integrar o workflow de publicação depois de validar a chave, a fonte e o processo de atualização.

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
    └── brasil-t495-power_*.deb
brasil-linux-archive-keyring.gpg
index.html
~~~

O arquivo **InRelease** contém a assinatura clara do arquivo **Release**; **Release.gpg** é a assinatura destacada de compatibilidade. O arquivo Release lista os hashes SHA256 dos índices Packages; cada registro Packages contém os hashes dos pacotes .deb. Assim o APT valida a cadeia de integridade a partir da chave pública previamente instalada no computador.

## Gerar e verificar localmente

A receita de pacotes compartilhada produz os mesmos três arquivos usados pela ISO:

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

- aceita somente os três pacotes BRASIL esperados, um por nome, com arquitetura **all**;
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

O script cria uma chave RSA de assinatura de 3072 bits, com validade de três anos, em um GNUPGHOME exclusivo fora do repositório. Ele exporta somente a chave pública para **build/apt/brasil-linux-archive-keyring.gpg** e a chave privada criptografada para um arquivo com permissão restrita dentro de **~/.local/share/brasil-linux-apt-signing/**. Escolha uma senha forte e não vazia no prompt do GnuPG.

No GitHub, em Settings → Secrets and variables → Actions, cadastre:

- Secret **APT_REPO_SIGNING_PRIVATE_KEY**: conteúdo do arquivo **apt-signing-private.asc**.
- Secret **APT_REPO_SIGNING_PASSPHRASE**: senha escolhida no GnuPG.
- Variable **APT_REPO_SIGNING_FINGERPRINT**: fingerprint pública exibida pelo script.

Apenas **build/apt/brasil-linux-archive-keyring.gpg** é versionado. Não envie o arquivo privado nem a senha por chat, issue, PR ou commit. Depois de revisar e integrar o arquivo público, a próxima etapa será empacotar o chaveiro e a fonte Deb822 para a ISO e planejar a migração dos sistemas já instalados.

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
