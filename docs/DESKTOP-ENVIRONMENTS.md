# Ambiente gráfico do BRASIL-LINUX 27 Xfce

## Uma única experiência: Xfce

O BRASIL-LINUX 27 utiliza exclusivamente **Linux Mint 27 Xfce (Adrien), baseado em Ubuntu 26.04 LTS (Resolute)**. O mesmo ambiente Xfce está presente na sessão Live e no sistema instalado. A instalação é realizada pelo Live Installer oficial do Linux Mint.

A interface combina os componentes maduros do Xfce com a identidade BRASIL: painel inferior, menu de aplicativos, decoração de janelas própria, área de notificação e relógio. Os temas e elementos gráficos desenvolvidos pelo projeto não redistribuem logotipos, ícones, fontes, sons ou outros ativos proprietários do Windows/Microsoft.

## Inicialização e instalação

A ISO preserva o mecanismo de inicialização Live, Casper e o Live Installer do Linux Mint. A imagem do sistema é mantida em um único SquashFS. A instalação utiliza os componentes nativos do Mint; não há instalador alternativo, debootstrap executado no computador do usuário ou uma segunda imagem de desktop baixada durante a instalação.

O instalador copia o sistema Live para o destino e aplica os ajustes de instalação próprios do Mint. A conectividade pode ser necessária para baixar atualizações ou programas adicionais, mas não para obter uma segunda imagem de sistema.

## Componentes principais

- `mint-meta-xfce`: conjunto oficial de componentes da edição Xfce do Mint.
- `xfce4-session`, `xfce4-panel`, `xfwm4` e `xfdesktop4`: sessão, painel, janelas e área de trabalho.
- `thunar`, `thunar-volman` e `gvfs`: arquivos, dispositivos e integração com mídias.
- `lightdm` e `lightdm-gtk-greeter`: tela de login.
- `mintinstall`: Gerenciador de Aplicativos do Linux Mint.
- `mintupdate`: Gerenciador de Atualizações do Linux Mint.
- `flatpak`: suporte a aplicativos Flatpak.
- `brasil-xfce-branding` e `brasil-wallpaper`: identidade visual e papéis de parede BRASIL.

O perfil BRASIL é aplicado por mecanismos nativos do Xfce e configurações padrão para novos usuários. O pacote de identidade não instala uma segunda sessão gráfica.

## Aplicativos e atualizações

O Gerenciador de Aplicativos do Mint (`mintinstall`) é a interface gráfica principal para localizar e instalar programas disponíveis nos repositórios configurados e no Flathub. O Gerenciador de Atualizações do Mint (`mintupdate`) permite revisar e aplicar atualizações do sistema.

O APT continua sendo o mecanismo de pacotes DEB da base Mint/Ubuntu e do repositório BRASIL. Flatpak/Flathub complementa o catálogo de aplicativos. Snap/snapd não faz parte do produto e não deve ser introduzido na ISO.

O Google Chrome pode ser instalado opcionalmente pelo repositório APT oficial do Google. Não é um requisito para instalar ou utilizar o sistema.

## Base, hardware e desempenho

A base do produto é Linux Mint 27 Xfce sobre Ubuntu 26.04 LTS. Kernel, módulos, firmware, drivers e cadeia de inicialização são obtidos dos repositórios oficiais Mint/Ubuntu e de suas fontes configuradas. O projeto não substitui o kernel oficial por um kernel próprio.

O Xfce foi escolhido por sua maturidade, leveza e capacidade de personalização. Não publicar metas de memória, desempenho ou autonomia sem medições reproduzíveis em hardware identificado. Testes em máquina virtual não substituem validação física de instalação, suspensão/retomada, periféricos e uso prolongado.
