# BRASIL Linux Clássico — desktop XFCE

## Objetivo

O BRASIL Linux Clássico usa XFCE como ambiente leve e adota a organização tradicional de desktop popularizada pelo Windows 7: área de trabalho limpa, painel inferior de largura total, iniciador à esquerda, tarefas abertas, área de notificação à direita e relógio. A linguagem visual usa tons de azul, detalhes verdes e dourados, superfícies claras, gradientes, molduras realçadas e sombras.

A meta é alcançar alta fidelidade de composição, proporções e fluxo de uso, sem apresentar o sistema como Windows nem reutilizar seus arquivos visuais. A identidade, os desenhos e os ativos distribuídos são próprios do BRASIL Linux ou seguem licenças abertas verificadas.

## Menu e painel

O perfil fixa o painel XFCE na borda inferior, com 48 px de altura e ícones de 32 px. A configuração Xfconf mantém os IDs e as opções do painel dentro de uma única propriedade `panels`; o posicionamento inferior usa `p=10` (bottom-center no XFCE 4.20), não `p=6` (top-left). O botão inicial usa o emblema circular BRASIL original e abre o aplicativo `brasil-start-menu`, em GTK3, em vez do Whisker. O painel mantém atalhos fixos de Arquivos, Terminal e Localizador de Aplicativos; as janelas abertas ficam agrupadas por aplicativo, com ícones e sem rótulos permanentes. À direita ficam a bandeja do sistema e o relógio digital de duas linhas. A bandeja de status do XFCE usa ícones limitados a 24 px, em uma única linha com células quadradas de 48 px. O NetworkManager é iniciado exclusivamente em modo AppIndicator/StatusNotifier (`nm-applet --indicator`) por uma sobreposição XDG por usuário com o mesmo nome do autostart do Debian. A migração força essa entrada moderna também em contas existentes, substituindo comandos legados ou personalizados e removendo o backup obsoleto `nm-applet.desktop.bak` quando ele pertence ao NetworkManager. Se o autostart do sistema já tiver iniciado uma instância GtkStatusIcon antes da migração, ela é encerrada e substituída por `nm-applet --indicator` na sessão atual; uma instância moderna já ativa é preservada. Os rótulos do NetworkManager são removidos tanto de `known-legacy-items` quanto de `hidden-legacy-items`; entradas antigas de outros aplicativos, como Bluetooth e impressoras, são preservadas. A leitura das matrizes Xfconf usa `LC_ALL=C` para não depender do idioma da sessão. O autostart de propriedade do Debian não é alterado: a entrada de usuário com o mesmo identificador XDG o sobrepõe. Os botões de janelas usam os seletores `toggle` próprios do Window Buttons, com aparência diferente para normal, hover, janela ativa e clique; os ícones de janelas minimizadas mantêm a luminosidade integral e o menu de grupos admite títulos maiores para reduzir cortes. O menu próprio usa duas áreas: programas instalados à esquerda e pastas/recursos do sistema à direita. A busca filtra programas `.desktop` por palavras completas, aceitando prefixos sem diferenciar acentos (por exemplo, `tema` não encontra descrições que apenas contenham `sistema`); o comando Todos os programas mostra a lista completa e o botão de energia reúne bloqueio, suspensão, logout, reinicialização e desligamento. A janela se ancora acima do painel e acompanha a variante clara/escura ativa; se o tema for trocado enquanto o processo do menu permanece em memória, a janela atualiza a paleta imediatamente via notificação de XSettings do GTK3, sem reiniciar a sessão. O tema usa os ícones próprios de cada aplicativo e os nomes de pastas definidos pelo XDG; não copia imagens ou fontes proprietárias.

