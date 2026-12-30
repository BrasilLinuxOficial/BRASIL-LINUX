# Kernel upstream Linux 6.18 LTS e atualizações APT

## Objetivo e política

O BRASIL Linux mantém uma única linha de kernel para a arquitetura amd64: **Linux 6.18 LTS**, a partir do código oficial publicado em kernel.org.

Requisitos:
- código-fonte upstream, sem patches próprios ou de fornecedores;
- pacotes Debian `.deb` com imagem e headers;
- assinatura PGP verificada antes da compilação;
- metadados do repositório APT assinados com a chave oficial do BRASIL Linux;
- imagem EFI e módulos assinados com o certificado MOK do projeto para suportar Secure Boot;
- atualização das revisões 6.18.y por `apt`, sem baixar e instalar pacotes manualmente.

A compilação ocorre nos runners públicos gratuitos do GitHub Actions. GitHub Pages publica o único repositório APT do projeto. Não há assinatura paga ou serviço externo obrigatório.

## Procedência upstream

O script `scripts/build-upstream-kernel-deb.sh` aceita apenas versões `6.18.x`. Ele obtém:

- `https://cdn.kernel.org/pub/linux/kernel/v6.x/linux-6.18.x.tar.xz`
- `https://cdn.kernel.org/pub/linux/kernel/v6.x/linux-6.18.x.tar.sign`

A assinatura é verificada com a chave OpenPGP de Greg Kroah-Hartman, com fingerprint fixada em:

```text
647F28654894E3BD457199BE38DBBDC86092693E
```

A validação usa o método upstream:

```bash
xz -cd linux-6.18.x.tar.xz | gpg --verify linux-6.18.x.tar.sign -
```

O script importa a chave, confere a fingerprint completa, exige assinatura válida e só então extrai a árvore. Não aplica patches, não usa repositórios de kernels de fornecedores e não altera arquivos do código-fonte.

## Configuração e assinatura

A base de configuração é o arquivo completo `build/kernel-config/amd64-debian-trixie.config`, fornecido a partir do kernel Debian 6.12.123 amd64 em funcionamento no ThinkPad T495. O construtor copia esse `.config` integral para a árvore Linux 6.18 e executa `make ARCH=x86_64 olddefconfig`. O Kconfig do próprio Linux migra as opções que continuam válidas, descarta símbolos removidos e atribui os padrões upstream às opções novas. Assim, preservamos as escolhas do Debian em vez de começar por `x86_64_defconfig`; não ativamos indiscriminadamente todos os recursos existentes no kernel.

A configuração Debian preservada inclui os drivers de hardware relevantes ao T495, entre eles AMDGPU/Radeon Vega, Intel `iwlwifi` e Bluetooth, NVMe, ACPI/ThinkPad, rede Realtek, áudio HDA/AMD e controles AMD de GPIO/pinctrl. O build valida tanto as opções finais quanto a presença dos módulos essenciais `amdgpu`, `iwlwifi`, `iwlmvm`, `nvme`, `nvme-core`, `thinkpad_acpi`, `r8169`, `snd_hda_intel`, `btusb` e `btintel` no pacote.

As diferenças intencionais em relação ao `.config` Debian são limitadas às necessidades de distribuição e empacotamento:

- `CONFIG_BLK_DEV_LOOP`, `CONFIG_ISO9660_FS`, `CONFIG_SQUASHFS`, `CONFIG_SQUASHFS_XZ` e `CONFIG_OVERLAY_FS` são incorporados ao kernel (`=y`) para o boot do sistema live não depender de módulos antes de montar a raiz SquashFS/OverlayFS;
- `CONFIG_DRM_BOCHS=m` continua modular, como no Debian, e fornece DRM/KMS ao adaptador VGA do QEMU;
- `CONFIG_USER_NS=y` e `CONFIG_MEMCG=y` são preservados para isolamento de serviços;
- `CONFIG_ZRAM=m` permanece módulo assinado para `zram-tools`; `CONFIG_FUSE_FS=y` permanece built-in, como na configuração Debian;
- `CONFIG_MODULE_SIG_ALL=y`, a chave `certs/signing_key.pem` e a assinatura EFI MOK são adicionadas ao processo de compilação. O hash de assinatura de módulos permanece SHA-256, igual ao Debian.

O build mantém as opções de diagnóstico/debug da configuração Debian e usa `dwarves`/`pahole` do ambiente de compilação para BTF. Esses ajustes são opções de compilação; não são patches no código do kernel. O código-fonte continua sendo o tarball upstream verificado.

A chave privada MOK é fornecida pelos secrets `KERNEL_MOK_SIGNING_PEM` e `KERNEL_MOK_PASSPHRASE`. Ela só existe em arquivos temporários protegidos do runner. O workflow remove a chave e o diretório temporário ao terminar, inclusive em caso de falha.

