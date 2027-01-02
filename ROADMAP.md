# Roadmap BRASIL Linux

Marcar uma tarefa como concluída exige implementação, teste e documentação. Criar arquivo ou workflow não equivale a validar funcionalidade.

## Estado atual do produto

A linha ativa de desenvolvimento deste projeto é **BRASIL-LINUX 27 Xfce**, na branch `migration/ubuntu-26.04-lts`, baseada em **Linux Mint 27 Xfce / Ubuntu 26.04 LTS**. A ISO candidata foi compilada, passou pelas verificações automatizadas e foi instalada/testada em equipamento real sem problemas relatados pelo testador. A próxima etapa é fechar a proveniência da compilação, revisar licenças e documentação e preparar a Beta 1. Ainda não há release pública aprovada.

A antiga linha Debian 13 descrita em partes das seções abaixo é histórica e não deve ser usada como especificação da ISO Mint. Para a migração ativa, prevalecem os critérios desta seção e os workflows/scripts em `.github/workflows/*mint-27*` e `build/mint-27/`. Não marcar como concluídas tarefas que ainda não tenham evidência específica da ISO Mint.

## Migração ativa — Linux Mint 27 Xfce

- [x] Adotar Linux Mint 27 Xfce como base, preservando o instalador e os componentes próprios do Mint.
- [x] Utilizar Ubuntu 26.04 LTS como base dos repositórios Ubuntu.
- [x] Preservar APT/DEB, Multiverse e Flatpak/Flathub; não incluir Snap/snapd na instalação padrão.
- [x] Configurar o repositório APT oficial do Google Chrome como opção, sem instalar o navegador por padrão.
- [x] Aplicar política de atualizações automáticas limitada às origens Ubuntu Security/ESM, sem reinicialização automática e respeitando a opção administrativa de desativar atualizações.
- [x] Gerar ISO candidata e aprovar verificações automatizadas de build, integridade da base Mint e compatibilidade dos pacotes.
- [x] Instalar e testar a ISO candidata em equipamento real; nenhum problema foi relatado pelo testador.
- [ ] Gerar nova ISO a partir do commit final de preparação e conferir os relatórios e o SHA-256 da ISO.
- [ ] Revisar licenças, avisos de copyright, marcas e redistribuição de todos os componentes incluídos.
- [ ] Finalizar notas PT-BR/EN com nome exato do artefato, commit, data e SHA-256 verificado.
- [ ] Publicar a Beta 1 como rascunho, revisar os anexos e só então torná-la pública.
- [ ] Manter a ISO e os relatórios da release disponíveis por prazo adequado, sem depender de artefatos temporários de CI.


## 01 — Fundação
- [x] Estrutura documental e scaffold inicial.
- [ ] Confirmar nome, identidade, licença e política de marcas.
- [ ] Definir versionamento e política de suporte.
- [ ] Revisar contribuição, segurança e templates.

## 02 — Arquitetura
- [x] Registrar Debian 13 amd64 como base provisória.
- [x] Definir perfis Universal e Performance sobre uma base comum.
- [x] Documentar critérios de comparação Debian, Ubuntu LTS e Fedora.
- [ ] Aprovar base definitiva após protótipos e validação.
- [x] Definir a política-base: kernel oficial Debian, firmware/Mesa dos repositórios Debian e APT assinado.
- [ ] Definir cadência de kernel, Mesa, firmware e validar combinações em hardware físico.
- [ ] Definir UEFI e eventual suporte BIOS legado.

## 03 — Sistema-base
- [x] Criar configuração inicial live-build.
- [x] Corrigir o script para habilitar segurança e exigir APT seguro.
- [x] Validar a suite trixie-security no build real e na imagem gerada.
- [x] Construir ISO experimental no Actions.
- [x] Manter a linha de inicialização Debian Live mínima (`boot=live components`), com teste de regressão e documentação.
- [x] Incluir e habilitar `systemd-timesyncd` pela unidade oficial do Debian (`sysinit.target`), com teste offline de habilitação e documentação.
- [x] Verificar artefato, checksum e logs.
- [x] Registrar boots BIOS/UEFI alcançando userspace em protótipos históricos; esse resultado não substitui o smoke test UEFI Secure Boot nem a validação física da ISO XFCE atual.
- [ ] Testar rede, armazenamento e sessão live.

## 04 — Protótipos comparativos
- [ ] Construir protótipo Ubuntu LTS com escopo equivalente.
- [ ] Construir protótipo Fedora com XFCE e escopo equivalente, caso a comparação entre bases continue sendo necessária.
- [ ] Comparar build, boot, instalação, atualização e manutenção.
- [ ] Comparar desempenho em hardware físico sob condições controladas.
- [ ] Registrar decisão final em ADR.

