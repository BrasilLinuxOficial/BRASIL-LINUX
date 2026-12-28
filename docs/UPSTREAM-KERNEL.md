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

A configuração parte de `x86_64_defconfig`, mas não depende apenas dos padrões genéricos. O build fixa explicitamente os recursos necessários ao uso diário da distribuição:

- `CONFIG_BLK_DEV_LOOP`, `CONFIG_ISO9660_FS`, `CONFIG_SQUASHFS_XZ` e `CONFIG_OVERLAY_FS` para o sistema live;
- `CONFIG_DRM_BOCHS=y`, o driver DRM/KMS do adaptador VGA padrão do QEMU, para validar a inicialização gráfica no smoke UEFI;
- `CONFIG_USER_NS=y` e `CONFIG_MEMCG=y`, para oferecer namespaces de usuário e controle de memória usados pelo isolamento de serviços;
- `CONFIG_ZRAM=m`, fornecido como módulo assinado porque a imagem instala `zram-tools`;
- `CONFIG_FUSE_FS=m`, fornecido como módulo assinado para disponibilizar `/dev/fuse` aos portais de documentos e aplicativos Flatpak;
- opções EFI stub e assinatura de módulos, hash SHA-512 e certificado MOK usado durante a assinatura.

O pacote valida a presença dos módulos `zram.ko` e `fuse.ko` e verifica as assinaturas de todos os módulos incluídos. Esses ajustes são opções de compilação; não são patches no código do kernel. O código-fonte continua sendo o tarball upstream verificado.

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

O metapacote mantém o nome fixo e recebe uma versão Debian crescente. A revisão Debian também aumenta quando há uma correção de configuração ou empacotamento sem mudança na versão upstream — por exemplo, `6.18.71-3` para `6.18.71-4`. Uma nova release upstream começa uma nova série com a revisão de empacotamento vigente, como `6.18.72-4`. O metapacote depende da imagem e dos headers da mesma revisão. Assim, o APT reconhece corretamente cada pacote corrigido sem mudar o nome do pacote que o usuário instala.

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

O workflow consulta `https://www.kernel.org/releases.json` quando a configuração chega à `main` e depois diariamente. Ele identifica a release 6.18 longterm ativa. Uma revisão upstream nova aciona a compilação automaticamente; além disso, qualquer push que altera o construtor APT, o chaveiro ou os pacotes BRASIL republica o repositório mesmo quando a versão do kernel permanece igual. A execução diária não recompila se a versão upstream não mudou. Não existe etapa de acionamento manual.

## Secure Boot e fallback

A ISO exige a cadeia UEFI assinada do Debian: o live-build é configurado com
`--bootloaders "grub-pc grub-efi"` e `--uefi-secure-boot enable`. A opção
`enable` é intencionalmente estrita: a construção deve falhar caso não consiga
instalar os componentes assinados de shim e GRUB.

A inicialização Live usa como padrão o kernel oficial Debian `amd64`, cuja
assinatura já é confiável pela cadeia Debian. O BRASIL Linux 6.18 permanece
como entrada separada no menu, mas não deve ser selecionado antes da
inscrição da chave MOK do projeto.

O Calamares instala os dois kernels. O sistema instalado recebe
`GRUB_TOP_LEVEL` apontando para a imagem Debian assinada, garantindo que o
primeiro boot após a instalação continue funcionando com Secure Boot ativo.
O kernel Debian permanece instalado como recuperação mesmo depois de
autorizar o kernel BRASIL.

Até que o assistente gráfico de primeiro uso esteja integrado, a inscrição
MOK ainda exige o procedimento manual abaixo:

```bash
sudo apt install brasil-linux-kernel-mok
sudo mokutil --import /usr/share/keyrings/brasil-linux-kernel-mok.der
```

Reinicie, selecione **Enroll MOK** no MokManager e confirme o certificado.
Depois, verifique:

```bash
mokutil --sb-state
sudo mokutil --test-key /usr/share/keyrings/brasil-linux-kernel-mok.der
```

Não desative Secure Boot para contornar falhas de assinatura. A inscrição
MOK só deve ocorrer com autorização explícita do usuário e confirmação no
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
`mokutil --sb-state` quanto o kernel realmente iniciado. A inscrição MOK
continua dependendo da confirmação explícita do usuário no MokManager; o
assistente gráfico e a promoção automática do kernel 6.18 após a inscrição
ainda são etapas de implementação separadas. Nenhum resultado QEMU substitui
a validação física do Secure Boot no ThinkPad T495.
