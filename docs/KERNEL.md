# Kernel oficial Debian

## Política

O BRASIL Linux usa exclusivamente o kernel oficial do Debian 13 Trixie amd64. O metapacote `linux-image-amd64` é incluído nos manifestos Live e do sistema instalado; ele acompanha as versões disponibilizadas pelos repositórios Debian configurados, incluindo as atualizações de segurança.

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

## Validação da ISO

A construção verifica que `linux-image-amd64` está instalado, que a imagem `vmlinuz-*-amd64`, os módulos correspondentes e o initramfs existem e que a entrada padrão do GRUB aponta para esses arquivos. O smoke test UEFI confirma o kernel realmente iniciado e exige Secure Boot ativo.

A validação virtual não substitui os testes físicos em equipamentos reais. Compatibilidade de Wi-Fi, áudio, vídeo, suspensão, periféricos e instalação pelo Calamares deve ser avaliada na ISO candidata correspondente.
