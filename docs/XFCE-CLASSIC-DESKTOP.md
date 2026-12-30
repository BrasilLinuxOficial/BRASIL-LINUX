# BRASIL Linux Clássico — desktop XFCE

## Objetivo

O BRASIL Linux Clássico usa XFCE como ambiente leve e adota a organização tradicional de desktop popularizada pelo Windows 7: área de trabalho limpa, painel inferior de largura total, iniciador à esquerda, tarefas abertas, área de notificação à direita e relógio. A linguagem visual usa tons de azul, detalhes verdes e dourados, superfícies claras, gradientes, molduras realçadas e sombras.

A meta é alcançar alta fidelidade de composição, proporções e fluxo de uso, sem apresentar o sistema como Windows nem reutilizar seus arquivos visuais. A identidade, os desenhos e os ativos distribuídos são próprios do BRASIL Linux ou seguem licenças abertas verificadas.

## Menu e painel

O perfil fixa o painel XFCE na borda inferior, com 48 px de altura e ícones de 32 px. A configuração Xfconf mantém os IDs e as opções do painel dentro de uma única propriedade `panels`; o posicionamento inferior usa `p=10` (bottom-center no XFCE 4.20), não `p=6` (top-left). O botão do menu é um emblema circular BRASIL original, sem texto, seguido pelos atalhos de Arquivos, Terminal e Localizador de Aplicativos. As janelas abertas são agrupadas por aplicativo e exibem somente o ícone, sem rótulo permanente, como na barra de tarefas padrão do Windows 7; à direita ficam a área de notificação e o relógio digital de duas linhas (hora acima da data). O painel permanece com 48 px de altura e usa ícones de 32 px. Não adicionamos um navegador por padrão apenas para preencher a barra, evitando aumentar desnecessariamente a ISO. O Whisker Menu do Debian Trixie é organizado com cabeçalho do usuário no topo, favoritos/aplicativos na área principal, categorias na coluna direita e pesquisa/comandos na faixa inferior. O menu é mais compacto (580 × 520 px), reduzindo a largura excessiva da composição. O comando de desligamento e o de reinicialização ficam disponíveis de forma explícita.

O Whisker fornece uma composição de duas áreas, mas sua coluna direita é destinada a categorias de aplicativos. Ela ainda não reproduz a coluna de atalhos pessoais do Windows 7 (Documentos, Imagens, Música, Computador e Painel de Controle). Para alcançar essa parte da experiência com fidelidade, a próxima etapa precisa substituir o menu genérico por um iniciador BRASIL próprio, mantendo busca, favoritos, categorias e comandos de sessão sem depender de hacks no Whisker.

## Temas claro e escuro

O pacote oferece duas variantes nativas e selecionáveis pelo XFCE:

- **BRASIL Clássico**: superfícies claras, controles claros e painel azul em acabamento vítreo.
- **BRASIL Clássico Escuro**: fundos azul-carvão, texto claro, campos de edição escuros, realce azul e bordas de janela coordenadas.

As duas variantes incluem CSS GTK3 e decoração própria do Xfwm4. As texturas laterais repetidas pelo Xfwm4 agora usam um perfil de bevel constante ao longo da altura, evitando que o gradiente reinicie a cada bloco; a textura inferior mantém cada linha uniforme ao longo da largura. A decoração foi ajustada para reservar 16 px para o ícone real do aplicativo na barra de título, usar botões de 20 px e fornecer arquivos próprios para os estados ativo, inativo, hover e pressionado. Os botões pressionados mantêm o gradiente na orientação correta e os quatro cantos das molduras têm recorte arredondado. As texturas repetidas das laterais e da base desenham apenas a borda externa de cada lado, sem linhas nas junções internas dos blocos, evitando o contorno segmentado. No desktop, abra **Alternar tema BRASIL** no menu de aplicativos para aplicar GTK e bordas de janelas de uma vez. A mesma opção também aparece em **Configurações → Aparência → Estilo** e em **Configurações → Gerenciador de Janelas → Estilo**.

Ao alternar o tema, o seletor também atualiza:
- o tema GTK3 do XFCE e a preferência de tema escuro do GTK3;
- a preferência GTK4 em `~/.config/gtk-4.0/settings.ini`;
- as chaves GSettings `org.gnome.desktop.interface gtk-theme` e `color-scheme`;
- a preferência de esquema de cores publicada pelo XDG Desktop Portal.

O pacote instala `xdg-desktop-portal-gtk` e suas dependências para que aplicações GTK4/Libadwaita e outros programas compatíveis com o portal recebam a preferência global de claro/escuro. O XFCE do Debian Trixie fornece `xfce-portals.conf` e seleciona o backend GTK por padrão. Aplicativos que já estavam abertos podem precisar ser reiniciados se não observarem mudanças de aparência durante a execução.

