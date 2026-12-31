# Checklists mestres do BRASIL Linux

**Revisão:** 31/12/2026  
**Estado do produto:** experimental; a ISO XFCE atual ainda depende de validação física.

Este documento resume os portões do projeto. A [matriz de validação](VALIDATION-MATRIX.md) guarda os resultados detalhados e suas evidências; o [plano de estabilização](RELEASE-STABILIZATION.md) define a sequência para uma futura release. Não marcar uma etapa como concluída apenas porque existe um script, pacote ou workflow.

## Arquitetura atual

- [x] Debian 13 Trixie amd64 como base da geração atual.
- [x] XFCE como único ambiente gráfico no Live e no sistema instalado, com LightDM.
- [x] GNOME Software como loja única, com plugins Debian para APT, Flatpak e fwupd.
- [x] Calamares como instalador único, usando instalação offline a partir do SquashFS da própria ISO.
- [x] Kernel oficial Debian `linux-image-amd64`; sem kernel próprio ou chave MOK do projeto.
- [x] Repositórios Debian oficiais e repositório BRASIL assinado, com TLS e validação de assinaturas APT.
- [x] Atualizações automáticas limitadas às origens Debian Security conforme a [política de atualizações](UPDATE-POLICY.md); sem reinicialização automática.
- [x] Uma única ISO principal com Calamares; não manter variantes paralelas de desktop ou de diagnóstico.

## Build mais recente em andamento — run #463

