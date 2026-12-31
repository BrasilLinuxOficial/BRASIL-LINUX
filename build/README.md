# Configuração de build

Os manifestos em `packages/` alimentam o live-build. A disponibilidade dos
pacotes depende dos componentes APT habilitados e da suite Debian. A ISO usa
`main`, `contrib`, `non-free` e `non-free-firmware`, com seleção explícita
de firmware redistribuível. Isso amplia a compatibilidade, mas não promete
cobrir todo dispositivo especializado; licenças e redistribuição devem ser
revisadas antes de cada release.

## Sistema Live e instalação

O BRASIL Linux possui uma única sessão gráfica: **XFCE**, com a identidade
original BRASIL Clássico. O live-build constrói esse sistema uma vez e gera o
arquivo `live/filesystem.squashfs` que acompanha a ISO.

O Calamares usa exatamente esse arquivo da mídia. O helper
`scripts/prepare-calamares-target.sh` localiza a mídia Live e cria um link
temporário para o SquashFS; o módulo `unpackfs` extrai o conteúdo para a
partição de destino. O helper de limpeza remove apenas esse link temporário.
A instalação é offline: não baixa outro desktop, não executa debootstrap no
computador da pessoa e não instala centenas de pacotes por APT durante a
instalação.

Não existe um segundo construtor de rootfs XFCE, um segundo SquashFS
publicado em GitHub Releases nem um pacote-manifesto de rootfs no APT. A imagem
completa do sistema é a que está dentro da ISO e é compartilhada entre Live e
instalação.

## Pacotes e atualizações

Os pacotes próprios são construídos por `scripts/build-brasil-packages.sh`.
O workflow `.github/workflows/publish-brasil-apt.yml` gera e assina o
repositório APT com os pacotes de identidade e integração da distribuição.
Depois de verificar `InRelease`, `Release.gpg` e os índices, o job publica
o repositório assinado no GitHub Pages. O kernel não é construído nem
distribuído por esse canal: Live e sistema instalado usam exclusivamente
`linux-image-amd64` dos repositórios oficiais Debian. O APT BRASIL serve
atualizações dos pacotes próprios; não é um canal para baixar uma segunda
imagem completa do desktop durante a instalação.

A ISO é construída por `scripts/build-base-iso.sh`. O workflow da ISO aguarda
a publicação APT quando um commit altera pacotes que precisam estar
disponíveis na mídia, evitando misturar revisões. O teste UEFI/QEMU é um smoke
test de inicialização; não substitui a validação da ISO e do instalador em
hardware físico.

## Identidade e serviços

O pacote `brasil-xfce-branding` fornece os arquivos Xfconf em
`/etc/skel`, o tema GTK/Xfwm4, o menu e a configuração do LightDM. Os
manifestos `build/packages/target-common.list` e
`build/packages/desktop.list.chroot` definem as dependências do sistema
instalado e do ambiente Live. O KDE e seus componentes não fazem parte da
sessão XFCE única.

O sistema usa português do Brasil (`pt_BR.UTF-8`) e ABNT2 genérico
(`pc105`, `br`, `abnt2`). A variante `br(thinkpad)` permanece disponível
para seleção quando um ThinkPad exigir esse mapeamento específico.
