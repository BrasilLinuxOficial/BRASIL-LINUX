# Identidade visual do BRASIL Linux

## Identidade compartilhada

O BRASIL Linux mantém uma identidade visual comum aos perfis KDE e Xfce. O pacote brasil-wallpaper fornece as duas imagens oficiais em **1920 × 1080 (16:9)**:

- wallpapers/brasil-wallpaper-claro.jpg;
- wallpapers/brasil-wallpaper-escuro.jpg.

As imagens são instaladas em caminhos compartilhados:

- /usr/share/backgrounds/brasil-linux/brasil-wallpaper-claro.jpg;
- /usr/share/backgrounds/brasil-linux/brasil-wallpaper-escuro.jpg.

O pacote não depende do Plasma; por isso o perfil Xfce pode usar os mesmos arquivos sem carregar o KDE.

## KDE Plasma

O pacote registra a imagem clara por meio da alternativa Debian desktop-plasma5-wallpaper. A imagem escura é instalada separadamente. O sincronizador da sessão Plasma acompanha o esquema de cores e altera a imagem somente quando o usuário selecionou uma das imagens BRASIL; papéis de parede pessoais não são substituídos.

A integração segue os mecanismos do Debian Trixie:

- a opção clara é instalada em /usr/share/desktop-base/brasil-theme/wallpaper;
- a escura fica em /usr/share/wallpapers/BRASIL-Linux-Dark;
- a alternativa desktop-plasma5-wallpaper mantém prioridade 60, acima da alternativa Debian de prioridade 50 em modo automático;
- escolhas manuais feitas pelo administrador via update-alternatives são preservadas;
- ao remover o pacote, a alternativa BRASIL é retirada e o Debian volta a selecionar uma alternativa ainda instalada.

O sincronizador continua restrito à sessão KDE por OnlyShowIn=KDE;. Ele não modifica a configuração Xfce. A sincronização automática entre imagem clara/escura continua uma função específica do Plasma nesta primeira implementação.

## Xfce

O pacote brasil-xfce-branding aplica configurações Xfconf nativas:

- papel de parede BRASIL claro como padrão inicial;
- tema GTK original BRASIL-Classico com acabamento Aero azul, reflexos e botões com relevo;
- botão circular do menu com emblema BRASIL original e barra de tarefas agrupada com rótulos;
- tema Xfwm4 original BRASIL-Classico, com molduras, botões e sombras desenhados pelo projeto;
- painel inferior com menu Whisker, lista de janelas, área de notificação, áudio, energia e relógio;
- tema de ícones BRASIL original para pastas, locais e dispositivos; os nomes ainda não desenhados herdam Breeze, fornecido pelo Debian; o botão do menu usa um emblema SVG original BRASIL Linux.
- Thunar permanece o gerenciador de arquivos padrão, com trilha de navegação, painel lateral de atalhos, visualização em detalhes e barra de status configurados por Xfconf.

As duas imagens permanecem disponíveis em /usr/share/backgrounds/brasil-linux, podendo o usuário escolher a versão escura nas configurações de área de trabalho do Xfce. O LightDM GTK Greeter recebe o tema GTK BRASIL-Classico, o tema de ícones BRASIL (com fallback Breeze) e o fundo BRASIL claro. Os arquivos de configuração padrão ficam em /etc/skel e não sobrescrevem os arquivos de fábrica pertencentes aos pacotes Debian.

## Alterações pelo usuário

A marca não bloqueia personalizações. O usuário pode escolher outro papel de parede, tema ou conjunto de ícones pelas ferramentas do ambiente instalado.

## Licença da arte

A arte é fornecida pelo projeto BRASIL Linux. O pacote não presume nem concede uma licença pública independente para a marca; os direitos e as autorizações de redistribuição/modificação devem ser definidos pelo titular. O restante do sistema, incluindo Debian, KDE, Xfce, firmware, drivers e outros componentes, mantém suas próprias licenças.
