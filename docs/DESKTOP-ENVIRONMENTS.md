# Ambiente gráfico do BRASIL Linux

## Uma única experiência: BRASIL Linux Clássico (XFCE)

O BRASIL Linux passa a usar **XFCE como único ambiente gráfico**, tanto no Live Boot quanto no sistema instalado. Não há seleção KDE/XFCE no Calamares, nem segunda sessão gráfica para manter.

A interface usa um desenho original BRASIL Linux inspirado na organização e na familiaridade de desktops clássicos: painel inferior, menu de aplicativos à esquerda, janelas com decoração azul, sombras discretas, área de notificação e relógio. O tema GTK e as molduras Xfwm4 são originais do projeto, com ícone vetorial próprio para o menu. Nenhum logotipo, símbolo, ícone, papel de parede, som, fonte ou outro ativo proprietário do Windows/Microsoft é redistribuído.

## Instalação local e offline

O Live Boot e o destino instalado usam o mesmo sistema de arquivos SquashFS XFCE incluído na ISO. O Calamares prepara a partição raiz vazia, aponta o módulo `unpackfs` para a imagem local `/live/filesystem.squashfs` e extrai a instalação. Não baixa uma segunda imagem, não executa debootstrap no computador do usuário e não instala KDE para removê-lo posteriormente.

As ferramentas de instalação exclusivas do Live são removidas com `try_remove`, sem atualizar índices APT nem precisar de internet. Pacotes essenciais ao boot, kernel oficial Debian, firmware, drivers, serviços e utilitários do sistema instalado são preservados.

## Componentes do desktop

- `xfce4-session`, `xfce4-panel`, `xfwm4` e `xfdesktop4`: sessão, painel, janelas e área de trabalho.
- `xfce4-whiskermenu-plugin`: menu com pesquisa e favoritos.
- `thunar`, `thunar-volman`, `gvfs` e `file-roller`: arquivos, dispositivos e arquivos compactados.
- `lightdm` e `lightdm-gtk-greeter`: tela de login.
- `mate-polkit`: agente de autenticação PolicyKit; não instala o ambiente MATE.
- `gnome-software`: loja gráfica unificada, com plugins Debian para pacotes APT, Flatpak e atualizações fwupd; funciona como aplicativo dentro do XFCE.
- `brasil-xfce-branding`: identidade visual GTK/Xfwm4, painel, ícone do menu e configurações padrão para novos usuários.

O perfil visual é instalado em `/usr/share` e `/etc/skel`; não substitui arquivos de configuração de propriedade dos pacotes Debian em `/etc/xdg`. O tema usa os ícones Breeze fornecidos pelo Debian e licenciados sob os termos próprios desse conjunto, sem reivindicar sua autoria.

## Loja de aplicativos

A loja padrão é o **GNOME Software 48.3** dos repositórios oficiais Debian Trixie. Ela oferece uma experiência de catálogo de aplicativos mais adequada a iniciantes: pesquisa de programas, páginas de detalhes e ações de instalar/remover/atualizar. O plugin Debian conecta a loja ao APT/PackageKit; o plugin Flatpak permite instalar e atualizar aplicativos do Flathub; o plugin fwupd integra as atualizações de firmware compatíveis.

A escolha não instala GNOME Shell, GDM, Nautilus nem uma sessão GNOME. Apenas o aplicativo da loja e suas bibliotecas GTK4/libadwaita, AppStream e PackageKit são adicionados ao XFCE. Isso usa mais espaço do que Synaptic, mas evita expor a um usuário recém-chegado uma interface focada em nomes técnicos e dependências. O lançador oficial do GNOME Software aparece no menu de aplicativos; a integração é entregue também pelo pacote `brasil-xfce-branding`, sem exigir reinstalação da distribuição.

O Flathub é pré-configurado pelo descriptor oficial com HTTPS e validação GPG. A instalação de Flatpaks ocorre na mesma loja, sem obrigar o usuário a usar o terminal. O teste de CI simula a instalação no Debian Trixie, valida as dependências no pacote de branding e reprova caso a resolução tente trazer GNOME Shell ou uma segunda sessão gráfica. Em instalações existentes, a atualização de `brasil-xfce-branding` adiciona a loja e seus plugins pelo APT.

## Base, hardware e desempenho

O sistema usa Debian 13 Trixie, fontes APT assinadas e o metapacote oficial `linux-image-amd64` como único kernel, com imagem, módulos e cadeia de inicialização assinados pelo Debian para Secure Boot. Firmware e drivers são selecionados a partir dos repositórios Debian, junto com PipeWire, NetworkManager, Bluetooth, zRAM e perfis de energia. Português do Brasil e teclado ABNT2 são configurados como padrão.

O XFCE é escolhido pelo equilíbrio entre leveza, maturidade e personalização. Metas de memória e responsividade só poderão ser publicadas como resultados depois de medidas reproduzíveis em hardware real. O QEMU confirma a inicialização da sessão XFCE; não substitui teste físico de instalação pelo Calamares, suspensão/retomada, periféricos ou uso prolongado.