O pacote contém:
- módulos assinados durante `modules_install` através de `CONFIG_MODULE_SIG_ALL=y`;
- imagem EFI assinada por `sbsign`;
- validação da assinatura EFI com `sbverify`;
- headers correspondentes ao kernel;
- certificado público MOK no pacote `brasil-linux-kernel-mok`.

A compilação ou verificação do certificado não inscreve a chave no firmware UEFI. O usuário confirma a inscrição no MokManager.

## Pacotes e atualização APT

Cada release 6.18.y publica:

| Pacote | Função |
|---|---|
| `linux-image-6.18.y-brasil` | Imagem de kernel versionada |
| `linux-headers-6.18.y-brasil` | Headers correspondentes |
| `linux-brasil-6.18` | Metapacote que aponta para a revisão 6.18.y atual |
| `brasil-linux-kernel-mok` | Certificado público MOK |

O metapacote mantém o nome fixo e recebe uma versão Debian crescente. A revisão Debian também aumenta quando há uma correção de configuração ou empacotamento sem mudança na versão upstream — por exemplo, `6.18.71-8` para `6.18.71-9`. Uma nova release upstream começa uma nova série com a revisão de empacotamento vigente, como `6.18.72-9`. O metapacote depende da imagem e dos headers da mesma revisão. Assim, o APT reconhece corretamente cada pacote corrigido sem mudar o nome do pacote que o usuário instala.

A ISO principal adiciona a fonte assinada automaticamente e instala
`linux-brasil-6.18` durante a construção. O pacote e seus módulos entram no
ambiente live e acompanham a instalação pelo Calamares. A mesma fonte Deb822
permanece ativa no sistema instalado, para receber as próximas revisões por
APT. O metapacote não substitui nem remove o kernel Debian.

```bash
sudo apt update
sudo apt install linux-brasil-6.18
```

As próximas atualizações seguem o fluxo habitual:

```bash
sudo apt update
sudo apt upgrade
```

O workflow consulta `https://www.kernel.org/releases.json` quando uma alteração relevante chega à `main` e depois diariamente. Ele identifica a release 6.18 longterm ativa. Uma revisão upstream nova aciona a compilação automaticamente. Atualizações de pacotes BRASIL, do construtor APT ou do chaveiro apenas republicam o repositório quando os arquivos de compilação do kernel permanecem iguais.

Nessas publicações sem mudança no kernel, o workflow configura a fonte APT com o chaveiro público fixado no repositório, exige `InRelease` assinado e baixa os quatro pacotes existentes (`linux-image`, `linux-headers`, metapacote e certificado MOK) pelo próprio APT. O APT verifica os hashes dos arquivos contra o índice autenticado; em seguida, o fluxo confere nomes, versões, quantidade e gera novos checksums locais antes de remontar e assinar o repositório. Se a autenticação ou a integridade falhar, a publicação falha: não aceita pacotes sem assinatura nem substitui a verificação por download direto.

A compilação completa só é executada quando a versão 6.18.y ainda não está publicada ou quando mudam o script construtor do kernel ou os arquivos do pacote MOK. Assim, alterações em papel de parede, painel XFCE, auditorias e outros pacotes próprios não recompilam o kernel. A execução diária permanece silenciosa quando não há release upstream nova. Não existe etapa de acionamento manual.

## Secure Boot e fallback

A ISO exige a cadeia UEFI assinada do Debian: o live-build é configurado com
`--bootloaders "grub-pc grub-efi"` e `--uefi-secure-boot enable`. A opção
`enable` é intencionalmente estrita: a construção deve falhar caso não consiga
instalar os componentes assinados de shim e GRUB.

A inicialização Live usa como padrão o kernel oficial Debian `amd64`, cuja
assinatura já é confiável pela cadeia Debian. O BRASIL Linux 6.18 permanece
como entrada separada no menu, mas não deve ser selecionado antes da
inscrição da chave MOK do projeto.

O Calamares instala os dois kernels. No sistema de destino, o helper
`calamares-bootloader-config` instala explicitamente `grub-efi`,
`shim-signed` e `grub-efi-amd64-signed` em UEFI (ou `grub-pc` em BIOS),
sem depender de recomendações do APT. A configuração do módulo Calamares
mantém `efiBootloaderId: debian`, pois o GRUB EFI assinado do Debian espera
sua configuração e seus arquivos em `EFI/debian`. O primeiro boot instalado
usa o kernel Debian assinado; o kernel Debian permanece como recuperação
mesmo depois de autorizar o kernel BRASIL.

