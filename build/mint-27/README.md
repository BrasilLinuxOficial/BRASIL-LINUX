# Construção BRASIL-LINUX sobre Linux Mint 27 Xfce

Esta é a única cadeia de construção da distribuição: Linux Mint 27 "Adrien" Xfce (amd64), baseado em Ubuntu 26.04 LTS (Resolute). A ISO upstream é autenticada antes da remasterização; boot, Casper, sessão Live e Live Installer do Mint são preservados.

## Estado validado

- A ISO oficial Mint 27 Xfce é verificada por assinatura GPG e SHA-256.
- O GitHub Actions reutiliza a ISO upstream em cache e verifica os arquivos de checksum e assinatura em cada execução.
- A ISO BRASIL-LINUX derivada foi construída com sucesso.
- O usuário confirmou instalação e funcionamento em equipamento real, sem problemas relatados, incluindo os cinco pontos de validação pós-instalação previamente acordados.
- Os pacotes BRASIL foram instalados e suas dependências verificadas no rootfs Mint.
- A política de atualizações automáticas está limitada às origens Ubuntu Security/ESM Resolute, sem reinicialização automática e condicionada à alimentação AC.
- O repositório Google Chrome usa keyring dedicado; o navegador não é instalado por padrão.

## Contrato do instalador

A ISO contém um único `/casper/filesystem.squashfs`, kernel e initrd. A remasterização mantém o boot híbrido original (BIOS/ISOLINUX e UEFI/GRUB) e os metadados de boot por meio do xorriso.

O Live Installer Mint copia o rootfs para o destino, processa `filesystem.manifest-remove`, executa ajustes Mint e chama `apt-get autoremove`. Por isso, a receita atualiza os manifestos e marca os pacotes BRASIL como manuais. Não adicionar os pacotes BRASIL ao manifesto de remoção.

A ISO oficial já contém `live-installer`, `casper`, `mint-meta-core`, `mint-meta-xfce`, `mintinstall`, `mintupdate` e `slick-greeter`. Não adicionar cópias nem instalar outro instalador.

## Regras

- Preservar a identidade BRASIL-LINUX e os metadados upstream Mint/Ubuntu.
- Preservar gerenciamento de kernel e ferramentas de atualização Mint.
- Não incluir Snap/snapd; manter Flatpak/Flathub.
- Manter Multiverse e repositório APT oficial do Google Chrome, sem instalar Chrome por padrão.
- Não introduzir fontes ou pacotes de outra distribuição.
- Não alterar presets/configurações de áudio.
- Não adicionar componentes KDE/Cinnamon à edição Xfce.
- Não remover componentes da ISO Mint sem auditoria e testes.

## Workflows ativos

- `.github/workflows/verify-mint-27-base.yml`: autentica e inventaria a ISO oficial.
- `.github/workflows/validate-mint-27.yml`: valida sintaxe, política APT e pacotes BRASIL.
- `.github/workflows/test-mint-rootfs.yml`: testa os pacotes no rootfs oficial Mint.
- `.github/workflows/build-mint-27-iso.yml`: gera a ISO BRASIL-LINUX a partir da base autenticada.

A próxima etapa é concluir auditorias de compatibilidade, segurança, licenças e marcas. Não repetir testes já confirmados sem uma alteração funcional ou uma razão concreta.
