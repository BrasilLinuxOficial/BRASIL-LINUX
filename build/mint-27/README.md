# BRASIL-LINUX sobre Linux Mint 27 Xfce

Área ativa da migração para Linux Mint 27 "Adrien" Xfce (amd64), baseado em Ubuntu 26.04 Resolute. A estratégia é derivar a ISO oficial, preservar o boot e o Live Installer Mint e aplicar somente overlays e pacotes BRASIL auditados.

## Estado real

- A ISO oficial Mint 27 Xfce foi autenticada por assinatura GPG e SHA-256.
- O cache do GitHub Actions reutiliza a ISO; checksums e assinatura são baixados e verificados em cada execução.
- O rootfs real da ISO foi extraído e recebeu os pacotes BRASIL com recomendações APT padrão. A resolução de dependências e a simulação de autoremove passaram.
- A política de segurança foi validada no rootfs Mint: somente Ubuntu Security/ESM Resolute, sem reinicialização automática e com execução limitada à alimentação AC.
- O teste validou o repositório oficial Google Chrome, com keyring dedicado; o APT encontra candidato, mas Chrome não é instalado.
- O teste executa `mint-adjust.py` e confirma que o Mint oculta `xfce4-file-manager.desktop`, sem ocultar `thunar.desktop`, usado pelo painel BRASIL.
- Ainda não existe builder Mint nem ISO BRASIL-LINUX instalável. O builder inicial foi criado: instala os pacotes, atualiza manifesto/tamanho, aplica splash BRASIL e remasteriza a ISO original com xorriso replay. A primeira execução de build ainda precisa ser validada antes de disponibilizar uma ISO.

## Verificação da ISO-base

