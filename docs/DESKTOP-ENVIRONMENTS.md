# Ambientes gráficos do BRASIL Linux

## Uma distribuição, duas interfaces

A ISO principal mantém o **KDE Plasma como ambiente padrão**. Ele continua pré-instalado e pode ser instalado sem conexão com a internet.

Durante a instalação pelo Calamares, a página **Ambientes** oferece uma opção adicional, desmarcada por padrão:

- **Xfce leve — BRASIL Linux:** baixa e instala os pacotes Xfce pelos repositórios Debian quando o usuário marca a opção e dispõe de conexão de rede.

O Xfce é uma opção de instalação, não uma segunda ISO nem uma segunda base Debian. A seleção não remove o Plasma: os dois ambientes permanecem disponíveis e o usuário pode alternar entre **Plasma** e **Xfce** na tela de login do SDDM. Quando o usuário escolhe o Xfce no Calamares, o SDDM passa a pré-selecioná-lo no primeiro login; isso não bloqueia a troca posterior.

## Personalização compartilhada

Os dois ambientes recebem os mesmos componentes de sistema e de identidade da distribuição:

- Debian Trixie, kernel, firmware, microcódigo e políticas de Secure Boot;
- nome e identificação do sistema BRASIL Linux, APT e repositório BRASIL assinado;
- português do Brasil, locale `pt_BR.UTF-8`, teclado ABNT2 genérico e opções de variante ThinkPad;
- aplicativos e utilitários que pertencem à camada comum do sistema, incluindo o relatório de problemas e ferramentas de diagnóstico;
- imagens oficiais de papel de parede BRASIL Linux, instaladas em um caminho comum;
- tema Breeze e ícones Breeze no Xfce, para manter uma aparência coordenada com o Plasma.

A camada de marca comum fica em pacotes Debian do projeto. Configurações próprias de cada ambiente são mantidas em seus mecanismos nativos: Plasma usa as configurações KDE e Xfce usa canais Xfconf. Não copiamos arquivos internos de um desktop para o outro.

O pacote `brasil-wallpaper` fornece as imagens e a integração de papel de parede do Plasma. O pacote `brasil-xfce-branding` instala os padrões Xfce e os auxiliares necessários à opção de instalação pela rede. A troca automática de imagem clara/escura existente no sincronizador do Plasma continua exclusiva da sessão KDE; no Xfce, ambas as imagens estão disponíveis e a clara é a escolha inicial.

## Requisitos da opção Xfce

A instalação Xfce exige internet durante a etapa de instalação de pacotes. Sem conexão, o usuário deve deixar a opção desmarcada e instalar o sistema KDE normalmente. Se uma instalação Xfce selecionada falhar por falta de rede ou por erro APT, o Calamares deve informar a falha em vez de concluir silenciosamente uma instalação parcial.

A lista usa os pacotes Debian do Xfce diretamente. Não usamos `task-xfce-desktop`, pois essa tarefa instala o LightDM e o BRASIL Linux mantém o SDDM como gerenciador de login. Também não instalamos outro centro de programas: o KDE Discover e seu backend Flatpak permanecem parte da configuração atual.

## Desempenho e validação

O objetivo do Xfce é oferecer uma sessão mais leve para computadores modestos. Ainda assim, não declaramos suporte validado a 4 GB de RAM apenas por escolher esse ambiente. É necessário medir a instalação final em hardware real com 4 GB, incluindo uso ocioso, navegador, vídeo, suspensão/retomada e troca de sessão. A inclusão desta opção não altera nem substitui os critérios de teste da ISO principal.