## 05 — Kernel e CPU
- [ ] Medir baseline de desempenho do kernel Debian oficial.
- [x] Criar auditoria automatizada de hardware e scripts de perfil Universal/Performance.
- [x] Integrar suíte automática de testes rápidos de hardware e relatório à ISO live.
- [x] Adicionar ferramenta reproduzível de benchmark de CPU e memória.
- [ ] Executar baseline e perfil Performance no Xeon/RX 6600 físico.
- [ ] Validar microcode Intel e SMT.
- [ ] Medir escalonamento e governor.
- [ ] Avaliar flags sem quebrar portabilidade.
- [x] Manter o kernel oficial Debian como única opção; não manter compilação de kernel própria.

## 06 — Memória e armazenamento
- [ ] Medir RAM em idle e sob carga.
- [ ] Comparar zRAM ligada/desligada com workloads reais.
- [ ] Avaliar zRAM e swap.
- [ ] Validar TRIM e parâmetros de armazenamento.
- [ ] Medir I/O em SSD, NVMe e SATA.
- [ ] Documentar reversão.

## 07 — GPU e multimídia
- [x] Incluir firmware AMD, Mesa/RADV e ferramentas de diagnóstico no manifesto base.
- [ ] Validar firmware AMD, AMDGPU, Mesa e RADV no hardware físico.
- [ ] Testar OpenGL, Vulkan e aceleração de vídeo.
- [ ] Validar PipeWire.
- [ ] Testar RX 6600 e uma GPU alternativa.
- [ ] Testar suspensão e retomada.

