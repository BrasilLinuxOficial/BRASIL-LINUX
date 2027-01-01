# BRASIL-LINUX sobre Linux Mint 27 Xfce

Esta é a área ativa de migração para Linux Mint 27 "Adrien" Xfce (amd64), baseado em Ubuntu 26.04 Resolute. O objetivo é derivar a ISO oficial, preservar o boot e o Live Installer Mint e aplicar somente overlays e pacotes BRASIL auditados.

## Estado real

- A ISO oficial Mint 27 Xfce foi baixada, autenticada por assinatura GPG e SHA-256 e inventariada com sucesso no workflow `verify-mint-27-base.yml` (execução 3).
- O cache do GitHub Actions reutiliza a ISO entre execuções; os checksums e a assinatura continuam sendo baixados e verificados em cada execução.
- O inventário inicial identificou o SquashFS em `/casper`, mas a inspeção detalhada de fontes APT, keyrings, pacotes e Live Installer ainda está em andamento.
- Ainda não existe builder Mint nem ISO BRASIL-LINUX instalável. Não declarar a migração concluída antes dos testes BIOS/UEFI, instalação, Snap, APT e hardware.

## Verificação da ISO-base

Use a ISO indicada na [página oficial Linux Mint 27 Xfce](https://www.linuxmint.com/edition.php?id=330) e os arquivos `sha256sum.txt` e `sha256sum.txt.gpg` do mesmo canal. A chave e o fingerprint são verificados conforme o [guia oficial do Mint](https://linuxmint-installation-guide.readthedocs.io/en/latest/verify.html).

```bash
gpg --keyserver hkp://keys.openpgp.org:80 --recv-key 27DEB15644C6B3CF3BD7D291300F846BA25BAE09
gpg --export --armor 27DEB15644C6B3CF3BD7D291300F846BA25BAE09 > linuxmint-signing-key.asc

bash build/mint-27/verify-base-iso.sh \
  linuxmint-27-xfce-64bit.iso sha256sum.txt sha256sum.txt.gpg linuxmint-signing-key.asc
```

Nunca altere a ISO original. Extração e remasterização devem ocorrer em diretório descartável, após autenticação.

## Achados confirmados na ISO oficial\n\n- A ISO contém um único `/casper/filesystem.squashfs` (SquashFS xz, aproximadamente 2,68 GiB), `/casper/vmlinuz` e `/casper/initrd.lz`; não usa as camadas `minimal.squashfs` / `minimal.standard.squashfs` da antiga receita Xubuntu.\n- Boot BIOS via ISOLINUX e UEFI via EFI/GRUB foram encontrados.\n- O rootfs contém `live-installer` 2026.12.14.1, `casper` 26.04.2, `mint-meta-core` e `mint-meta-xfce`; não instalar novamente os metapacotes Mint.\n- O manifesto contém 2.028 entradas com nomes únicos; nenhuma duplicação de pacote foi encontrada nessa captura.\n- As fontes oficiais já incluem Mint `adrien` (`main upstream import backport`) e Ubuntu `resolute`, `resolute-updates`, `resolute-backports` e `resolute-security`, com `main restricted universe multiverse`. Multiverse já está ativo na ISO original.\n- Flatpak, `mintinstall` (Gerenciador de Aplicativos), `mintupdate` (Gerenciador de Atualizações) e `slick-greeter` já estão instalados. O painel/menu BRASIL deve chamar esses componentes Mint; não instalar GNOME Software nem outro greeter. O repositório APT oficial do Google Chrome será adicionado por `configure-google-chrome-repo.sh`, com keyring dedicado e fingerprint primário Google validado. A fonte será amd64/stable/main; o navegador não será instalado por padrão.\n- Não há pacote `snapd` nem arquivo `.snap` na captura. A própria ISO já inclui `/etc/apt/preferences.d/nosnap.pref`, que fixa `snapd` em prioridade `-10`. Há `libsnapd-glib-2-1`, uma biblioteca DEB exigida por componentes CUPS/PipeWire do próprio Mint; não é o daemon Snap nem um aplicativo Snap e não deve ser removida sem reconstruir dependências upstream.\n- `linux-generic` e `linux-image-generic` são fornecidos pela base oficial. O Mint também instala a política `99-mintsysadm-keep-kernels`; BRASIL não deve substituir a gestão de kernel Mint.\n\n## Contrato do Live Installer\n\nO código original autenticado foi inspecionado: o instalador monta `/cdrom/casper/filesystem.squashfs`, copia o rootfs para `/target` com rsync, remove apenas os pacotes listados em `filesystem.manifest-remove`, executa `mint-adjust.py` e termina com `apt-get autoremove`. A derivação deverá atualizar os manifests e marcar os pacotes BRASIL como manuais, sem alterar o fluxo de instalação. O `ID_LIKE` BRASIL mantém `ubuntu`, exigido pelo reconhecimento do instalador Mint.\n\n## Estratégia de instalação

O Mint 27 usa o Live Installer do próprio Mint. Os arquivos em `build/installer/` e os testes Calamares são artefatos históricos da receita Xubuntu; não são uma cadeia ativa para Mint e não podem ser copiados para o novo builder. A documentação de integração está em `build/mint-27/installer/README.md`.

Não adicionar Calamares, Ubiquity, live-build, livecd-rootfs, seeds Xubuntu, hooks Casper personalizados ou `mint-meta-xfce` presumidos. Primeiro inspecionar o instalador e os arquivos reais da ISO, depois escolher um método de overlay que preserve o fluxo de instalação oficial.

## Compatibilidade dos pacotes

Consulte `docs/audits/mint-27-package-compatibility.md`. O migrador de kernel Debian não faz parte do pacote `brasil-release`; o pacote também não deve impor `linux-generic`. O gerenciamento de kernels permanece com as ferramentas oficiais Mint.

A política `unattended-upgrades` destina-se somente aos pockets Ubuntu Security/ESM Resolute. Ela não deve tratar o repositório Mint `adrien` como se fosse um pocket Ubuntu. Opt-outs e configurações locais devem ser preservados. A validação ainda precisa ocorrer em rootfs Mint real.

## Próximas etapas

1. Concluir o inventário detalhado do rootfs, fontes APT, keyrings, manifests, initrd e Live Installer.
2. Comparar os pacotes instalados reais com a lista de pacotes BRASIL; só declarar duplicidade quando houver evidência.
3. Validar dependências dos .deb com os índices Mint/Ubuntu e instalar/remover em rootfs Mint descartável.
4. Adaptar a identidade, branding, Flatpak/Flathub, Chrome APT e Multiverse sem instalar Snap/snapd.
5. Criar builder idempotente de derivação, com verificação da ISO de entrada e auditoria de todas as camadas.
6. Testar boot UEFI/BIOS e instalação real antes de aposentar definitivamente a receita Xubuntu antiga.

## Workflows

- `.github/workflows/verify-mint-27-base.yml`: autentica e inventaria a ISO oficial.
- `.github/workflows/validate-mint-27.yml`: testa sintaxe, política APT e pacotes BRASIL.


### Boot e remasterização

A inspeção da ISO agora deve arquivar `/.disk/mkisofs`, os arquivos de menu GRUB/ISOLINUX e os relatórios El Torito/system area do xorriso. O GRUB da ISO usa um UUID fixo para localizar o volume Casper; portanto, a remasterização deve substituir os arquivos dentro da ISO original e reproduzir os metadados de boot com xorriso (`-boot_image any replay`). Não reconstruir o ISO do zero com `mkisofs`, pois isso pode alterar o UUID e quebrar o boot. A auditoria de rootfs também executa `mint-adjust.py` para confirmar que o ajuste Mint oculta `xfce4-file-manager.desktop` sem ocultar o lançador `thunar.desktop` usado pelo painel BRASIL.


A inspeção também arquiva `/.disk/casper-uuid-generic`, `/.disk/live-uuid` e o marcador `/.disk/mint_iso`. O UUID Casper usado nas entradas GRUB/ISOLINUX deve ser preservado exatamente; os rótulos e metadados visíveis podem ser adaptados sem alterar esse identificador. As imagens de splash BIOS e GRUB também são capturadas para planejar a identidade visual de boot.
