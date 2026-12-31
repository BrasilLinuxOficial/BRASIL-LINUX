# Construção do BRASIL Linux

## Arquitetura e fluxo oficial

A única ISO principal em desenvolvimento é **BRASIL Linux Clássico**, Debian 13 Trixie amd64, com XFCE como único desktop, LightDM, GNOME Software com plugins Debian para APT/Flatpak/fwupd e Calamares como instalador único. O Calamares instala offline a partir do SquashFS incluído na própria mídia.

O fluxo oficial é:

- Workflow: `.github/workflows/iso-base.yml` — **Build BRASIL Linux ISO (experimental; Calamares principal)**.
- Script de construção: `scripts/build-base-iso.sh`.
- Artefato: `brasil-linux-calamares-amd64-experimental`.
- Diretório de saída da execução manual local: `build-output-calamares/`.
- Workspace temporário: `.build-calamares-work/`.

Não há uma build principal sem instalador, escolha entre desktops ou uma segunda ISO de diagnóstico. Os registros de builds anteriores com KDE/Plasma são históricos.

## GitHub Actions

Na branch `main`, abra **Actions**, selecione **Build BRASIL Linux ISO (experimental; Calamares principal)** e use **Run workflow**. O gatilho por push na `main` também constrói a ISO quando os caminhos monitorados pelo workflow são alterados. Quando a mudança altera pacotes BRASIL publicados, a construção é coordenada com a publicação prévia do repositório APT assinado.

O input opcional `reuse_iso_run_id` não recompila a imagem: ele solicita somente a repetição do smoke test UEFI de uma ISO já construída. Não usar esse caminho para apresentar uma ISO antiga como se tivesse sido construída a partir do commit atual.

Após a conclusão bem-sucedida, baixe o artefato `brasil-linux-calamares-amd64-experimental`. Ele inclui a ISO, `SHA256SUMS`, logs e arquivos de proveniência. Confira o SHA-256 localmente antes de gravar a mídia; consulte [Construção da ISO](BUILDING-ISO.md) para o procedimento detalhado.

### Smoke test automatizado

O workflow executa **um único smoke test funcional da ISO: UEFI com Secure Boot em QEMU**. O teste verifica o kernel Debian amd64, o estado `SecureBoot enabled` dentro do convidado, o marcador de prontidão da sessão XFCE e conteúdo VGA visível. O helper de prontidão é condicionado à virtualização e à porta serial da VM; não habilita parâmetros de diagnóstico no boot de computadores físicos.

O workflow atual não executa uma matriz BIOS/Legacy, não faz um segundo boot QEMU sem Secure Boot e não gera uma ISO diagnóstica separada. O teste virtual não comprova compatibilidade com firmware físico, periféricos, rede real, instalação em disco ou estabilidade prolongada.

## Construção manual

Use um host Debian Trixie amd64 dedicado à construção. Instale as ferramentas correspondentes aos comandos exigidos pelo script, incluindo:

```bash
sudo apt update
sudo apt install --no-install-recommends \
  live-build debootstrap debian-archive-keyring xorriso \
  squashfs-tools coreutils dpkg gnupg gpgv python3 curl
```

No clone do repositório, execute:

```bash
sudo bash scripts/build-base-iso.sh
```

O script exige privilégios de root e gerencia o workspace e a pasta de saída específicos da ISO Calamares. Revise o script antes da execução e não use uma pasta de saída que contenha arquivos importantes: os diretórios de build são descartáveis e podem ser recriados.

A construção manual não substitui os checks da PR, a publicação APT assinada, o smoke test UEFI Secure Boot nem a validação física. Registre sempre commit, versões das ferramentas, logs, proveniência e SHA-256.

## Pacotes BRASIL e repositório APT

A receita compartilhada `scripts/build-brasil-packages.sh` constrói os pacotes próprios usados pela ISO e pelo repositório APT. Para gerar os pacotes em uma pasta dedicada:

```bash
bash scripts/build-brasil-packages.sh build-output-packages
(cd build-output-packages && sha256sum --check SHA256SUMS)
```

Gerar arquivos `.deb` localmente não publica nem assina o repositório APT. A publicação é uma etapa separada, executada pelo workflow `.github/workflows/publish-brasil-apt.yml`, com metadados assinados. Quando uma alteração de pacote exige atualização do repositório, a ISO só deve ser construída depois da publicação correspondente terminar com sucesso para o mesmo commit.

Não desabilite TLS, validação de certificados ou assinaturas APT como workaround para falhas de rede ou de espelho. Consulte [Repositório APT](APT-REPOSITORY.md) e [Segurança](SECURITY.md).

## Critérios antes de distribuir uma candidata

- Build concluído com APT seguro e `trixie-security` acessível.
- Proveniência e inventário de pacotes associados ao commit exato.
- SHA-256 conferido localmente após baixar o artefato.
- Smoke test UEFI Secure Boot aprovado para a mesma candidata.
- Boot físico e sessão XFCE testados no equipamento de referência.
- Rede, áudio, vídeo, USB, GNOME Software e operações essenciais avaliados em hardware.
- Instalação Calamares feita somente em disco separado de teste, seguida de primeiro boot e verificação do sistema instalado.
- Resultados registrados em [Matriz de validação](VALIDATION-MATRIX.md) e [Plano de estabilização](RELEASE-STABILIZATION.md).

Um build bem-sucedido ou um boot em QEMU não constitui aprovação de release. Consulte [Política de estabilidade](STABILITY-POLICY.md) e [Testes](TESTING.md). A ISO continua experimental enquanto os portões físicos e de instalação estiverem pendentes.
