# Hardware, firmware e validação — BRASIL-LINUX 27 Xfce

## Base e objetivo

O produto é Linux Mint 27 Xfce / Ubuntu 26.04 LTS (Resolute), amd64. Esta política descreve princípios para a ISO Mint atual; referências antigas a Debian Trixie, KDE Discover e manifestos Debian Live Build não são instruções de build atuais.

O perfil universal deve funcionar em hardware amd64 amplo sem otimizações específicas de uma única máquina. Não compilar binários com `-march=native`, não forçar governors, não aplicar overclock/undervolt e não alterar parâmetros de kernel sem evidência reproduzível.

## Firmware e drivers

Kernel, módulos, Mesa, firmware e drivers devem vir das fontes oficiais Mint/Ubuntu configuradas e assinadas. Firmware redistribuível só pode ser incluído quando sua licença e origem forem verificadas. Firmware não substitui o driver de kernel nem garante suporte a todos os dispositivos de uma família.

Drivers proprietários ou módulos externos — especialmente NVIDIA e Broadcom — não devem ser instalados automaticamente apenas com base no nome comercial do equipamento. Identificar primeiro o ID PCI/USB, verificar a disponibilidade na base Mint/Ubuntu, considerar Secure Boot e DKMS e preservar um caminho de recuperação.

Para GPUs NVIDIA, consultar o Gerenciador de Drivers do Linux Mint e a documentação do fabricante para o modelo/ramo exato. Não usar instaladores gráficos `.run` nem instalar ramos legados sem uma necessidade comprovada e validação de compatibilidade.

## Gerenciamento de energia

O Xfce utiliza `xfce4-power-manager` para ações de sessão, tela e bateria. O daemon de perfis de energia e os drivers do kernel só devem expor controles que o hardware realmente suporte. Não criar dois gerenciadores concorrentes nem escrever diretamente em sysfs a partir de widgets sem uma arquitetura de autorização revisada.

Não prometer ganhos de autonomia ou desempenho sem medições repetíveis no mesmo equipamento, com kernel, firmware, perfil, temperatura e carga registrados.

## Diagnóstico

As ferramentas de auditoria BRASIL devem ser não destrutivas por padrão. Relatórios precisam minimizar identificadores pessoais, usar permissões privadas e explicar limitações. A ausência de um sensor ou interface sysfs não deve ser tratada automaticamente como falha de hardware.

A suíte de diagnóstico pode verificar CPU, RAM, PCI/GPU, OpenGL/Vulkan, áudio, rede, USB, armazenamento, sensores e serviços. A disponibilidade de uma ferramenta depende do conteúdo efetivamente instalado na ISO; não assumir que todos os utilitários opcionais estão presentes.

## Critérios de validação

- Testar instalação e primeiro boot em hardware físico representativo.
- Identificar a ISO por commit e SHA-256.
- Verificar Wi-Fi, Bluetooth, áudio, vídeo, USB, armazenamento, brilho e suspensão/retomada.
- Registrar drivers e IDs PCI/USB reais, sem inferir variantes pelo nome do modelo.
- Repetir testes após alterações que afetem kernel, firmware, drivers ou instalação.
- Tratar resultados de QEMU/GitHub Actions como validação automatizada, não como certificação de hardware físico.