O menu próprio passa a oferecer a coluna de locais que faltava: Pasta pessoal, Documentos, Imagens, Músicas, Vídeos, Downloads, Computador, Rede, Painel de controle e Programas padrão. A lista da esquerda é alimentada pelos aplicativos realmente instalados, sem limitar a área a quatro favoritos fixos. Ainda não há histórico de frequência personalizado nem editor gráfico de favoritos; isso deve ser avaliado depois dos testes de uso. O menu é um componente BRASIL, não uma cópia do menu do Windows.

## Temas claro e escuro

O pacote oferece duas variantes nativas e selecionáveis pelo XFCE:

- **BRASIL Clássico**: superfícies claras, controles claros e painel azul em acabamento vítreo.
- **BRASIL Clássico Escuro**: fundos azul-carvão, texto claro, campos de edição escuros, realce azul e bordas de janela coordenadas.

As duas variantes incluem CSS GTK3 e decoração própria do Xfwm4. O menu do `xfce4-pulseaudio-plugin` recebe estilos GTK3 específicos para os controles de volume de saída e microfone (`#pulseaudio-button window scale`), com trilho, preenchimento e alça contrastantes e largura mínima de 128 px nas duas variantes. Menus de contexto e popovers recebem relevo, separadores e estados de foco/seleção; caixas de mensagem padronizam a área dos botões e diferenciam ações principais das destrutivas nas duas variantes. As notificações do `xfce4-notifyd` também usam balões próprios: fundo azul vítreo no tema claro, azul-carvão no escuro, título e corpo com hierarquia tipográfica, botões de ação e indicadores de progresso coordenados. O daemon permanece o componente padrão do XFCE; o CSS é aplicado pelo seletor oficial `#XfceNotifyWindow`. As barras de título GTK com decoração do lado do cliente recebem estados próprios para minimizar/maximizar e fechar (incluindo realce vermelho de fechamento), inclusive no estado inativo. Na bandeja inferior, apenas o início da área de notificação tem divisória; áudio, energia e relógio não ficam separados por linhas verticais individuais. Aplicações que desenham sua própria barra de abas ou controles podem substituir parte do tema do sistema, portanto devem ser avaliadas individualmente. As texturas laterais repetidas pelo Xfwm4 agora usam um perfil de bevel constante ao longo da altura, evitando que o gradiente reinicie a cada bloco; a textura inferior mantém cada linha uniforme ao longo da largura. A decoração foi ajustada para reservar 16 px para o ícone real do aplicativo na barra de título, usar botões de 20 px e fornecer arquivos próprios para os estados ativo, inativo, hover e pressionado. Os botões pressionados mantêm o gradiente na orientação correta e os quatro cantos das molduras têm recorte arredondado. As texturas repetidas das laterais e da base desenham apenas a borda externa de cada lado, sem linhas nas junções internas dos blocos, evitando o contorno segmentado. No desktop, abra **Alternar tema BRASIL** no menu de aplicativos para aplicar GTK e bordas de janelas de uma vez. A mesma opção também aparece em **Configurações → Aparência → Estilo** e em **Configurações → Gerenciador de Janelas → Estilo**.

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

O tema de ícones **BRASIL** fornece desenhos SVG originais para pastas, locais, computador, rede e unidades removíveis/ópticas. Para a bandeja, também cobre os nomes `nm-signal-*` usados pelo applet do NetworkManager, com cinco níveis de sinal Wi-Fi e variantes simbólicas; barras verticais ascendentes, com preenchimento claro para níveis ativos, cinza para os inativos e contorno azul-escuro, mantêm contraste sobre o painel azul. Isso não altera o applet, o serviço de rede nem o plugin de bandeja do XFCE. O tema herda o Breeze do Debian como fallback para nomes ainda não cobertos; ícones de outros aplicativos continuam vindo dos pacotes correspondentes e mantêm suas licenças. O projeto não reivindica autoria sobre os ativos Breeze ou sobre ícones de terceiros.

## Diferenças restantes e próxima etapa visual

