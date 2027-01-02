# Kernel e firmware no BRASIL-LINUX 27 Xfce

O kernel, os módulos, o initramfs e o firmware do BRASIL-LINUX 27 Xfce vêm dos repositórios oficiais Linux Mint e Ubuntu. O gerenciamento de versões de kernel permanece com o **Gerenciador de Kernels do Linux Mint** e com o APT.

## Política

- Não compilar nem distribuir um kernel próprio.
- Não instalar migrador de kernel BRASIL.
- Não remover kernels automaticamente.
- Não substituir os metapacotes ou as ferramentas de gerenciamento do Mint.
- Instalar headers somente quando um módulo externo/DKMS realmente exigir.
- Manter Secure Boot e os componentes assinados fornecidos pela base.

## Atualizações

Use o Gerenciador de Atualizações do Linux Mint para visualizar e instalar atualizações recomendadas, incluindo kernels. O APT continua disponível para administração avançada. Antes de remover uma série de kernel, confirme que outra série suportada inicia corretamente e mantenha uma opção de recuperação.

## Diagnóstico

```bash
uname -r
apt policy linux-generic
mokutil --sb-state
```

Os nomes de metapacotes e a disponibilidade de séries podem mudar com as atualizações do Mint/Ubuntu. Não force a instalação de um metapacote presumido: confira primeiro os pacotes presentes e recomendados na base instalada.

A validação em máquina virtual não substitui testes físicos de boot, vídeo, rede, suspensão e periféricos.
