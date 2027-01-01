# Integração do instalador Linux Mint 27 Xfce

O instalador da edição Mint foi confirmado na ISO autenticada: pacote `live-installer` 2026.12.14.1, com `/usr/bin/live-installer` e código em `/usr/lib/live-installer/`. O sistema Live também usa Casper 26.04.2 e uma única imagem `/casper/filesystem.squashfs`. O instalador da edição Mint deve ser preservado. Não usar Calamares, Ubiquity, Casper customizado ou os módulos em `build/installer/`.

Os arquivos e helpers Calamares específicos de Xubuntu foram removidos desta branch depois de confirmar que não eram usados pelos workflows Mint e que esperavam camadas Casper inexistentes na ISO oficial. A lista antiga `installer-calamares.list.chroot` permanece somente dentro de `build/ubuntu-26.04/`, que está isolado como legado. Nenhum desses componentes deve ser chamado pelo futuro builder Mint.

Antes de implementar qualquer integração:
1. Extrair e inventariar o conteúdo da ISO oficial autenticada.
2. Identificar o pacote/binário, unidades, desktop entries, scripts e fluxo real do Live Installer.
3. Confirmar como o instalador transfere o sistema Live para o destino e quais arquivos ele preserva/gera.
4. Definir overlays que sejam aplicados tanto à sessão Live quanto ao sistema instalado, sem duplicar pacotes ou substituir o instalador.
5. Testar instalação completa em UEFI e BIOS, incluindo partições, bootloader, criptografia quando suportada e primeiro boot.

Não copiar arquivos de configuração Calamares para o instalador Mint.
