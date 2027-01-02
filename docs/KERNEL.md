# Política de kernel na base Linux Mint 27 Xfce

> **Documento histórico da antiga base Debian 13 Trixie.** Os procedimentos abaixo de migração de kernel Debian/MOK não se aplicam ao BRASIL-LINUX Mint 27 Xfce. Não execute `brasil-kernel-migrate` nesta edição. O gerenciamento e as atualizações de kernel devem permanecer sob responsabilidade das ferramentas oficiais do Linux Mint e dos repositórios Ubuntu/Mint configurados.


## Política

Esta seção descreve exclusivamente o antigo BRASIL-LINUX Debian 13 Trixie amd64; não descreve a edição Mint 27. O metapacote `linux-image-amd64` é incluído nos manifestos Live e do sistema instalado; ele acompanha as versões disponibilizadas pelos repositórios Debian configurados, incluindo as atualizações de segurança.

O projeto não mantém um fork do kernel, não compila tarballs upstream, não distribui pacotes de kernel próprios e não publica um canal APT de kernel separado. Essa decisão evita duplicar o ciclo de correções e empacotamento do Debian, elimina uma etapa de compilação prolongada no GitHub Actions e mantém o sistema alinhado ao kernel assinado e mantido pela distribuição-base.

## Secure Boot e GRUB

No modo UEFI, o helper do Calamares instala os componentes assinados do Debian (`shim-signed` e `grub-efi-amd64-signed`) e confirma que eles estão presentes no sistema de destino. A imagem, os módulos e o initramfs do kernel são obtidos dos pacotes Debian. O GRUB é configurado para iniciar com a versão Debian amd64 instalada. Em máquinas BIOS, o instalador usa o pacote Debian `grub-pc`.

Não existe chave MOK própria do BRASIL Linux, assistente de inscrição ou etapa de autorização de certificado do projeto. O Secure Boot permanece habilitado; não se deve contornar a verificação de assinatura para iniciar o sistema.

## Atualizações e headers

As atualizações do kernel chegam pelo mecanismo APT usual, a partir das fontes oficiais Debian:

```bash
sudo apt update
sudo apt upgrade
```

O metapacote `linux-image-amd64` acompanha automaticamente a série de kernel disponibilizada pela suite Trixie, sem exigir compilação ou publicação pelo projeto.

Os headers não precisam ser instalados para o uso normal do sistema. Quando um módulo externo ou DKMS exigir headers, use o pacote correspondente dos repositórios Debian, normalmente `linux-headers-amd64`.

## Migrar instalações existentes

Para atualizar uma instalação anterior, atualize os índices e solicite a atualização do pacote de identidade:

```bash
sudo apt update
sudo apt install brasil-release
```

O pacote `brasil-release` 1.0.3 ou posterior passa a depender do metapacote Debian `linux-image-amd64`. Isso garante que o kernel oficial esteja instalado antes de preparar a migração.

Quando detecta o kernel BRASIL 6.18 antigo, o pós-instalação do pacote:

1. Confirma a imagem, o initramfs, os módulos e o pacote proprietário do kernel Debian amd64.
2. Desativa o hook antigo que podia voltar a selecionar o kernel BRASIL após uma atualização de initramfs.
3. Guarda uma cópia do certificado MOK público, se ele existir, para permitir a remoção opcional posterior.
4. Configura `GRUB_TOP_LEVEL` para o kernel Debian e regenera o GRUB.
5. Habilita uma unidade de limpeza para a próxima inicialização.

O computador **não reinicia automaticamente**. Reinicie em um momento adequado. Na inicialização seguinte, a unidade verifica se o kernel Debian exato selecionado está realmente em execução e confirma novamente a imagem, o initramfs, os módulos, o metapacote e o GRUB. Somente então remove os pacotes `linux-brasil-6.18`, `linux-image-*-brasil`, `linux-headers-*-brasil` e `brasil-linux-kernel-mok`. Se a máquina iniciar pelo kernel antigo ou a verificação falhar, nenhum desses pacotes será purgado e a tentativa poderá ocorrer no próximo boot.

Acompanhe o estado a qualquer momento:

```bash
sudo brasil-kernel-migrate --status
```

Se a preparação automática não ocorrer, consulte a mensagem do pós-instalação e execute manualmente:

```bash
sudo brasil-kernel-migrate --stage
```

A limpeza não executa `apt autoremove`; remove apenas os pacotes antigos identificados, sem retirar dependências não relacionadas.

### Remover a inscrição MOK do firmware (opcional)

A atualização remove o assistente MOK, o hook e o certificado local instalado pelo pacote antigo. Entretanto, uma chave já inscrita em UEFI permanece na memória do firmware até que o proprietário solicite sua exclusão e confirme a operação no MokManager.

Depois que a migração para o kernel Debian estiver concluída, execute:

```bash
sudo brasil-kernel-migrate --remove-mok-key
```

O comando usa `mokutil --delete` somente com o certificado público BRASIL preservado em `/var/lib/brasil-linux/kernel-transition/`. Na próxima reinicialização, confirme a exclusão da chave BRASIL no MokManager. **Não escolha Reset MOK**, pois essa opção poderia apagar outras chaves do proprietário. A exclusão no firmware é opcional; não afeta a inicialização do kernel oficial Debian.

Referências: [notas de lançamento do Debian 13 — instalar o metapacote de kernel](https://www.debian.org/releases/trixie/release-notes) e [mokutil(1) do Debian Trixie](https://manpages.debian.org/trixie/mokutil/mokutil.1.en.html).

## Validação da ISO

A construção verifica que `linux-image-amd64` está instalado, que a imagem `vmlinuz-*-amd64`, os módulos correspondentes e o initramfs existem e que a entrada padrão do GRUB aponta para esses arquivos. O smoke test UEFI confirma o kernel realmente iniciado e exige Secure Boot ativo.

A validação virtual não substitui os testes físicos em equipamentos reais. Compatibilidade de Wi-Fi, áudio, vídeo, suspensão, periféricos e instalação pelo Calamares deve ser avaliada na ISO candidata correspondente.
