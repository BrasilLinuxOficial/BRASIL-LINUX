# Identidade visual do BRASIL-LINUX 27 Xfce

## Identidade do produto

O BRASIL-LINUX 27 Xfce mantém uma identidade visual própria sobre o ambiente Xfce fornecido pelo Linux Mint. A edição atual tem um único ambiente gráfico: Xfce. Não há perfil KDE ou sessão gráfica alternativa na ISO.

O pacote `brasil-wallpaper` fornece as imagens oficiais em 1920 × 1080 (16:9):

- `brasil-wallpaper-claro.jpg`;
- `brasil-wallpaper-escuro.jpg`.

Os arquivos são instalados em `/usr/share/backgrounds/brasil-linux/`. O usuário pode selecionar qualquer uma das imagens ou substituí-las por um papel de parede pessoal nas configurações do Xfce.

## Integração Xfce

O pacote `brasil-xfce-branding` aplica configurações nativas do Xfce para novos usuários, sem substituir arquivos de configuração pertencentes aos pacotes da base:

- tema GTK BRASIL-Clássico, desenvolvido pelo projeto;
- tema de janelas Xfwm4 BRASIL-Clássico;
- painel inferior e menu BRASIL;
- ícones BRASIL originais para os elementos que o projeto desenhou;
- Thunar como gerenciador de arquivos, com preferências de navegação e visualização;
- papel de parede BRASIL claro como padrão inicial;
- tema e fundo correspondentes na tela de login LightDM, quando suportados pela configuração instalada.

Os arquivos padrão de usuário ficam em `/etc/skel` e os recursos compartilhados em `/usr/share`. As configurações locais do usuário prevalecem depois da criação da conta.

Quando um ícone BRASIL ainda não existe, o ambiente usa o tema de ícones disponibilizado pela instalação Mint. O projeto não reivindica autoria sobre esses recursos upstream.

## Personalização

A marca não bloqueia personalizações. O usuário pode escolher outro papel de parede, tema GTK, decoração de janelas ou conjunto de ícones pelas ferramentas do Xfce. Alterações feitas pelo usuário não devem ser sobrescritas por atualizações normais do pacote.

## Licença da arte

A arte BRASIL é fornecida pelo projeto. A redistribuição e modificação da marca dependem das autorizações definidas pelo titular. Os componentes upstream do Linux Mint, Ubuntu, Xfce, firmware, drivers, fontes e demais programas mantêm suas próprias licenças. Não são incluídos ativos proprietários do Windows/Microsoft.
