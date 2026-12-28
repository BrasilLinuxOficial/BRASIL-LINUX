# Repositório APT oficial do BRASIL Linux

## Estado

A geração local do repositório está implementada em **scripts/build-apt-repository.sh** e é validada com uma chave GPG temporária. O repositório público está **ativo no GitHub Pages**, com metadados Debian Trixie amd64 assinados e implantação pelo ambiente **github-pages**.

A chave GPG exclusiva de produção já foi criada. A chave privada criptografada e sua senha ficam nos Secrets do GitHub Actions; somente a chave pública e sua fingerprint são versionadas.

A ISO principal instala o chaveiro público e ativa automaticamente a fonte
Deb822 do BRASIL com `Signed-By`. Durante a build, o APT valida os metadados
assinados e instala `linux-brasil-6.18`. O helper final do Calamares cria a
fonte no sistema de destino quando ela ainda não foi copiada da sessão live,
ou a preserva quando já existe.

A URL pública é:

~~~text
https://brasillinuxoficial.github.io/BRASIL-LINUX/
~~~

A URL pública é configurada automaticamente na ISO principal e no sistema instalado pelo helper final do Calamares. Em instalações Debian manuais, use somente depois de instalar e conferir o chaveiro público oficial.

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
    ├── brasil-bluez-obex-policy_*.deb
    └── brasil-linux-archive-keyring_*.deb
brasil-linux-archive-keyring.gpg
index.html
~~~

O arquivo **InRelease** contém a assinatura clara do arquivo **Release**; **Release.gpg** é a assinatura destacada de compatibilidade. O arquivo Release lista os hashes SHA256 dos índices Packages; cada registro Packages contém os hashes dos pacotes .deb. Assim o APT valida a cadeia de integridade a partir da chave pública previamente instalada no computador.

## Gerar e verificar localmente

A receita compartilhada produz cinco pacotes Debian: identidade da distribuição, wallpapers, integração de energia T495, política de compatibilidade OBEX Bluetooth e chaveiro público. O pacote **brasil-linux-archive-keyring** instala a chave pública em `/usr/share/keyrings/brasil-linux-archive-keyring.gpg`. A chave e a fingerprint são conferidas antes da criação do pacote. O pacote do chaveiro instala somente a chave pública; a ISO e o helper do Calamares são responsáveis por configurar a fonte Deb822 assinada. O pacote **brasil-release 1.0.1** recomenda **brasil-bluez-obex-policy**, de modo que instalações existentes recebam a compatibilidade OBEX na atualização normal quando as recomendações estiverem habilitadas.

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

- aceita somente os cinco pacotes BRASIL esperados, um por nome, com arquitetura **all**;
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
URIs: https://brasillinuxoficial.github.io/BRASIL-LINUX/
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

Somente **build/apt/brasil-linux-archive-keyring.gpg** e **build/apt/brasil-linux-archive-keyring.fingerprint** são versionados; a exportação privada, a senha e o GNUPGHOME continuam fora do Git. Não envie o arquivo privado nem a senha por chat, issue, PR ou commit. O pacote **brasil-linux-archive-keyring** instala a chave pública. A ISO configura a fonte Deb822 com `Signed-By`, e o helper final do Calamares cria ou preserva a mesma fonte no sistema instalado.

## Proteção das chaves

- A chave de assinatura APT é distinta da chave MOK usada para assinar o kernel upstream Linux 6.18.
- Nunca armazenar a chave privada, passphrase, exportação secreta ou arquivos do GNUPGHOME no Git.
- Usar segredos do GitHub Actions para o material privado e uma variável protegida para a fingerprint esperada.
- Distribuir somente o chaveiro público; validar sua fingerprint antes de incluí-lo na ISO.
- Planejar rotação de chave antes de expirar, perder ou comprometer a chave atual.

## Política de versões

O APT só oferece uma atualização quando o campo **Version** do pacote publicado é superior ao que está instalado. Portanto, toda alteração distribuível deve incrementar a versão Debian correspondente no arquivo **build/brasil-*/control**. Não substituir silenciosamente um .deb mantendo o mesmo nome, versão e arquitetura.

O repositório inicial publica uma versão atual por pacote. Builds antigos ficam preservados nos artefatos de CI quando aplicável; não manter o histórico completo de ISOs ou kernels grandes no GitHub Pages.

## Publicação no GitHub Pages

O GitHub Pages está habilitado com **GitHub Actions** como origem. O workflow separa geração e implantação, usa o ambiente **github-pages** e concede somente **pages: write** e **id-token: write** ao job de implantação.

A publicação ocorre somente na branch padrão, após validar os pacotes e as assinaturas GPG dos índices. Não há publicação em workflows de pull request. Um push que altera o builder, o chaveiro ou qualquer pacote BRASIL republica o repositório mesmo quando a versão do kernel não muda. A execução diária só publica quando kernel.org anuncia uma revisão 6.18.y mais nova.

## Canal APT do kernel upstream Linux 6.18 LTS

