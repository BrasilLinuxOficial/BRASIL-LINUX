# Configuração de build

Os arquivos em packages/ são listas para live-build. A disponibilidade dos pacotes depende dos componentes APT habilitados e da suite Debian. O build habilita main/contrib/non-free/non-free-firmware tanto na sessão live quanto nas fontes Deb822 usadas pelo Calamares. O manifesto inclui o metapacote Debian Live `live-task-non-free-firmware-pc` e firmwares adicionais para hardware comum. Isso amplia a cobertura de PCs, mas não significa que todo firmware especializado esteja instalado na ISO; o componente `non-free-firmware` mantém o catálogo Debian disponível para instalação posterior. Revisar licenças e política de redistribuição antes da release.

A imagem mantém o KDE Discover existente e adiciona suporte Flatpak pelo backend oficial `plasma-discover-backend-flatpak`. O Flathub é configurado como remoto de sistema a partir do `.flatpakrepo` oficial, sem desabilitar a verificação GPG.
