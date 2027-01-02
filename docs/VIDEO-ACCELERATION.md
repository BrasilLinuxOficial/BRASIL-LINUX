# Aceleração e decodificação de vídeo por hardware

## Escopo do produto

O BRASIL-LINUX 27 Xfce utiliza Linux Mint 27 Xfce / Ubuntu 26.04 LTS. A disponibilidade de aceleração depende da GPU, do driver de kernel, do firmware, das bibliotecas de espaço de usuário e do codec utilizado.

A documentação antiga que descrevia dois ambientes instaláveis, manifestos Debian Live Build e validação para Debian Trixie não representa a ISO atual. Não se deve usar esses manifestos antigos para alterar o conjunto de pacotes Mint.

## Diagnóstico

Para consultar capacidades anunciadas pelos drivers instalados, use as ferramentas disponíveis no sistema:

```bash
vainfo
vdpauinfo
glxinfo -B
```

A ausência de uma dessas ferramentas não significa, por si só, que a GPU não tenha aceleração. A presença de um pacote também não prova que um vídeo específico esteja sendo decodificado por hardware.

A capacidade varia por geração da GPU, driver, perfil de codec, resolução e profundidade de cor. Quando o codec ou perfil não é suportado, a aplicação pode recorrer à decodificação pela CPU.

## Política NVIDIA

Não instalar um driver proprietário NVIDIA ou módulos DKMS automaticamente na ISO. Primeiro identificar o ID PCI exato e consultar o Gerenciador de Drivers do Linux Mint e as fontes oficiais Ubuntu/Mint disponíveis para a instalação. Qualquer integração adicional exige validar o ramo do driver, kernel, Secure Boot, DKMS e recuperação.

## Validação

A instalação de um driver deve ser validada no equipamento real. Registre modelo/ID PCI da GPU, versão do kernel, driver ativo, versão do Mesa ou stack NVIDIA, codec, resolução e aplicação utilizada. Testes em máquina virtual não certificam aceleração física.

A política não promete aceleração por hardware para toda GPU, codec ou aplicação.