Use a [página oficial Linux Mint 27 Xfce](https://www.linuxmint.com/edition.php?id=330) e os arquivos `sha256sum.txt` e `sha256sum.txt.gpg` do mesmo canal. A chave e o fingerprint são verificados conforme o [guia oficial do Mint](https://linuxmint-installation-guide.readthedocs.io/en/latest/verify.html).

```bash
gpg --keyserver hkp://keys.openpgp.org:80 --recv-key 27DEB15644C6B3CF3BD7D291300F846BA25BAE09
gpg --export --armor 27DEB15644C6B3CF3BD7D291300F846BA25BAE09 > linuxmint-signing-key.asc

bash build/mint-27/verify-base-iso.sh \
  linuxmint-27-xfce-64bit.iso sha256sum.txt sha256sum.txt.gpg linuxmint-signing-key.asc
```

Nunca altere a ISO original. Extração e remasterização devem ocorrer em diretório descartável, após autenticação.

## Achados confirmados na ISO oficial

- A ISO contém um único `/casper/filesystem.squashfs` (SquashFS xz, aproximadamente 2,68 GiB), `/casper/vmlinuz` e `/casper/initrd.lz`; não usa as camadas `minimal.squashfs` / `minimal.standard.squashfs` da antiga receita Xubuntu.
- O boot é híbrido: BIOS via ISOLINUX e UEFI via EFI/GRUB.
- O rootfs contém `live-installer` 2026.12.14.1, `casper` 26.04.2, `mint-meta-core` e `mint-meta-xfce`; não instalar novamente os metapacotes Mint.
- O manifesto contém 2.028 entradas com nomes únicos; nenhuma duplicação de pacote foi encontrada nessa captura.
- As fontes oficiais já incluem Mint `adrien` (`main upstream import backport`) e Ubuntu `resolute`, `resolute-updates`, `resolute-backports` e `resolute-security`, com `main restricted universe multiverse`. Multiverse já está ativo.
- Flatpak, `mintinstall`, `mintupdate` e `slick-greeter` já estão instalados. O painel/menu BRASIL usa os componentes Mint; não instalar GNOME Software nem outro greeter.
- O repositório APT oficial Google Chrome é configurado por `configure-google-chrome-repo.sh`, com keyring dedicado e fingerprint primário Google validado. A fonte é amd64/stable/main; o navegador permanece ausente.
- Não há pacote `snapd` nem arquivo `.snap`. A ISO já inclui `/etc/apt/preferences.d/nosnap.pref`, que fixa `snapd` em prioridade `-10`. `libsnapd-glib-2-1` é uma biblioteca DEB exigida por componentes CUPS/PipeWire do Mint; não é o daemon Snap e deve ser preservada.
- `linux-generic` e `linux-image-generic` são fornecidos pela base oficial. O Mint também instala `99-mintsysadm-keep-kernels`; BRASIL não deve substituir a gestão de kernels Mint.
- `brasil-release` está na versão 1.0.6 e não recomenda mais o antigo `brasil-bluez-obex-policy`. O pacote KDE T495, o greeter LightDM GTK e integrações GNOME antigas não entram na edição Xfce.

## Contrato do Live Installer

O instalador autenticado monta `/cdrom/casper/filesystem.squashfs`, copia o rootfs para `/target`, remove apenas os pacotes listados em `filesystem.manifest-remove`, executa `mint-adjust.py` e termina com `apt-get autoremove`. A derivação deve atualizar `filesystem.manifest` e `filesystem.size`, manter `filesystem.manifest-remove` sem pacotes BRASIL e marcar os pacotes BRASIL como manuais. O `ID_LIKE` BRASIL mantém `ubuntu`, exigido pelo reconhecimento do instalador Mint.

Os ajustes Mint são preservados. O painel BRASIL usa `thunar.desktop`, não a entrada `xfce4-file-manager.desktop` que o Mint oculta. Os ajustes de som e demais regras upstream não são modificados nesta etapa.

## Compatibilidade dos pacotes

Consulte `docs/audits/mint-27-package-compatibility.md`. O migrador de kernel Debian não faz parte do pacote `brasil-release`; o pacote também não impõe `linux-generic`. O gerenciamento de kernels permanece com as ferramentas oficiais Mint.

A política `unattended-upgrades` foi testada em rootfs Mint real: somente Ubuntu Security/ESM Resolute, sem pockets Mint tratados como Ubuntu, sem reinicialização automática e com `OnlyOnACPower=true`. A configuração periódica padrão do Ubuntu foi preservada. O repositório Google Chrome fica disponível para instalação/atualização manual, fora da política de atualização automática de segurança.

## Boot e remasterização

A auditoria captura `/.disk/mkisofs`, os menus GRUB/ISOLINUX, os relatórios El Torito/system area, `/.disk/casper-uuid-generic`, `/.disk/live-uuid`, o marcador `/.disk/mint_iso` e as imagens de splash. O GRUB usa UUID fixo para localizar o volume Casper; preserve exatamente esses marcadores.

A remasterização deve substituir arquivos dentro da ISO original e reproduzir os metadados de boot com xorriso (`-boot_image any replay`). Não reconstruir a ISO do zero com `mkisofs`, pois isso pode alterar UUID, MBR, GPT ou catálogo El Torito e quebrar o boot. Rótulos e menus visíveis podem ser adaptados sem mudar os UUIDs nem o fluxo do Live Installer.

## Próximas etapas

1. Executar o workflow manual `build-mint-27-iso.yml` e corrigir eventuais problemas na remasterização.
2. Verificar checksum, UUID Casper/Live, MBR/GPT, catálogo El Torito, GRUB e ISOLINUX na ISO resultante.
3. Testar boot BIOS/UEFI e instalação em VM.
4. Testar em hardware ThinkPad T495 antes de aposentar a receita Xubuntu antiga.

## Workflows

- `.github/workflows/verify-mint-27-base.yml`: autentica e inventaria a ISO oficial.
- `.github/workflows/validate-mint-27.yml`: testa sintaxe, política APT e pacotes BRASIL.
- `.github/workflows/test-mint-rootfs.yml`: instala e valida os pacotes no rootfs oficial Mint, incluindo Chrome APT e ajustes pós-instalação.
- `.github/workflows/build-mint-27-iso.yml`: gera manualmente a ISO BRASIL-LINUX a partir da base autenticada.
