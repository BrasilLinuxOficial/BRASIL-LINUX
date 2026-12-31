# Instalação offline do XFCE pelo Calamares

## Uma única imagem de sistema

O BRASIL Linux usa XFCE como ambiente gráfico único no Live e no sistema
instalado. O live-build monta o sistema completo e inclui
`live/filesystem.squashfs` na ISO. Não há uma segunda imagem XFCE gerada em
um workflow separado nem um asset adicional de SquashFS em GitHub Releases.

## Como o Calamares instala

1. O helper `prepare-calamares-target` localiza a mídia Live em
   `/run/live/medium`, `/lib/live/mount/medium` ou
   `/run/initramfs/live`.
2. Ele valida a presença do `live/filesystem.squashfs` e cria o link
   temporário `/run/calamares/selected-rootfs.squashfs`.
3. O módulo `unpackfs` do Calamares extrai esse mesmo sistema para a raiz
   montada no disco de destino.
4. O helper `cleanup-calamares-target` remove o link temporário; a imagem
   original permanece na mídia Live.

O fluxo não consulta o repositório APT, não baixa um segundo desktop, não
executa debootstrap e não faz uma instalação em massa de pacotes no computador
do usuário. A conexão com a internet não é requisito para copiar o sistema
da ISO.

## Papel do repositório APT

O repositório BRASIL Linux continua necessário para distribuir
atualizações dos pacotes próprios e de integração da distribuição, com
metadados APT assinados. O kernel é fornecido exclusivamente pelo pacote
oficial Debian `linux-image-amd64` e pelos repositórios Debian configurados
no sistema. O workflow publica diretamente no GitHub Pages o repositório APT
validado. Ele não constrói nem publica um SquashFS de sistema separado e não
adiciona ao APT um pacote-manifesto com URL para esse tipo de imagem.

## Verificações automatizadas

A validação estrutural e o teste
`scripts/tests/test-xfce-offline-iso.py` verificam que:

- a origem da instalação é o SquashFS local da mídia;
- o Calamares extrai essa imagem por `unpackfs`;
- os helpers não usam APT, curl ou debootstrap para reconstruir o destino;
- o workflow APT publica apenas o repositório assinado e não contém um job
  paralelo para gerar ou publicar rootfs XFCE.

Essas verificações estruturais não substituem a instalação completa e o
primeiro boot em hardware físico.