O workflow `.github/workflows/publish-upstream-kernel-apt.yml` publica
automaticamente os pacotes para Debian 13 Trixie amd64. A ISO principal
configura essa fonte com `Signed-By`, instala o metapacote
`linux-brasil-6.18` e mantém o kernel Debian como recuperação. O repositório
é publicado no GitHub Pages após validação das assinaturas e dos pacotes.

A compilação é feita em um runner público gratuito do GitHub Actions. O workflow consulta `https://www.kernel.org/releases.json` quando a configuração chega à `main` e depois diariamente, seleciona a versão ativa mais recente da linha longterm 6.18 e só recompila/publica quando a versão upstream muda. O workflow executa apenas na branch padrão `main`, sem acionamento manual.

### Origem e integridade do código

O script `scripts/build-upstream-kernel-deb.sh` baixa exclusivamente os arquivos `linux-6.18.x.tar.xz` e `linux-6.18.x.tar.sign` do kernel.org. Antes de extrair ou compilar, verifica a assinatura PGP destacada usando a chave de Greg Kroah-Hartman com fingerprint fixada em `647F28654894E3BD457199BE38DBBDC86092693E`.

Nenhum patch, cherry-pick ou árvore de fornecedor é aplicado. O código-fonte upstream permanece sem alterações. A configuração de build parte de `x86_64_defconfig`; somente as opções de identificação da versão e de assinatura de módulos/EFI necessárias ao empacotamento e ao Secure Boot são ajustadas. Isso altera a configuração de compilação, não o código-fonte do kernel.

### Pacotes publicados

Cada revisão de kernel gera quatro pacotes:

- `linux-image-6.18.x-brasil`: imagem do kernel.
- `linux-headers-6.18.x-brasil`: headers correspondentes.
- `linux-brasil-6.18`: metapacote estável para que futuras versões 6.18.y possam ser recebidas pelo APT.
- `brasil-linux-kernel-mok`: certificado público MOK; não inscreve a chave automaticamente.

O metapacote fixa as versões exatas da imagem e dos headers daquela publicação. Ao sair uma revisão upstream mais nova, o workflow publica um novo metapacote com versão Debian superior. O APT passa a oferecer essa atualização normalmente. A chave de assinatura dos metadados APT é a chave GPG oficial do repositório BRASIL; a chave MOK é uma cadeia de confiança separada usada pelo Secure Boot.

### Publicação no GitHub Pages

O GitHub Pages já está habilitado com **GitHub Actions** como origem. O
workflow publica o repositório somente na branch `main), depois de validar
os pacotes, as assinaturas GPG e os índices APT. Não há publicação a partir
de pull requests.

O canal verifica diariamente a versão longterm 6.18.x no kernel.org e
publica uma revisão nova quando ela aparece. Alterações nos pacotes BRASIL
também acionam republicação automática, mesmo quando a versão do kernel
não mudou. Não é necessário executar o workflow manualmente.

### Fonte Deb822 instalada pela ISO principal

A fonte é instalada no sistema live com este conteúdo e é recriada ou
preservada pelo helper final do Calamares no sistema de destino:

```text
Types: deb
URIs: https://brasillinuxoficial.github.io/BRASIL-LINUX/
Suites: trixie
Components: main
Architectures: amd64
Signed-By: /usr/share/keyrings/brasil-linux-archive-keyring.gpg
```

O chaveiro público precisa estar instalado em `/usr/share/keyrings/brasil-linux-archive-keyring.gpg`. Não use `trusted=yes`, `allow-insecure` ou `apt-key`.

Em uma instalação manual do Debian, depois de instalar o chaveiro público,
o pacote pode ser instalado com:

```bash
sudo apt update
apt-cache policy linux-brasil-6.18
sudo apt install linux-brasil-6.18
```

As próximas revisões chegam pelo fluxo normal:

```bash
sudo apt update
sudo apt upgrade
```

### Secure Boot e fallback

O workflow assina todos os módulos durante a geração dos pacotes usando a chave MOK do projeto e assina a imagem EFI do kernel com o mesmo certificado. O certificado público vem no pacote `brasil-linux-kernel-mok`. Ele precisa ser inscrito manualmente uma única vez em cada computador:

```bash
sudo mokutil --import /usr/share/keyrings/brasil-linux-kernel-mok.der
```

Após reiniciar, confirme a inscrição em MokManager. Não automatize nem silencie essa confirmação. Mantenha instalado o metapacote Debian `linux-image-amd64` como caminho de inicialização alternativo. A assinatura verificada no runner não substitui a validação de boot físico com Secure Boot ativado.

### Estado desta proposta

- O repositório APT público está implantado em GitHub Pages e os índices `InRelease` e `Release.gpg` são verificados antes de cada publicação.
- Os testes automatizados criam um repositório local assinado, executam `apt-get update` e confirmam a rejeição de índices adulterados; isso valida o mecanismo APT, não comprova um boot físico do kernel.
- A ISO principal ativa a fonte Deb822 com `Signed-By`; o helper Calamares cria ou preserva essa fonte no sistema de destino.
- As mudanças nos pacotes BRASIL, inclusive wallpaper, identidade e integração T495, acionam uma republicação do repositório sem depender de uma nova versão do kernel.
