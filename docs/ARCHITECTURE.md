# Arquitetura do BRASIL Linux

## Estado da decisão

A arquitetura descrita aqui é **provisória**. Debian 13 Trixie é a base inicial de desenvolvimento, não uma escolha irreversível nem uma declaração de superioridade em desempenho. A decisão final depende de build reproduzível, boot, instalação, segurança, atualização e testes comparativos.

## Requisitos de projeto

1. Ser possível construir a imagem de forma automatizada no GitHub Actions.
2. Ter um ciclo de manutenção sustentável por uma equipe pequena.
3. Permitir atualizações de segurança e correções rastreáveis.
4. Suportar hardware amd64 amplo, incluindo GPUs AMD.
5. Oferecer uma experiência desktop e de jogos sem depender de patches proprietários desnecessários.
6. Ter rollback ou recuperação documentada.
7. Não sacrificar estabilidade por ganhos de desempenho não medidos.

## Base e política de distribuição

- Base inicial: Debian 13 (Trixie), amd64.
- Gerenciamento: APT e pacotes Debian.
- Repositórios: Debian oficial como fonte padrão; backports somente para componentes selecionados, revisados e testados.
- Não misturar indiscriminadamente suites Debian nem habilitar repositórios de terceiros sem revisão.
- Não fixar números de versão de kernel, Mesa ou componentes gráficos na documentação sem registrar a origem e a data de validação.
- Reavaliar Debian, Ubuntu LTS e Fedora em protótipos comparáveis antes de declarar a base definitiva.
- Não manter duas bases de produção em paralelo na primeira geração.

## Camadas

1. **Boot:** UEFI como alvo prioritário; suporte a BIOS legado será validado e documentado. Bootloader e parâmetros devem ser testados em VM e hardware.
2. **Sistema-base:** Debian, APT, systemd, bibliotecas, certificados e ferramentas essenciais.
3. **Hardware:** kernel, microcódigo Intel/AMD quando aplicável, firmware, AMDGPU, Mesa, RADV, áudio e rede.
4. **Desktop:** XFCE como ambiente gráfico único no Live e no sistema instalado, com LightDM GTK Greeter e pacote de identidade original BRASIL Clássico. O Calamares extrai offline o mesmo SquashFS incluído na ISO; não há seletor entre desktops nem segunda instalação por rede.
5. **Aplicações:** GNOME Software como loja gráfica no XFCE, com plugins Debian para APT, Flatpak e fwupd; navegador, ferramentas de produtividade e componentes de jogos selecionados por política de manutenção.
6. **Operação:** atualização, segurança, diagnóstico, recuperação e documentação.
7. **Engenharia:** build, testes, SBOM/proveniência, checksums, assinatura e releases.

## Gráficos AMD

Para a Radeon RX 6600, a direção inicial é:
- Driver de kernel AMDGPU.
- Mesa para OpenGL.
- RADV para Vulkan.
- Firmware AMD apropriado.
- Bibliotecas de 64 e 32 bits quando necessárias para jogos.

A versão final deve ser uma combinação validada de kernel, firmware e Mesa. Não assumir que a versão mais recente de um componente isolado oferece o melhor resultado. AMDGPU-PRO não será padrão sem requisito concreto e teste que justifique sua inclusão.

## Aceleração e decodificação de vídeo

A camada comum de vídeo mantém VA-API para GPUs AMD/Intel suportadas, compatibilidade VDPAU via Mesa, integração GStreamer e ferramentas de diagnóstico no perfil XFCE único. Os drivers livres apropriados são disponibilizados em conjunto; a presença dos pacotes não promete que toda GPU decodifique todos os codecs. NVIDIA proprietária permanece opcional e é tratada separadamente. Consulte [docs/VIDEO-ACCELERATION.md](VIDEO-ACCELERATION.md).

## Gerenciamento de energia

A política de perfis, ações AMDGPU, detecção de hardware e defaults conservadores está documentada em [docs/POWER-MANAGEMENT.md](POWER-MANAGEMENT.md). No XFCE, o xfce4-power-manager cuida de brilho, suspensão e notificações de energia; o Power Profiles Daemon mantém os perfis de energia suportados pelo kernel/plataforma. PowerDevil não é instalado. Não adicionar gerenciadores concorrentes nem forçar governors ou parâmetros de kernel.

## Perfis de produto

### Universal
- Uma configuração genérica amd64.
- Binários distribuídos sem -march=native.
- Defaults conservadores e compatibilidade como prioridade.
- Nenhum ajuste agressivo aplicado apenas porque funcionou na máquina de referência.

### Performance
- Mesmo sistema-base e repositórios da edição Universal.
- Ajustes opcionais por pacote/configuração.
- Cada ajuste tem hipótese, baseline, método, resultado, hardware testado e reversão.
- Nenhum perfil deve desativar segurança ou atualizações.
- Não constitui uma segunda distribuição ou uma suite Debian separada.

## Sistema de arquivos e recuperação

- ext4 como opção padrão inicial por simplicidade e compatibilidade.
- Btrfs poderá ser oferecido como opção de instalação se snapshots, espaço e recuperação forem testados.
- Manter um kernel anterior quando tecnicamente viável.
- Documentar recuperação de boot e restauração de snapshots.
- Não prometer rollback transacional completo em uma instalação APT tradicional.

## Segurança e atualizações

- Repositórios Debian assinados e verificação APT habilitada.
- Repositório próprio, se criado, deverá ter metadados assinados e processo de publicação controlado.
- Atualizações de segurança devem permanecer habilitadas na ISO instalada.
- Actions com permissões mínimas; actions externas devem ser fixadas por SHA em pipelines de release.
- Gerar checksums e, antes de release pública, assinar artefatos.
- Não publicar imagem como estável antes de testes de atualização e recuperação.

## Construção e qualidade

A ISO principal em desenvolvimento é uma imagem Live Debian Trixie com XFCE e Calamares, que instala offline a partir do SquashFS local. O pipeline registra commit, suite, arquitetura, versões das ferramentas, proveniência, logs e SHA-256; também executa um smoke test UEFI com Secure Boot. Esses gates automatizados não substituem a instalação e a validação da sessão XFCE em hardware físico.

## Decisões ainda abertas

- Aprovar a base Debian definitiva após protótipos comparáveis e validação de manutenção.
- Definir a cadência de atualização e validação de kernel, Mesa, firmware e microcódigo.
- Medir consumo de memória, responsividade e desempenho do XFCE em hardware real.
- Definir o escopo suportado para BIOS legado, além do alvo UEFI prioritário.
- Concluir a validação funcional do Calamares, recuperação e manutenção em hardware físico.
- Definir política de suporte e assinatura dos artefatos de release.