**O padrão do GRUB acompanha automaticamente as atualizações.** O pacote
`brasil-linux-kernel-mok` instala o helper
`/usr/libexec/brasil-linux-kernel-grub-default` e o hook
`/etc/initramfs/post-update.d/brasil-grub-default`. Depois que
`initramfs-tools` cria, atualiza ou remove um initramfs, esse hook seleciona
a imagem mais nova que tenha um initramfs correspondente. Antes da inscrição
MOK, ou quando o Secure Boot não está ativo, o padrão continua sendo o kernel
Debian assinado mais recente. Quando o Secure Boot está ativo e
`mokutil --test-key` confirma a inscrição, o helper escolhe o kernel BRASIL
6.18 mais recente que esteja inicializável. O hook apenas atualiza
`GRUB_TOP_LEVEL`; em seguida, o hook oficial do Debian
`zz-update-grub` regenera `grub.cfg`. Assim, não há concorrência com os
hooks do Debian nem necessidade de executar `update-grub` por fora.

Ao atualizar o pacote MOK para uma versão que contenha essa correção, seu
script `postinst` também executa uma reconciliação única do padrão atual.
Isso recupera instalações que já tinham ficado presas a um caminho de kernel
antigo antes da correção. O helper preserva os demais parâmetros de
`/etc/default/grub`, faz backup antes de regenerar o menu e restaura a
configuração anterior se `update-grub` falhar. Kernels antigos não são
removidos: continuam disponíveis no submenu de opções avançadas do GRUB.

O pacote `brasil-linux-kernel-mok` instala um assistente gráfico para KDE
Plasma ou XFCE, disponível no menu do sistema e executado no primeiro login
após a instalação. Ele não aparece no Live. Com Secure Boot ativo, o assistente:

1. Explica por que a chave do projeto é necessária e pede autorização.
2. Solicita uma senha temporária de 8 a 16 dígitos numéricos. O MokManager não mostra os caracteres digitados; o usuário informa a senha inteira e pressiona Enter.
3. Gera um hash SHA-512 crypt em arquivo temporário protegido e chama
   `mokutil --import` por meio de `pkexec`.
4. Informa o usuário para reiniciar e confirmar **Enroll MOK** no MokManager.
5. Depois da confirmação, verifica a chave com `mokutil --test-key`.
6. Só então oferece configurar o kernel BRASIL 6.18 como padrão do GRUB.
7. Compara a versão exata selecionada com a versão 6.18 mais recente instalada e oferece atualizar o padrão novamente após uma nova release, lembrando a decisão por versão.

A senha temporária não é passada em argumentos de processo e o arquivo de
hash é apagado após a solicitação. O cadastro real só acontece depois da
confirmação no firmware. A configuração do GRUB é executada por um helper
administrativo restrito, que exige a chave já inscrita e mantém o kernel
Debian instalado como recuperação.

Para administração manual, ainda é possível usar:

```bash
sudo mokutil --import /usr/share/keyrings/brasil-linux-kernel-mok.der
mokutil --sb-state
sudo mokutil --test-key /usr/share/keyrings/brasil-linux-kernel-mok.der
```

Não desative Secure Boot para contornar falhas de assinatura. A inscrição
MOK sempre depende de autorização explícita do usuário e confirmação no
MokManager.

## Validação física e Secure Boot

A assinatura upstream e a geração do pacote não certificam compatibilidade
de hardware. Com esta configuração, o kernel Debian é o padrão do Live e do
primeiro boot instalado; o kernel BRASIL 6.18 fica disponível como opção
separada até a inscrição MOK. O kernel Debian não deve ser removido.

Antes de considerar uma nova ISO validada, testar fisicamente em pelo menos
o ThinkPad T495:
- boot UEFI com Secure Boot ativado, tanto pelo pendrive quanto após a instalação;
- carregamento dos módulos e drivers do Debian 6.12 e BRASIL 6.18;
- inscrição MOK, confirmação no MokManager e validação com `mokutil --test-key`;
- APT, rede, vídeo, áudio e USB;
- CPUFreq, limites térmicos e comportamento sob carga;
- Wi-Fi, Bluetooth, suspensão/retomada e reinicialização;
- atualização do pacote por APT e retorno ao kernel Debian.

## Estado de implementação

O GitHub Pages já está habilitado com a origem **GitHub Actions**, e o repositório assinado está publicado em `https://brasillinuxoficial.github.io/BRASIL-LINUX/`. O workflow verifica diariamente novas revisões 6.18.y e também republica o conjunto de pacotes BRASIL quando um push altera seus arquivos de origem.

A ISO instala `linux-brasil-6.18` e `linux-image-amd64`, solicita
explicitamente os componentes UEFI assinados do Debian e define o kernel
Debian como padrão do menu Live e do primeiro boot instalado. O workflow
executa um único smoke UEFI com OVMF Secure Boot habilitado e valida tanto
`mokutil --sb-state` quanto o kernel realmente iniciado. O assistente
gráfico do KDE solicita a inscrição MOK, aguarda a confirmação no MokManager
e só depois permite promover o kernel 6.18. Nenhum resultado QEMU substitui
a validação física do Secure Boot no ThinkPad T495.
