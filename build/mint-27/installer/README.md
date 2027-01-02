# Integração do instalador Linux Mint 27 Xfce

O instalador da edição Mint foi confirmado na ISO autenticada: pacote `live-installer` 2026.12.14.1, com `/usr/bin/live-installer` e código em `/usr/lib/live-installer/`. O sistema Live usa Casper 26.04.2 e uma única imagem `/casper/filesystem.squashfs`.

## Contrato que o overlay precisa preservar

A leitura do código original do instalador confirmou o fluxo:

1. O instalador reconhece a edição Mint quando existe `ubuntu-system-adjustments` ou quando `distro.like()` contém `ubuntu`. Portanto, `/etc/os-release` da BRASIL deve manter `ID_LIKE` incluindo `ubuntu`; o `ID=brasil` pode permanecer.
2. No modo Mint, ele espera a mídia em `/cdrom/casper`, usa `filesystem.squashfs`, `filesystem.manifest`, `filesystem.manifest-remove` e o diretório `/cdrom/pool`. Não renomear nem dividir esses caminhos.
3. Ele monta o SquashFS como origem e copia o sistema para `/target` com rsync, preservando ACLs, hardlinks e xattrs. Exclui diretórios transitórios como `/home`, `/dev`, `/proc`, `/sys`, `/tmp`, `/run`, `/mnt`, `/media`, `/source` e `/target`.
4. Depois remove somente os pacotes listados em `filesystem.manifest-remove`, limpa resíduos Casper/Live, configura usuário, fstab, initramfs e GRUB, e executa `mint-adjust.py` quando presente.
5. No fim, executa `apt-get autoremove`. Os pacotes BRASIL que precisam permanecer devem ser instalados como pacotes explicitamente manuais, com dependências corretas; não adicionar seus nomes à lista de remoção do Live.

## Regras para a derivação

- Aplicar os pacotes BRASIL ao rootfs extraído do único `filesystem.squashfs`; o Live Installer copiará esse rootfs para a instalação final.
- Manter `/etc/linuxmint/info`, os arquivos Mint, `/cdrom/casper`, `/cdrom/pool`, os manifests e a lógica do Live Installer.
- Atualizar `filesystem.manifest` após modificar o rootfs e revisar `filesystem.manifest-remove` sem incluir pacotes BRASIL.
- Não alterar o kernel, initrd, GRUB, ISOLINUX, pool de pacotes ou scripts Casper sem necessidade demonstrada.
- Não usar Calamares, Ubiquity, live-build ou o fluxo Xubuntu. Os arquivos e helpers Calamares específicos de Xubuntu foram removidos desta branch depois de confirmar que eram incompatíveis com a estrutura real da ISO.
- Não remover a política Mint `99-mintsysadm-keep-kernels` nem substituir a gestão de kernel oficial.
- Não instalar `snapd` ou aplicativos Snap. A biblioteca `libsnapd-glib` é dependência DEB do stack CUPS/PipeWire original e não equivale ao daemon Snap.

## Testes obrigatórios

Testar instalação real com o Live Installer original em BIOS e UEFI, verificando que os pacotes BRASIL permanecem após a remoção dos pacotes Live e o `apt-get autoremove`, que a identidade BRASIL/Mint é reconhecida, que o GRUB inicia e que o primeiro boot não executa tarefas de migração de kernel.
