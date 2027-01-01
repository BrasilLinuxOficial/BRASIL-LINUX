# Construção do BRASIL Linux — Ubuntu 26.04

Esta branch contém exclusivamente a receita da ISO baseada em **Ubuntu 26.04 LTS (Resolute), amd64**, com XFCE/Xubuntu. A compilação Debian 13 pertence à branch `main` e não deve ser executada a partir desta branch.

## Receita oficial desta branch

- Workflow: `.github/workflows/build-ubuntu-26.04-iso.yml`.
- Validação: `.github/workflows/validate-ubuntu-26.04.yml`.
- Inspeção da imagem Xubuntu upstream: `.github/workflows/inspect-xubuntu-26.04.1.yml`.
- Script: `build/ubuntu-26.04/build-xubuntu.sh`.
- Manifests: `build/ubuntu-26.04/packages/`.
- Hooks: `build/ubuntu-26.04/hooks/`.
- Auditorias e helpers: `build/ubuntu-26.04/scripts/`.

A receita usa os entrypoints nativos `/usr/share/livecd-rootfs/live-build/auto/{clean,config,build}` do Ubuntu. Não execute scripts antigos Debian nesta branch. Os workflows de build e inspeção só executam quando a referência é `migration/ubuntu-26.04-lts`.

## Compilação manual

Use um builder Ubuntu 26.04 amd64, com os pacotes oficiais correspondentes:

```bash
sudo apt update
sudo apt install --no-install-recommends \
  livecd-rootfs live-build debootstrap squashfs-tools xorriso \
  casper calamares python3 gpg rsync mtools dosfstools \
  grub-pc-bin grub-efi-amd64-bin isolinux syslinux-common \
  ubuntu-keyring ca-certificates
```

Execute a partir de um checkout desta branch e use um diretório descartável fora do repositório:

```bash
export BRASIL_BUILD_DIR=/var/tmp/brasil-linux-ubuntu-26.04-build
sudo mkdir -p "$BRASIL_BUILD_DIR"
sudo env BRASIL_BUILD_DIR="$BRASIL_BUILD_DIR" bash build/ubuntu-26.04/build-xubuntu.sh --configure-only
sudo env BRASIL_BUILD_DIR="$BRASIL_BUILD_DIR" bash build/ubuntu-26.04/build-xubuntu.sh build
```

A opção `--configure-only` prepara a configuração sem gerar rootfs ou ISO. A opção `build` chama a receita Canonical e audita a ISO e as camadas Casper resultantes. Não considere a ISO pronta para teste enquanto a build e as auditorias reais não terminarem com sucesso e o artefato não estiver publicado.

## Critérios de aprovação

- Builder confirmado como Ubuntu 26.04 amd64.
- Pacotes dos manifests disponíveis nos repositórios Ubuntu configurados.
- Multiverse habilitado sem fontes duplicadas.
- Repositório APT oficial do Google Chrome configurado, sem instalar Chrome por padrão.
- Snap ausente da imagem final, de todas as camadas Casper, serviços e integrações.
- Camadas de instalação e sessão Live auditadas separadamente.
- SHA-256 e proveniência vinculados ao commit exato.
- Testes Live e instalação Calamares realizados em hardware/disco de teste antes de qualquer release.

A branch `main` Debian deve ser compilada somente a partir do próprio checkout da `main`, nunca desta branch.
