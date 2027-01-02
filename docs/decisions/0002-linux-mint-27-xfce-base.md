# Decisão: Linux Mint 27 Xfce como base única

## Decisão aprovada

O produto BRASIL-LINUX utiliza exclusivamente **Linux Mint 27 Xfce (Adrien), amd64**, cuja base upstream é **Ubuntu 26.04 LTS (Resolute)**. Não manteremos uma edição Debian ou uma receita Xubuntu separada.

## Integração

A ISO BRASIL-LINUX deriva da ISO oficial Linux Mint 27 Xfce, autenticada por assinatura e checksum antes de qualquer modificação. A remasterização preserva boot, Casper, sessão Live e Live Installer do Mint. Não instalar Calamares em paralelo nem substituir o instalador oficial.

A imagem mantém os componentes Mint necessários ao desktop e às ferramentas de atualização. Os pacotes BRASIL são adicionados ao rootfs e aos manifestos de forma que o Live Installer não os remova durante a instalação.

## Repositórios e aplicativos

- Linux Mint: suite `adrien` e componentes oficiais da edição.
- Ubuntu: `resolute`, `resolute-updates`, `resolute-backports` e `resolute-security`, com componentes oficiais necessários, incluindo Multiverse.
- BRASIL-LINUX: repositório APT assinado e direcionado à base Ubuntu Resolute.
- Google Chrome: repositório APT oficial configurado, navegador opcional.
- Flatpak/Flathub: mantidos como opção complementar.
- Snap/snapd: não incluídos.

## Kernel e firmware

O kernel e o firmware são gerenciados pelos mecanismos oficiais do Linux Mint e pelos repositórios Mint/Ubuntu. Não instalar migradores de kernel BRASIL, não executar limpeza automática de kernels e não substituir o gerenciador de kernel Mint.

## Regras

- Preservar identidade visual BRASIL-LINUX e componentes essenciais Mint.
- Não misturar fontes ou pacotes de outra distribuição.
- Não introduzir dependências Xubuntu, live-build, livecd-rootfs ou Calamares.
- Não alterar configurações de áudio nesta migração.
- Não adicionar componentes KDE/Cinnamon à edição Xfce.
- Não remover componentes Mint sem auditoria de dependências e teste de regressão.
- Não alterar a branch `main` como parte desta migração.

## Validação

A ISO candidata foi construída e o usuário confirmou instalação e funcionamento em equipamento real, sem problemas relatados. A validação cobre a candidata testada e não equivale a certificação universal. A publicação Beta depende da revisão de licenças, segurança, matriz de hardware, notas de lançamento e identificação/checksum da ISO.
