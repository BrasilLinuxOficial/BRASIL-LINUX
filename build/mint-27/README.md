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

## Estratégia de instalação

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
