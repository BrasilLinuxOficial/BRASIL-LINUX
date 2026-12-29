# Perfil Xfce pré-construído e instalação Calamares

O perfil Xfce é montado no GitHub Actions como uma raiz Debian 13 amd64
completa. O job usa os pacotes binários oficiais do Debian Trixie, os pacotes
BRASIL produzidos pelo mesmo pipeline e os quatro pacotes assinados do kernel
BRASIL. A raiz pronta é empacotada em SquashFS com Zstandard.

## Publicação e integridade

O asset SquashFS é publicado numa GitHub Release versionada. O pacote
`brasil-xfce-rootfs` é publicado no repositório APT BRASIL assinado e contém
a versão, URL imutável, tamanho, arquitetura, commit de origem e SHA-256 do
asset. O APT autentica o manifesto; o SHA-256 autenticado verifica o SquashFS.

Cada execução de publicação gera uma versão Debian única baseada no ID da
execução. Releases/versões existentes não são sobrescritas: uma divergência de
tamanho ou digest interrompe a publicação.

Os pacotes-manifest de versões anteriores são preservados no pool APT e
permanecem no índice assinado. Assim, uma ISO já publicada continua podendo
baixar exatamente a versão que fixou, mesmo depois de uma atualização do
perfil Xfce. O Calamares consulta todas as versões disponíveis, não apenas o
candidato mais recente.

## Fluxo do Calamares

1. KDE seleciona diretamente `live/filesystem.squashfs` incluído na ISO. Não
   consulta APT nem exige internet.
2. Xfce consulta somente o índice APT BRASIL assinado, baixa o pacote-manifest
   da versão fixada pela ISO e valida todos os seus campos.
3. O SquashFS é baixado diretamente para a partição raiz escolhida. O instalador
   verifica espaço livre, tamanho, SHA-256 e estrutura do arquivo.
4. O módulo `unpackfs` extrai a raiz Xfce pronta. Não executa debootstrap,
   não resolve dependências e não instala pacotes no computador do usuário.
5. Um segundo `shellprocess` remove o arquivo SquashFS temporário após a
   extração, antes da configuração do bootloader.

O Live Boot continua KDE Plasma. O sistema Xfce de destino usa LightDM e não
instala Plasma, KDE Discover, SDDM, KDialog ou o pacote de perfil KDE.

## Requisitos

A instalação Xfce requer internet e espaço livre para armazenar temporariamente
o arquivo compactado, a raiz expandida e uma margem de segurança. Uma falha
de rede, versão ausente, espaço insuficiente ou erro de integridade interrompe
a preparação antes de iniciar a extração.