- [ ] Concluir o [workflow #463](https://github.com/BrasilLinuxOficial/BRASIL-LINUX/actions/runs/53030547498), originado do commit `9288d6a01dd37dd5ad6294bdf86084cbc52fea2c`.
- [ ] Conferir artefato ISO, proveniência e `SHA256SUMS`; exigir sucesso do smoke test UEFI Secure Boot antes de promover o resultado a candidata.
- [ ] Após a conclusão, atualizar os registros desta checklist e da matriz para identificar a candidata pelo run, commit e SHA-256 exatos.

Enquanto o run #463 não terminar com build e smoke test aprovados, a #460 permanece a última candidata com evidência QEMU aprovada; os registros de testes físicos abaixo não devem ser transferidos para uma imagem diferente.

## Candidata XFCE atual — ISO #460

- [x] Build principal concluído: [workflow #460](https://github.com/BrasilLinuxOficial/BRASIL-LINUX/actions/runs/53016424363).
- [x] Provenìência registrada para o commit `eb641a995b7f8357e92653b26d6e4e9414c12631`.
- [x] Artefato ISO `brasil-linux-calamares-amd64-experimental`, ID `18350823730`.
- [x] SHA-256 registrado: `1f0a1e4f664f1d394447cbe99318b63681fa845fcf9302e049b79ea05bc7814d`.
- [x] Smoke test QEMU UEFI com Secure Boot aprovado; o convidado confirmou Secure Boot ativo, kernel Debian amd64, marcador de sessão XFCE e conteúdo VGA visível.
- [ ] Baixar a ISO e conferir localmente o SHA-256 contra `SHA256SUMS` antes de gravar a mídia.
- [ ] Registrar os resultados físicos desta exata ISO; o resultado de QEMU não substitui essa etapa.

A #460 continua experimental. O boot físico da antiga candidata KDE #240 e a instalação Calamares da #216 são registros históricos de outras gerações e não aprovam a ISO XFCE atual.

## Validação física da ISO #460

- [ ] Iniciar a ISO identificada pelo SHA-256 acima no Lenovo ThinkPad T495 e registrar data, modo de firmware e resultado do LightDM/XFCE.
- [ ] Verificar a sessão Live, o menu/painel, rede, áudio, reprodução de vídeo, portas USB e montagem/leitura/gravação de uma mídia de teste.
- [ ] Abrir o GNOME Software e conferir a disponibilidade das origens APT e Flatpak; fwupd deve ser tratado conforme o hardware compatível.
- [ ] Verificar reinicialização e desligamento da sessão Live.
- [ ] Registrar separadamente itens não testados, inconclusivos ou reprovados na [matriz de validação](VALIDATION-MATRIX.md).

## Instalação Calamares da ISO #460

- [ ] Usar um SSD/HDD separado e descartável para o teste, com pelo menos 40 GiB e sem dados importantes. Não usar o disco de uso diário.
- [ ] Confirmar cuidadosamente modelo e capacidade do disco de destino antes de iniciar o particionamento; cancelar se houver qualquer dúvida.
- [ ] Concluir a instalação offline pelo Calamares e registrar eventuais avisos ou falhas.
- [ ] Confirmar primeiro boot, login LightDM/XFCE, rede, áudio, USB e operações essenciais no sistema instalado.
- [ ] Confirmar fontes APT Deb822 sem duplicidade, atualização APT com assinaturas válidas, política Debian Security e sincronização NTP.
- [ ] Verificar estado de Secure Boot após a instalação separadamente; o boot da mídia Live não o comprova.
- [ ] Registrar logs relevantes, resultado por item e SHA-256 da mídia na matriz de validação.

## Segurança, manutenção e release

- [x] Exigir na branch protegida `main` os checks `validate`, `validate-calamares-apt-debian`, `Analyze (actions)` e `Analyze (python)`.
- [x] Manter validação de scripts, testes de integração, resolução de dependências Debian Trixie e CodeQL em PRs.
- [x] Integrar AppArmor do Debian Trixie e habilitar sua unidade para o primeiro boot instalado; a sessão Live preserva as condições de exclusão do Debian.
- [x] Manter coleta de diagnóstico local, revisão manual e anexação explícita pelo usuário; não enviar relatórios automaticamente.
- [x] Publicar `SECURITY.md` e formulário privado personalizado de vulnerabilidades.
- [ ] Habilitar e testar Private vulnerability reporting no GitHub; a existência do formulário não ativa o recurso.
- [ ] Completar os testes físicos e de instalação exigidos pela política de estabilidade.
- [ ] Validar recuperação e funcionamento prolongado da instalação em hardware de teste.
- [ ] Concluir revisão de licenças, proveniência, avisos de terceiros e conteúdo efetivamente distribuído na ISO.
- [ ] Preparar assinatura da ISO, SHA-256, manifesto de pacotes, proveniência e notas de versão.
- [ ] Publicar uma release somente após cumprir os portões aplicáveis da [política de estabilidade](STABILITY-POLICY.md).

## Regras de mudança enquanto a candidata aguarda validação

- Não alterar kernel, GRUB, parâmetros de boot, firmware, drivers, manifestos de pacotes ou integração Calamares sem defeito reproduzível ou necessidade técnica demonstrada.
- Não adicionar outro ambiente gráfico ou uma segunda loja de aplicativos.
- Não relaxar assinatura APT, TLS, CodeQL, proteção de branch ou critérios do smoke test para obter CI verde.
- Fazer mudanças isoladas em branches e PRs, com testes proporcionais ao impacto.
- Diferenciar sempre evidência de build, QEMU, boot físico, sessão Live e instalação em disco.

## Fonte de verdade

- [ROADMAP.md](../ROADMAP.md): direção e sequência de desenvolvimento.
- [VALIDATION-MATRIX.md](VALIDATION-MATRIX.md): resultados e evidências por componente.
- [TESTING.md](TESTING.md): procedimentos e última candidata.
- [RELEASE-STABILIZATION.md](RELEASE-STABILIZATION.md): portões de estabilidade e promoção.


## Experiência de primeira utilização — Windows para Linux

- [ ] Executar e registrar o roteiro de [experiência de primeira utilização](BEGINNER-EXPERIENCE.md) na ISO XFCE identificada por commit e SHA-256.
- [ ] Confirmar que tarefas essenciais (Wi-Fi, arquivos, áudio, USB, navegador, aplicativos e desligamento) podem ser concluídas sem terminal.
- [ ] Confirmar instalação e remoção de aplicativo de teste pelo GNOME Software, sem comandos APT manuais.
- [ ] Revisar linguagem das mensagens, traduções pt_BR, teclado ABNT2, acessibilidade e instruções de recuperação.
- [ ] Testar Calamares em disco dedicado descartável; confirmar que o destino e o risco de perda de dados são claros.
- [ ] Observar pelo menos três participantes iniciantes executando tarefas essenciais sem orientação inicial; registrar obstáculos e correções sem coletar dados pessoais.
- [ ] Registrar cada resultado como aprovado, reprovado, inconclusivo ou não testado na matriz; não inferir aprovação por presença de pacote ou teste QEMU.
