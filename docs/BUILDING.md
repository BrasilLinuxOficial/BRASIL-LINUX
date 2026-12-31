# Construção do BRASIL Linux

## Estado atual

O único fluxo de construção tratado como referência para a ISO-base experimental é `.github/workflows/iso-base.yml`, que executa `scripts/build-base-iso.sh`. O fluxo legado foi removido para evitar builds concorrentes com opções diferentes. Use somente o workflow `.github/workflows/iso-base.yml`.

O script-base usa Debian 13 Trixie (Stable), solicita os repositórios
oficiais principal e de segurança e exige a verificação APT. Depois de
`lb bootstrap` e antes de `lb chroot`, instala o chaveiro público BRASIL
conferido pela fingerprint versionada tanto no chroot quanto no cache de
bootstrap, porque o primeiro `apt-get update` interno do live-build ocorre
antes da etapa de inclusão de arquivos do sistema. A fonte BRASIL usa
`Signed-By`; nenhuma opção de repositório inseguro ou confiança global é
utilizada. O metapacote Debian `linux-image-amd64` é o único kernel da sessão
Live e do sistema instalado. A build confirma a imagem, os módulos e o
initramfs do kernel Debian e valida que a entrada GRUB principal aponta para
essa imagem. O hook `9900` confirma a versão exata e a origem assinada de
`brasil-xfce-branding` enquanto os índices APT ainda estão disponíveis. O
hook salva a saída de `apt-cache policy`; o live-build limpa as fontes ao
terminar `lb chroot`, então o builder confere a evidência salva e não consulta
um cache já removido. O helper final do Calamares cria ou preserva as fontes
APT assinadas e mantém o shim, GRUB e kernel oficiais Debian para Secure Boot.
O configurador mantém a lista `modules-search` do pacote Debian: exige a
entrada `local`, mas preserva caminhos absolutos adicionais como
`/usr/lib/calamares/modules`. **Não considerar a imagem apta para distribuição**
até a build, o smoke test UEFI com o kernel Debian e a verificação dos arquivos
de proveniência serem aprovados.

## Build automatizada

1. Abra a aba **Actions** do repositório.
2. Selecione **Build base ISO (experimental)**.
3. Execute **Run workflow** na branch `main`.
4. Inspecione o log completo, especialmente configuração de fontes APT, atualização de índices e etapa de geração da ISO.
5. Baixe o artefato `brasil-linux-base-amd64-experimental` apenas se o job concluir.
6. Baixe também `SHA256SUMS` e confira o hash localmente. No Windows PowerShell: `(Get-FileHash .\brasil-linux-base-amd64-experimental.iso -Algorithm SHA256).Hash`. Compare o resultado com o valor de `SHA256SUMS`.
7. Inicie a ISO no seu computador e execute o checklist físico de `docs/TESTING.md`.
8. Registre o link da execução, commit, SHA-256, hardware, resultado e evidências em `docs/VALIDATION-MATRIX.md`.

