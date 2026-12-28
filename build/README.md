# Configuração de build

Os arquivos em `packages/` são listas para live-build. A disponibilidade dos pacotes depende dos componentes APT habilitados e da suite Debian. O build habilita main/contrib/non-free/non-free-firmware tanto na sessão live quanto nas fontes Deb822 usadas pelo Calamares. O manifesto inclui o metapacote Debian Live `live-task-non-free-firmware-pc` e firmwares adicionais para hardware comum. Isso amplia a cobertura de PCs, mas não significa que todo firmware especializado esteja instalado na ISO; o componente `non-free-firmware` mantém o catálogo Debian disponível para instalação posterior. Revisar licenças e política de redistribuição antes da release.

A imagem mantém o KDE Discover existente e adiciona suporte Flatpak pelo backend oficial `plasma-discover-backend-flatpak`. O Flathub é configurado como remoto de sistema a partir do `.flatpakrepo` oficial, sem desabilitar a verificação GPG.

A ISO principal mantém o KDE Plasma instalado localmente. O Calamares oferece, como opção desmarcada, a instalação do Xfce pela internet. Os dois ambientes compartilham os pacotes de sistema, idioma, teclado e identidade BRASIL Linux; o pacote `brasil-xfce-branding` instala os padrões de tema, ícones e papel de parede do Xfce sem adicionar LightDM nem outro centro de programas. O SDDM continua sendo o único gerenciador de login.

A ISO usa português do Brasil como idioma padrão (`pt_BR.UTF-8`) e ABNT2 como layout genérico (`XKBMODEL=pc105`, `XKBLAYOUT=br`, `XKBVARIANT=abnt2`). Em ThinkPads com teclado físico ABNT2, a variante XKB específica `br(thinkpad)` (`XKBVARIANT=thinkpad`) pode ser escolhida no Calamares ou nas configurações de teclado; ela não é imposta globalmente para não alterar o comportamento de teclados comuns.