A configuração inicial do Thunar agora usa lista detalhada, trilha de pastas, atalhos laterais, ordenação por nome e barra de status; a lixeira pede confirmação antes de receber arquivos. O CSS do tema também refina a barra de ferramentas, os botões da trilha e o realce da navegação. Ainda é necessário conferir o resultado numa sessão Live e instalação física, inclusive em resoluções HiDPI. A família BRASIL precisa ser ampliada para tipos MIME, ações e outros estados. Permanecem pendentes a inspeção de miniaturas, diálogos GTK, notificações, estados de seleção e integração de temas Qt. O tema completo não deve ser declarado concluído antes dessas verificações.

## Componentes

- xfce4-panel: painel inferior, iniciador do menu, lista de janelas, bandeja do sistema e relógio.
- brasil-start-menu: iniciador próprio GTK3, lista de aplicativos, locais XDG, pesquisa e comandos de energia.
- xfwm4: decoração de janelas e composição com sombras.
- Thunar: gerenciador de arquivos do XFCE.
- Tema GTK BRASIL-Classico: cores, gradientes, controles e estilos do menu.
- Emblema brasil-linux-menu.svg: ícone original do botão de menu.

## Identidade da sessão Live

A conta temporária criada pelo Debian Live continua usando o username técnico padrão, mas seu nome completo exibido na sessão é definido por `LIVE_USER_FULLNAME="BRASIL Linux"` em `/etc/live/config.conf.d/`. O `live-config` aplica esse valor quando cria a conta de autologin no boot Live. O menu BRASIL usa o nome completo da sessão sem renomear a conta técnica, alterar o login do sistema instalado ou interferir no perfil criado pelo Calamares.

## Configuração por usuário

As configurações padrão são instaladas em /etc/skel, para que novos usuários recebam o perfil na primeira criação. O tema de ícones BRASIL é selecionado no XSettings, GTK3 e GTK4. O canal nativo do Thunar também recebe os padrões de navegação e visualização. Na migração de perfis existentes, somente a antiga escolha Breeze é substituída; outros temas são preservados, e as opções do Thunar são preenchidas apenas quando ainda não existem. O pacote não substitui arquivos de configuração pertencentes aos pacotes Debian em /etc/xdg. O perfil grava o papel de parede nos caminhos de compatibilidade por monitor e no caminho por área de trabalho usado pelo XFCE 4.20; também ativa explicitamente a visualização de ícones e os atalhos padrão de pasta pessoal, sistema de arquivos, mídias removíveis e lixeira. Os rótulos dos ícones usam texto branco com sombra escura, fundo transparente no estado normal e realce azul translúcido na seleção, mantendo contraste sobre papéis de parede claros e escuros. O estilo usa os seletores GTK próprios do `XfdesktopIconView`; também evita propriedades de foco GTK obsoletas que geravam avisos no `xfce4-notifyd`.

Alterações que o usuário fizer no próprio perfil permanecem sob controle dele. Na atualização APT, o autostart aplica somente padrões reconhecidos como antigos ou ausentes: rótulos da barra de tarefas, substituição do plugin Whisker original pelo lançador BRASIL, wallpaper padrão Debian e tema de ícones Breeze anterior. Um tema de ícones diferente, papel de parede pessoal, opções explícitas de ocultação de ícones e outros valores personalizados são preservados. Cada etapa da migração é executada uma vez por usuário e usa marcadores de versão separados. O tema GTK e as decorações Xfwm4 são ativos globais com o mesmo nome do tema, por isso recebem a nova arte durante o upgrade do pacote.

## Validação

O teste do pacote verifica o conteúdo do .deb, a entrada do menu GTK3, os aplicativos `.desktop`, os caminhos XDG, os temas claro/escuro, o CSS, o emblema original e a migração do plugin de painel com preservação de configurações personalizadas. O pacote permanece sem ativos, marcas, logotipos, sons ou arquivos proprietários da Microsoft/Windows. Esses testes são estruturais; não substituem a inspeção visual e os testes de uso na sessão Live e numa instalação física.