O teste funcional automatizado executa BIOS, UEFI e UEFI Secure Boot no QEMU. Por padrão, ele usa a imagem normal, sem parâmetros seriais; no BIOS, uma tecla só é enviada depois que OCR confirma visualmente o item `Live system` do ISOLINUX. Para investigar a ausência do marcador de userspace, o workflow oferece a opção **qemu_diagnostic**: ela gera um segundo artefato com nome, diretório de saída e workspace próprios, acrescentando `console=ttyS0,115200 console=tty0` somente nessa imagem diagnóstica. Apenas nela o perfil ISOLINUX BIOS padrão é copiado para `config/bootloaders/isolinux` e recebe `timeout 50` (cinco segundos), conforme o procedimento do [Debian Live Manual](https://live-team.pages.debian.net/live-manual/html/live-manual/customizing-binary.en.html). Assim o BIOS inicia sem uma tecla artificial, preservando os arquivos padrão como base. A ordem dos consoles mantém o virtual como `/dev/console` e replica a saída do kernel para o serial, conforme a documentação do [kernel Linux](https://www.kernel.org/doc/html/latest/admin-guide/serial-console.html). É possível combiná-la com `none` ou `calamares` para manter o perfil de conteúdo separado. A imagem diagnóstica serve apenas ao CI/QEMU e **não deve ser usada como ISO de distribuição nem para validar o boot físico**. As imagens normais continuam com a linha `boot=live components`, sem console serial. Não há inspeção automatizada de SquashFS, lista de pacotes ou aplicações. O workflow gera checksum e proveniência; a conferência do hash baixado e os demais testes funcionais ficam no seu computador. O build ainda exige APT seguro e repositório Debian de segurança.

## Build manual

Em ambiente Debian compatível, instale as ferramentas necessárias (`live-build`, `debootstrap`, `xorriso`, `squashfs-tools` e `python3`) e execute:

```bash
sudo bash scripts/build-base-iso.sh
```

O script cria `build-output/` no repositório para a imagem normal. As variantes Calamares e diagnóstica usam diretórios separados. `make clean` remove os workspaces e diretórios de saída gerados. Não execute em diretório com dados importantes sem revisar o script e seus comandos de limpeza.

## Pacotes Debian próprios

A ISO e o repositório APT consomem os mesmos arquivos `.deb`, gerados pela receita única `scripts/build-brasil-packages.sh`. O script lê os metadados de versão e arquitetura diretamente dos arquivos `build/brasil-*/control`, monta os quatro pacotes próprios — identidade, wallpaper, energia T495 e chaveiro APT — e gera `SHA256SUMS` para conferir os artefatos.

Para gerar os pacotes fora da construção da ISO:

```bash
bash scripts/build-brasil-packages.sh build-output-packages
(cd build-output-packages && sha256sum --check SHA256SUMS)
```

A pasta de saída deve ser dedicada aos pacotes BRASIL. A build principal da ISO
chama esse mesmo script e copia os quatro arquivos `.deb` para
`config/packages.chroot`; os testes de instalação e remoção também usam os
pacotes produzidos por essa receita. O pacote de wallpaper também instala o
sincronizador de variantes clara/escura com o esquema de cores do Plasma. Não
mantenha um segundo empacotador para publicação APT.

A geração dos `.deb` não publica nem assina o repositório APT. O workflow de publicação é uma etapa separada, com metadados `InRelease` assinados por uma chave GPG dedicada. A assinatura do repositório APT é exclusiva do arquivo BRASIL e não é usada para assinar kernels ou componentes de boot.

## Repositório APT

A construção e as verificações do repositório APT são descritas em [APT-REPOSITORY.md](APT-REPOSITORY.md). A geração local dos índices e assinaturas já possui teste integrado em Debian Trixie, e o repositório público está ativo no GitHub Pages com os índices assinados. Alterações nos pacotes BRASIL também acionam republicação automática.

## Reprodutibilidade

Para cada execução, registrar:
- SHA do commit e branch.
- Data e identificador do workflow.
- Suite e arquitetura.
- Versões de live-build, debootstrap e ferramentas relevantes.
- Identidade exata do sistema live: `/etc/debian_version`, `ID`, `VERSION_ID`, `VERSION_CODENAME` e versão de `base-files`.
- Fontes APT efetivamente geradas, incluindo a suite de segurança.
- Logs completos, tamanho da ISO e SHA-256.

O artefato registra a versão Debian pontual e a identidade `Debian 13 Trixie`, além do inventário exato de pacotes e fontes usados naquela execução. Builds futuras continuam podendo receber atualizações de segurança e, por isso, podem produzir inventários diferentes. Para reproduzir uma execução antiga, use o Debian Snapshot com timestamp e dependências registrados. Não alegar reprodutibilidade binária sem comparação de hashes em builds independentes.

## Critérios de aceite

- [ ] A configuração não desabilita o repositório de segurança.
- [ ] Sources gerados incluem a suite correta `trixie-security`.
- [ ] Atualização dos índices e verificação de assinaturas APT passam.
- [ ] Build termina sem erro.
- [ ] ISO e SHA256SUMS são gerados.
- [ ] O smoke test UEFI com Secure Boot confirma a inicialização da sessão XFCE com o kernel oficial Debian.
- [ ] SHA-256 confere no computador após download.
- [ ] Sessão XFCE, rede, armazenamento, GPU, áudio e periféricos são testados no hardware físico.
- [ ] Logs e evidências são registrados na matriz de validação.

Consulte também [STABILITY-POLICY.md](STABILITY-POLICY.md), [TESTING.md](TESTING.md), [VALIDATION-MATRIX.md](VALIDATION-MATRIX.md) e [SECURITY.md](SECURITY.md).
