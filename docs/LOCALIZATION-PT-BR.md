# Localização padrão — português do Brasil

A ISO principal do BRASIL Linux usa português do Brasil (`pt_BR.UTF-8`) e teclado brasileiro ABNT2 como padrão genérico. Essas configurações pertencem ao sistema-base e se aplicam tanto ao KDE Plasma quanto ao Xfce instalado opcionalmente.

O manifesto inclui os pacotes Debian `locales`, `console-setup` e `keyboard-configuration`, além das tarefas oficiais `task-brazilian-portuguese` e `task-brazilian-portuguese-desktop`. A tarefa `task-brazilian-portuguese-kde-desktop` complementa as traduções específicas do Plasma. O Xfce usa as traduções disponibilizadas pelos próprios pacotes Debian do ambiente.

O live-build passa `locales=pt_BR.UTF-8 keyboard-model=pc105 keyboard-layouts=br keyboard-variants=abnt2` em `--bootappend-live`, conforme o manual do Debian Live. Antes do snapshot que o Calamares instala, `scripts/configure-ptbr-defaults.sh` gera `pt_BR.UTF-8` e `en_US.UTF-8` com `locale-gen` e grava `LANG=pt_BR.UTF-8` no caminho canônico do Debian Trixie, `/etc/locale.conf`. No Trixie, `/etc/default/locale` é um link de compatibilidade para `../locale.conf`; o helper preserva esse link e valida que ele aponta para dentro do rootfs. Se o caminho legado for um arquivo regular, também o mantém sincronizado. A configuração do teclado define em `/etc/default/keyboard` o modelo `pc105`, o layout `br`, a variante `abnt2` e deixa as opções adicionais vazias. O build verifica a disponibilidade das definições XKB e do locale compilado.

## ThinkPad T495 e outros ThinkPads

O XKB mantido pelo Debian disponibiliza a variante `br(thinkpad)`, identificada como "Portuguese (Brazil, IBM/Lenovo ThinkPad)". Ela inclui `br(abnt2)` e acrescenta um mapeamento específico para a tecla Ctrl direita, onde ficam as funções barra, interrogação e grau em teclados ThinkPad ABNT2.

Para configurar manualmente um ThinkPad com teclado brasileiro ABNT2:

```ini
XKBMODEL="pc105"
XKBLAYOUT="br"
XKBVARIANT="thinkpad"
XKBOPTIONS=""
```

No Calamares, escolha a variante "Português (Brasil, IBM/Lenovo ThinkPad)" na página do teclado. Depois de instalado, ela também pode ser escolhida nas configurações de teclado do ambiente gráfico. O modelo físico e as legendas do teclado devem corresponder ao padrão brasileiro; um T495 com teclado ANSI ou de outro país deve usar o layout correspondente ao teclado real.

A ISO não força `br(thinkpad)` globalmente, pois isso mudaria a posição da barra/interrogação para teclados ABNT2 externos e outros computadores. O padrão genérico continua sendo `br(abnt2)`; a variante ThinkPad fica disponível para seleção quando o hardware exigir.

A localização cobre os componentes Debian/KDE com traduções pt_BR publicadas e os componentes Xfce traduzidos pelos pacotes Debian. Aplicativos de terceiros, páginas web e conteúdo sem tradução disponível podem continuar aparecendo em outro idioma.

## Referências oficiais

- Debian Live Manual — parâmetros de locale e teclado: https://live-team.pages.debian.net/live-manual/html/live-manual.en.html
- Debian Trixie — tarefa de idioma do KDE brasileiro: https://packages.debian.org/trixie/task-brazilian-portuguese-kde-desktop
- Debian Trixie — tarefa de idioma geral para desktop: https://packages.debian.org/trixie/task-brazilian-portuguese-desktop
- Debian Trixie — variante XKB br(thinkpad): https://manpages.debian.org/trixie/xkb-data/xkeyboard-config.7.en.html
- Debian Trixie — /etc/default/keyboard: https://manpages.debian.org/trixie/keyboard-configuration/keyboard.5.en.html

A configuração genérica segue o formato documentado pelo Debian Wiki para ABNT2: modelo `pc105`, layout `br` e variante `abnt2`. As opções globais permanecem vazias para não remapear a tecla Alt esquerda e interferir em atalhos comuns; o layout brasileiro mantém seu comportamento normal de terceiro nível.