## 08 — Desktop e instalador
- [x] Definir XFCE como o único ambiente gráfico no Live e no sistema instalado.
- [x] Integrar LightDM e LightDM GTK Greeter como gerenciador de login.
- [x] Integrar Thunar, Whisker Menu, painel XFCE, Xfwm4 e utilitários do desktop.
- [x] Fornecer identidade visual original BRASIL Clássico, sem redistribuir ativos proprietários do Windows.
- [x] Integrar GNOME Software como loja dentro do XFCE, sem GNOME Shell, GDM ou uma segunda sessão.
- [x] Habilitar plugins Debian do GNOME Software para APT, Flatpak e fwupd.
- [x] Consolidar Calamares como instalador da única ISO principal.
- [x] Instalar offline usando o SquashFS local da mídia; não reconstruir o destino por debootstrap nem baixar outro desktop.
- [x] Manter a política de atualizações Debian Security no sistema instalado e desativada na sessão Live.
- [x] Gerar a candidata XFCE #460 no commit `eb641a995b7f8357e92653b26d6e4e9414c12631`, instalar `brasil-xfce-branding 1.0.48` pelo APT BRASIL assinado, conferir SHA-256 e aprovar o smoke test UEFI Secure Boot; permanece como última candidata aprovada enquanto o run #463 não concluir.
- [ ] Concluir o [workflow ISO #463](https://github.com/BrasilLinuxOficial/BRASIL-LINUX/actions/runs/53030547498), commit `9288d6a01dd37dd5ad6294bdf86084cbc52fea2c`, e conferir artefato, proveniência, SHA-256 e smoke test antes de substituir a candidata documentada.
- [ ] Validar sessão XFCE, LightDM, rede, áudio, vídeo, USB e GNOME Software na ISO aprovada mais recente em hardware físico.
- [ ] Executar instalação Calamares da candidata XFCE atual em disco de teste separado e validar primeiro boot.
- [ ] Inspecionar as fontes APT instaladas, sincronização NTP, Secure Boot pós-instalação e recuperação.
- [ ] Medir consumo e responsividade do XFCE em hardware real.
- [ ] Validar acessibilidade, localização pt_BR, teclado ABNT2 e fluxos cotidianos de usuário iniciante.
- [ ] Executar roteiro de primeira utilização Windows → Linux, incluindo tarefas essenciais sem terminal e instalação/remoção pelo GNOME Software.
- [ ] Observar ao menos três participantes iniciantes, corrigir bloqueadores e registrar evidências por ISO em docs/BEGINNER-EXPERIENCE.md.

## 09 — Aplicativos
- [x] Definir conjunto de aplicações essenciais para a experiência XFCE.
- [x] Integrar GNOME Software e plugins Debian para APT, Flatpak e fwupd.
- [x] Configurar Flathub por descriptor oficial com HTTPS e validação GPG.
- [x] Integrar compatibilidade opcional com aplicativos Windows por Wine, sem executar instaladores automaticamente.
- [ ] Validar Steam/Proton e bibliotecas 32-bit em hardware de referência.
- [ ] Medir e documentar o tamanho final da ISO e o espaço ocupado após instalação.

## 10 — Segurança
- [x] Usar repositórios Debian oficiais, HTTPS, verificação TLS e assinaturas APT.
- [x] Publicar o repositório BRASIL Linux com metadados APT assinados e chave distribuída por keyring.
- [x] Limitar atualizações automáticas às origens Debian Security do Trixie, somente com alimentação AC detectada e sem reinicialização automática.
- [x] Preservar a opção administrativa de desativar atualizações automáticas e não executar APT periódico na sessão Live.
- [x] Manter kernel, módulos, shim e GRUB EFI da cadeia oficial assinada do Debian; não distribuir kernel customizado.
- [x] Integrar o pacote AppArmor oficial Debian Trixie e habilitar `apparmor.service` no sistema instalado, preservando as condições que impedem a execução na sessão Live e sem incluir perfis experimentais.
- [ ] Validar AppArmor em instalação física, firewall, serviços habilitados, permissões e recuperação.
- [x] Publicar `SECURITY.md` e o formulário `.github/VULNERABILITY_REPORT.yml`, com orientação segura para quando o canal privado não estiver disponível.
- [ ] Habilitar e testar Private vulnerability reporting nas configurações do repositório GitHub; só anunciar o canal privado como operacional após confirmar o botão de envio.
- [ ] Assinar a ISO candidata e os metadados de release antes de publicação estável.

## 11 — CI/CD
- [x] Executar validação estrutural, sintaxe, formatação e testes automatizados em PRs.
- [x] Fixar Actions externas por SHA completo nos workflows.
- [x] Executar CodeQL para Python e GitHub Actions.
- [x] Construir a ISO única com Calamares após alterações relevantes na main ou por execução manual.
- [x] Preservar logs, checksum SHA-256 e proveniência do artefato.
- [x] Publicar o repositório APT assinado após mudanças nos pacotes BRASIL.
- [x] Implementar um único smoke test QEMU UEFI com Secure Boot, verificando kernel Debian, marcador de sessão XFCE e conteúdo VGA; a aprovação de cada candidata continua condicionada ao resultado da execução.
- [x] Exigir no ruleset ativo da `main` os checks `validate`, `validate-calamares-apt-debian`, `Analyze (actions)` e `Analyze (python)`, com política estrita de status.
- [ ] Publicar releases versionadas somente após aprovação dos critérios físicos e de segurança.

## 12 — Testes e benchmarks
- [x] Manter a matriz de validação em docs/VALIDATION-MATRIX.md alinhada à arquitetura XFCE e ao workflow atual.
- [ ] Comparar baseline Debian e BRASIL Linux.
- [ ] Registrar versões, comandos e resultados.
- [ ] Bloquear regressões críticas.

## 13 — Release
- [ ] Congelar escopo.
- [ ] Validar ISO candidata.
- [ ] Revisar licenças e documentação.
- [ ] Gerar checksums, assinatura e notas.
- [ ] Publicar release e problemas conhecidos.

## 16 — Manutenção
- [ ] Acompanhar atualizações Debian, kernel, Mesa e firmware.
- [ ] Reexecutar testes.
- [ ] Corrigir vulnerabilidades e bugs.
- [ ] Atualizar changelog e roadmap.
- [ ] Planejar próxima versão.

## 14 — Plataforma Lenovo ThinkPad T495
- [ ] Executar `scripts/blackstar-t495-audit.sh` e revisar o relatório sanitizado; confirmar SKU exato do Ryzen 7 PRO e inventário PCI/USB/ACPI.
- [ ] Validar boot UEFI, armazenamento e sessão XFCE no hardware físico.
- [ ] Validar AMDGPU/Vega, firmware, Mesa, Vulkan, aceleração de vídeo e brilho.
- [ ] Identificar e validar as variantes Wi-Fi/Bluetooth e Ethernet.
- [ ] Validar teclado, Fn, TrackPoint, touchpad, webcam, microfone e leitor biométrico quando presentes.
- [ ] Validar USB-A/USB-C, carregamento, HDMI/DisplayPort e leitor SD quando presentes.
- [ ] Validar bateria, consumo, frequência da CPU, temperaturas, ventoinha e suspensão/retomada.
- [ ] Manter o perfil T495 independente do perfil Machinist MR9A PRO/X99.

## 15 — Áudio específico de notebooks
- [ ] Comparar os XMLs locais com o estudo upstream sem publicar arquivos proprietários.
- [ ] Executar primeiro dry-run sem perfil explícito e depois `music`; inspecionar todos os avisos e valores antes de qualquer geração de preset.
- [ ] Não implementar ativação automática nem escrever em diretórios EasyEffects por padrão.
- [ ] Validar clipping, headroom, latência, consumo e saídas externas em T495 físico.
- [ ] Não declarar equivalência com Dolby APO nem compatibilidade de áudio sem teste auditivo controlado.

## Critério geral
Uma tarefa só pode ser marcada [x] quando houver evidência verificável: teste, log, benchmark, revisão ou release.
