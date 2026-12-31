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
- `synaptic`: loja/gerenciador gráfico leve para pacotes APT, usando GTK3 e `libapt-pkg` já alinhados ao XFCE.
- `brasil-xfce-branding`: identidade visual GTK/Xfwm4, painel, ícone do menu e configurações padrão para novos usuários.

O perfil visual é instalado em `/usr/share` e `/etc/skel`; não substitui arquivos de configuração de propriedade dos pacotes Debian em `/etc/xdg`. O tema usa os ícones Breeze fornecidos pelo Debian e licenciados sob os termos próprios desse conjunto, sem reivindicar sua autoria.

## Loja e formatos de aplicativos

A interface gráfica de instalação de programas é o **Synaptic**, mantido nos repositórios Debian. Ele usa GTK3 e a biblioteca APT nativa, sem trazer GNOME Shell, bibliotecas GTK4/libadwaita ou componentes KDE. O pacote Synaptic ocupa aproximadamente 7,8 MB instalado em amd64 no Debian Trixie; suas dependências principais (GTK3, GLib, Pango, APT e Polkit) já pertencem ao perfil XFCE. O lançador aparece como **Loja de aplicativos** no menu BRASIL.

O Synaptic gerencia pacotes `.deb` dos repositórios APT; não gerencia Flatpak. Para manter a instalação leve, o Flatpak e o remoto oficial Flathub permanecem disponíveis como formato separado, sem instalar GNOME Software, Discover nem uma segunda loja. Isso significa que a instalação de Flatpaks ainda requer o comando Flatpak; não prometemos uma interface única que Debian Trixie não fornece sem aumentar as dependências. A validação do Synaptic inclui simulação APT no Debian Trixie e verificação para impedir a entrada acidental de pilhas GNOME/Plasma.

## Base, hardware e desempenho

O sistema usa Debian 13 Trixie, fontes APT assinadas e o metapacote oficial `linux-image-amd64` como único kernel, com imagem, módulos e cadeia de inicialização assinados pelo Debian para Secure Boot. Firmware e drivers são selecionados a partir dos repositórios Debian, junto com PipeWire, NetworkManager, Bluetooth, zRAM e perfis de energia. Português do Brasil e teclado ABNT2 são configurados como padrão.

O XFCE é escolhido pelo equilíbrio entre leveza, maturidade e personalização. Metas de memória e responsividade só poderão ser publicadas como resultados depois de medidas reproduzíveis em hardware real. O QEMU confirma a inicialização da sessão XFCE; não substitui teste físico de instalação pelo Calamares, suspensão/retomada, periféricos ou uso prolongado.
