# Política de drivers gráficos NVIDIA

## Escopo

O BRASIL-LINUX 27 Xfce utiliza Linux Mint 27 Xfce sobre Ubuntu 26.04 LTS (Resolute). A ISO não deve instalar automaticamente um driver proprietário NVIDIA, módulos DKMS ou ferramentas CUDA apenas porque detectou uma GPU NVIDIA.

## Instalação assistida

1. Identificar o ID PCI exato da GPU e o driver atualmente vinculado.
2. Consultar o Gerenciador de Drivers do Linux Mint e os pacotes disponíveis nas fontes oficiais Ubuntu/Mint habilitadas.
3. Verificar a matriz de suporte do ramo NVIDIA selecionado para a arquitetura exata da GPU.
4. Conferir a compatibilidade com o kernel instalado, headers, DKMS e Secure Boot.
5. Explicar ao usuário a necessidade de reinicialização e manter um caminho de recuperação caso o driver não carregue.

Não utilizar o instalador gráfico NVIDIA `.run` para substituir o gerenciamento APT. Não fixar versões ou ramos de driver em documentação permanente: a disponibilidade muda com o tempo e deve ser consultada no momento da instalação.

## Nouveau e módulos NVIDIA

Nouveau é o driver livre integrado ao kernel Linux, com aceleração fornecida pela pilha Mesa quando suportada pela GPU. O stack proprietário NVIDIA é uma opção separada e pode ser necessário para recursos específicos de determinadas GPUs.

Os módulos de kernel abertos publicados pela NVIDIA e os módulos proprietários não são intercambiáveis em todas as gerações. A escolha deve seguir a matriz oficial de compatibilidade do fabricante para a GPU e o ramo de driver exatos. Não inferir compatibilidade a partir apenas do nome comercial da placa.

## Diagnóstico

O relatório BRASIL de hardware pode mostrar o ID PCI e o driver ativo. O nome do módulo `nvidia` por si só não comprova se o sabor do módulo é aberto ou proprietário. O diagnóstico não deve instalar pacotes, alterar blacklist, Secure Boot ou parâmetros de kernel automaticamente.

## Critérios de aprovação

Qualquer integração futura precisa demonstrar:
- resolução APT a partir das fontes oficiais Mint/Ubuntu;
- compatibilidade com kernel e Secure Boot;
- funcionamento gráfico após reinicialização;
- atualização de kernel e reconstrução DKMS, quando aplicável;
- recuperação segura para Nouveau ou console caso o módulo proprietário falhe.

Referências:
- NVIDIA Unix Driver Archive: https://www.nvidia.com/en-us/drivers/unix/
- NVIDIA Open GPU Kernel Modules: https://github.com/NVIDIA/open-gpu-kernel-modules
- Linux Mint documentation: https://linuxmint.com/documentation.php
