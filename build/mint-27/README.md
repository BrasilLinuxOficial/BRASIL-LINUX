# BRASIL-LINUX sobre Linux Mint 27 Xfce

Este diretório é a nova área de migração para Linux Mint 27 "Adrien" Xfce (amd64), baseado em Ubuntu 26.04 Resolute.

**A cadeia Mint está na etapa de autenticação e inventário da ISO-base; ainda não é um construtor da ISO BRASIL.** O workflow `verify-mint-27-base.yml` baixa a ISO estável oficial, valida assinatura e SHA-256 e publica o inventário. O workflow `validate-mint-27.yml` testa os pacotes BRASIL sem montar uma imagem. Não reutilize o construtor Xubuntu/Canonical: o Mint 27 usa Live Installer e composição própria. Não copie para cá o construtor Xubuntu/Canonical: o Mint 27 usa Live Installer e sua composição de Live/boot deve ser preservada.

## Verificar a ISO-base

Use somente a ISO estável indicada na [página oficial Linux Mint 27 Xfce](https://www.linuxmint.com/edition.php?id=330) ou em um dos mirrors listados nela. Baixe do mesmo mirror a ISO, `sha256sum.txt` e `sha256sum.txt.gpg`.

A chave de assinatura deve ser obtida conforme o [guia oficial de verificação](https://linuxmint-installation-guide.readthedocs.io/en/latest/verify.html). O script fixa o fingerprint da chave primária publicado pelo Mint e permite fingerprints de subchaves:

```bash
gpg --keyserver hkp://keys.openpgp.org:80 --recv-key 27DEB15644C6B3CF3BD7D291300F846BA25BAE09
gpg --export --armor 27DEB15644C6B3CF3BD7D291300F846BA25BAE09 > linuxmint-signing-key.asc

bash build/mint-27/verify-base-iso.sh \
  linuxmint-27-xfce-64bit.iso \
  sha256sum.txt \
  sha256sum.txt.gpg \
  linuxmint-signing-key.asc
```

O script verifica primeiro o fingerprint exato da chave primária, depois a assinatura GPG dos checksums e, por fim, o SHA-256 da ISO. Não prossiga com a extração se qualquer etapa falhar. A verificação segue o procedimento oficial documentado pelo Linux Mint.

## Auditoria de compatibilidade

Antes de integrar os pacotes BRASIL, consulte `docs/audits/mint-27-package-compatibility.md`. Foram identificados bloqueadores Debian/Trixie nos scripts de atualizações de segurança e migração de kernel; os pacotes ainda não devem ser instalados na base Mint.

## Compatibilidade dos pacotes BRASIL

A branch já separa o migrador de kernel Debian do pacote Ubuntu/Mint e restringe a política de unattended-upgrades aos pockets Ubuntu Security/ESM. Consulte `docs/audits/mint-27-package-compatibility.md`. A validação automatizada usa uma raiz simulada; a aceitação final depende de teste em rootfs Mint 27 real e inspeção dos índices APT da ISO oficial.

## Etapas obrigatórias antes do builder

1. Baixar a ISO somente por um mirror listado pela página oficial.
2. Baixar `sha256sum.txt` e `sha256sum.txt.gpg` do mesmo canal oficial.
3. Executar `verify-base-iso.sh` e guardar o hash validado e os arquivos de prova como artefatos de auditoria.
4. Registrar versão, nome do arquivo, hash, assinatura, URL do mirror e data da captura.
5. Inventariar conteúdo ISO, SquashFS, initrd, fontes APT/keyrings, pacotes e Live Installer.
6. Corrigir os bloqueadores de compatibilidade e testar os .deb em rootfs Mint descartável.
7. Implementar derivação idempotente com diretório de trabalho descartável e sem sobrescrever a ISO original.

Não adicione `mint-meta-xfce` ou qualquer pacote presumido à ISO antes de comparar o conjunto real da ISO oficial e simular a resolução APT no repositório `adrien`/Ubuntu `resolute`.


## Automação ativa

- `.github/workflows/verify-mint-27-base.yml`: baixa `linuxmint-27-xfce-64bit.iso`, `sha256sum.txt` e `sha256sum.txt.gpg` do diretório oficial Mint 27; valida a chave fixada pelo fingerprint oficial, a assinatura dos checksums e o SHA-256; inventaria SquashFS, GRUB, EFI, arquivos de boot BIOS e metadados.
- `.github/workflows/validate-mint-27.yml`: valida sintaxe, política de segurança Ubuntu Resolute e ausência do migrador de kernel Debian no pacote BRASIL.
- O inventário não modifica a ISO original nem presume que o conteúdo da sessão Live seja o rootfs de instalação. A composição e o Live Installer ainda precisam ser inspecionados antes de implementar overlays.

## Estado de build

Ainda não há builder Mint nem ISO BRASIL-LINUX instalável. A etapa seguinte, após o workflow de inventário passar, é extrair o SquashFS em área descartável, registrar `/etc/os-release`, `/etc/linuxmint/info`, dpkg status, fontes APT/keyrings, kernel/metapacotes e os componentes do Live Installer. Só então será definida a técnica de derivação. A ISO oficial não será editada in-place.
