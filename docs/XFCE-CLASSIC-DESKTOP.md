# Desktop BRASIL Clássico — Xfce

## Perfil atual

O BRASIL-LINUX 27 Xfce usa o ambiente Xfce fornecido pelo Linux Mint 27. O pacote `brasil-xfce-branding` aplica a identidade visual BRASIL sobre os componentes do Xfce sem criar uma segunda sessão gráfica.

O menu inicial usa o aplicativo BRASIL `brasil-start-menu`, desenvolvido em GTK3. O painel inferior reúne o menu, atalhos, janelas abertas, área de notificação e relógio. Os detalhes podem variar conforme a resolução, os plugins disponíveis e as preferências do usuário.

## Identidade visual

O perfil inclui:
- tema GTK BRASIL-Clássico;
- decoração de janelas Xfwm4 BRASIL-Clássico;
- emblema vetorial BRASIL para o menu;
- tema de ícones BRASIL para os elementos desenhados pelo projeto;
- papel de parede BRASIL;
- preferências do Thunar para navegação e visualização.

Os recursos BRASIL são instalados em caminhos compartilhados e as preferências iniciais em `/etc/skel`. A configuração de novos usuários não deve substituir arquivos de propriedade dos pacotes Mint/Ubuntu em `/etc/xdg`.

## Menu e painel

O menu BRASIL apresenta programas instalados a partir de arquivos `.desktop`, atalhos para locais e ações de energia. A pesquisa filtra os programas disponíveis; ela não instala aplicativos nem altera o APT.

O painel usa os plugins e mecanismos nativos do Xfce. Integrações de rede, Bluetooth, energia, volume e relógio dependem dos respectivos serviços e aplicativos instalados na base. O pacote de branding não deve encerrar serviços de sistema nem iniciar gerenciadores de rede concorrentes.

## Temas e personalização

O usuário pode escolher outro tema, papel de parede ou conjunto de ícones. A atualização do pacote deve preservar preferências pessoais e migrar somente valores antigos reconhecidos pelo projeto, sem substituir escolhas personalizadas.

Não são redistribuídos ativos proprietários do Windows/Microsoft. Ícones e recursos de terceiros permanecem sujeitos às licenças e autoria upstream.

## Instalação

O ambiente Live e o sistema instalado usam a imagem Linux Mint 27 Xfce e o Live Installer oficial do Mint. Não há instalador alternativo, nem uma etapa paralela de extração de outro perfil de desktop. A instalação e o primeiro boot devem ser testados na ISO Mint identificada, não em imagens históricas de outras bases.
