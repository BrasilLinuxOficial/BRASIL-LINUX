# Integração do instalador Linux Mint 27 Xfce

O instalador da edição Mint deve ser o Live Installer fornecido pela própria ISO Linux Mint 27 Xfce. Não usar Calamares, Ubiquity, Casper customizado ou os módulos em `build/installer/`.

Os arquivos `build/installer/*.conf`, `scripts/prepare-calamares-target.sh`, `scripts/cleanup-calamares-target.sh` e os testes `scripts/tests/test-calamares-*.sh` pertencem à receita Xubuntu anterior. Estão preservados para auditoria, mas são **legado inativo** e não devem ser chamados por workflows ou pelo futuro builder Mint.

Antes de implementar qualquer integração:
1. Extrair e inventariar o conteúdo da ISO oficial autenticada.
2. Identificar o pacote/binário, unidades, desktop entries, scripts e fluxo real do Live Installer.
3. Confirmar como o instalador transfere o sistema Live para o destino e quais arquivos ele preserva/gera.
4. Definir overlays que sejam aplicados tanto à sessão Live quanto ao sistema instalado, sem duplicar pacotes ou substituir o instalador.
5. Testar instalação completa em UEFI e BIOS, incluindo partições, bootloader, criptografia quando suportada e primeiro boot.

Não copiar arquivos de configuração Calamares para o instalador Mint.