A preferência é um sinal de sistema: aplicações que oferecem um controle próprio de aparência ou que não implementam o esquema de cores do desktop podem ignorá-la. Aplicativos Qt também têm integração de tema independente; a troca não promete alterar automaticamente todo aplicativo de qualquer toolkit.
Na primeira sessão depois de atualizar o pacote, uma migração por usuário detecta se o tema BRASIL claro/escuro já estava ativo e sincroniza o esquema moderno apenas quando GSettings ainda está no valor padrão. Preferências explícitas e temas de terceiros não são sobrescritos.

A troca de tema não altera o papel de parede pessoal. Para usar o papel de parede escuro incluído, abra **Configurações → Área de trabalho** e escolha a imagem BRASIL escura. A opção clara continua sendo o padrão inicial; o usuário pode alternar quando desejar.

## Direitos autorais e licenças

O pacote não inclui marcas, logotipos, símbolos, ícones, sons, papéis de parede, fontes ou arquivos proprietários da Microsoft ou do Windows. O botão do menu usa o emblema vetorial original do BRASIL Linux. A folha GTK e os arquivos de configuração desenvolvidos neste projeto são licenciados sob GPL-3.0-or-later, salvo indicação em contrário.

Os ícones gerais usam o tema Breeze, empacotado pelo Debian e redistribuído sob suas próprias licenças; o BRASIL Linux não reivindica autoria sobre esse conjunto. Os aplicativos mantêm os ícones fornecidos pelos seus próprios pacotes e licenças.

## Diferenças restantes e próxima etapa visual

A barra de tarefas agora usa botões agrupados somente por ícones e o menu tem proporções mais compactas, mas isso é uma etapa intermediária, não a conclusão do tema. O tema de ícones ainda herda Breeze; a próxima etapa deve introduzir uma família BRASIL original e coerente para pastas, locais, dispositivos e aplicativos, com licenças abertas verificadas. O Thunar também precisa receber uma navegação lateral mais próxima de Favoritos, Bibliotecas e Computador, preservando suas funções nativas. A fidelidade final depende ainda de um iniciador BRASIL próprio e de uma revisão visual dos diálogos GTK, notificações e estados de janela na sessão Live.

## Componentes

- xfce4-panel: painel inferior, iniciador do menu, lista de janelas, bandeja do sistema e relógio.
- xfce4-whiskermenu-plugin: menu de duas áreas, favoritos, categorias, pesquisa e comandos de sessão.
- xfwm4: decoração de janelas e composição com sombras.
- Thunar: gerenciador de arquivos do XFCE.
- Tema GTK BRASIL-Classico: cores, gradientes, controles e estilos do menu.
- Emblema brasil-linux-menu.svg: ícone original do botão de menu.

## Identidade da sessão Live

A conta temporária criada pelo Debian Live continua usando o username técnico padrão, mas seu nome completo exibido na sessão é definido por `LIVE_USER_FULLNAME="BRASIL Linux"` em `/etc/live/config.conf.d/`. O `live-config` aplica esse valor quando cria a conta de autologin no boot Live. Isso muda o cabeçalho do Whisker Menu sem renomear a conta, alterar o login do sistema instalado ou interferir no perfil criado pelo Calamares.

## Configuração por usuário

As configurações padrão são instaladas em /etc/skel, para que novos usuários recebam o perfil na primeira criação. O pacote não substitui arquivos de configuração pertencentes aos pacotes Debian em /etc/xdg. O perfil grava o papel de parede nos caminhos de compatibilidade por monitor e no caminho por área de trabalho usado pelo XFCE 4.20; também ativa explicitamente a visualização de ícones e os atalhos padrão de pasta pessoal, sistema de arquivos, mídias removíveis e lixeira.

Alterações que o usuário fizer no próprio perfil permanecem sob controle dele. Na atualização APT, o autostart aplica somente padrões reconhecidos como antigos ou ausentes: rótulos da barra de tarefas, proporção do menu, wallpaper padrão Debian e preferências de ícones ainda não definidas. Um papel de parede pessoal, opções explícitas de ocultação de ícones e outros valores diferentes são preservados. Cada etapa da migração é executada uma vez por usuário e usa marcadores de versão separados. O tema GTK e as decorações Xfwm4 são ativos globais com o mesmo nome do tema, por isso recebem a nova arte durante o upgrade do pacote.

## Validação

O teste do pacote verifica o conteúdo do .deb, as opções do Whisker disponíveis na versão Debian Trixie, os caminhos das configurações, o CSS, o emblema original e a migração de perfil com preservação de valores personalizados. O pacote permanece sem ativos, marcas, logotipos, sons ou arquivos proprietários da Microsoft/Windows. Esses testes são estruturais; não substituem a inspeção visual e os testes de uso na sessão Live e numa instalação física.
