# Testes e critérios de aceite

## Regra de interpretação

Build, boot em VM, boot físico e instalação em disco são evidências diferentes. Um não substitui o outro.

A arquitetura atual é BRASIL Linux Clássico: Debian 13 Trixie amd64, XFCE como único desktop, LightDM e GNOME Software com plugins Debian. A ISO principal inclui Calamares e instala offline a partir do SquashFS da própria mídia. Resultados de imagens KDE/Plasma antigas são históricos e não aprovam a arquitetura XFCE atual.

## Automação atual

- **Validate repository:** verifica estrutura, sintaxe, formatação e testes automatizados do repositório.
- **CodeQL:** analisa código Python e GitHub Actions.
- **Build ISO:** constrói a única ISO principal com Calamares, valida APT com TLS e assinaturas, exige o repositório Debian trixie-security, gera SHA-256 e proveniência.
- **Smoke test QEMU:** executa somente um teste UEFI com Secure Boot habilitado, usando OVMF com SMM e pflash protegido. O teste confirma a entrada do kernel Debian assinado, a condição Secure Boot no convidado, o marcador de sessão XFCE e conteúdo VGA visível.

### Critérios exatos do smoke test UEFI

O workflow confirma por OCR que o menu GRUB está visível e seleciona a entrada Debian amd64, sem escolher uma entrada fail-safe ou um kernel que não seja o Debian padrão. O convidado deve emitir o marcador BLACKSTAR_QEMU_XFCE_SESSION_READY com uma versão de kernel terminada em -amd64; o log também precisa conter SecureBoot enabled, reportado pelo mokutil dentro da VM.

A captura VGA é aprovada somente quando o verificador encontra conteúdo visível no quadro inteiro, na região central e no painel. Isso impede que um painel isolado sobre uma área de trabalho preta seja tratado como sessão pronta. O artefato de boot guarda logs seriais, captura de tela, OCR, resultado do verificador, proveniência e checksum.

O helper de prontidão faz parte da imagem, mas é um no-op em computadores físicos: exige detecção de virtualização e a porta serial /dev/ttyS0. Na VM, ele espera que os componentes XFCE iniciem, registra diagnósticos do convidado e transmite o marcador pela serial. A linha de boot de produção continua mínima, com boot=live components; não são acrescentados parâmetros de console serial à ISO.

O workflow atual não executa uma matriz BIOS/UEFI/UEFI Secure Boot: há somente o smoke test UEFI com Secure Boot. Esse teste não comprova compatibilidade com todo firmware físico, instalação em disco, rede real, áudio, aceleração de GPU física, suspensão, periféricos ou desempenho prolongado.

### Build mais recente ainda em andamento — run #463

- [Workflow #463](https://github.com/BrasilLinuxOficial/BRASIL-LINUX/actions/runs/53030547498), iniciado a partir do commit `9288d6a01dd37dd5ad6294bdf86084cbc52fea2c` após a integração da proteção que rejeita perfis AppArmor experimentais no snapshot final.
- Na última consulta ao GitHub, o job `build` permanecia `in_progress` na etapa `Diagnose host network and bootstrap Debian Trixie`; ainda não havia artefato ISO, `SHA256SUMS` ou resultado QEMU disponível.
- Este run ainda não é uma candidata aprovada. Até a conclusão do build e do smoke test, #460 continua sendo a última candidata com smoke test aprovado. Não atribuir ao run #463 o checksum nem os resultados da #460.

### Última candidata com smoke test aprovado — #460

- [Workflow #460](https://github.com/BrasilLinuxOficial/BRASIL-LINUX/actions/runs/53016424363), build e smoke test UEFI Secure Boot concluídos com sucesso em 31/12/2026.
- Commit-fonte: `eb641a995b7f8357e92653b26d6e4e9414c12631`; perfil `calamares`; `qemu_diagnostic=false`.
- Artefato ISO: [brasil-linux-calamares-amd64-experimental](https://github.com/BrasilLinuxOficial/BRASIL-LINUX/actions/runs/53016424363/artifacts/18350823730), ID `18350823730`.
- SHA-256 da ISO: `1f0a1e4f664f1d394447cbe99318b63681fa845fcf9302e049b79ea05bc7814d`. O job QEMU conferiu o arquivo com `SHA256SUMS` antes de iniciar o convidado; a conferência local após o download continua obrigatória.
- Pacote BRASIL: `brasil-xfce-branding 1.0.48`, instalado no Live e confirmado como candidato do repositório APT BRASIL assinado.
- Resultado UEFI Secure Boot: `uefi=XFCE_SESSION_REACHED_SERIAL_VISIBLE_VGA`; o convidado informou `SecureBoot enabled`, kernel Debian amd64, marcador de prontidão XFCE e conteúdo VGA visível.
- Logs e capturas de inicialização: [artefato brasil-linux-iso-boot-test](https://github.com/BrasilLinuxOficial/BRASIL-LINUX/actions/runs/53016424363/artifacts/18350504608), ID `18350504608`.

A aprovação vale somente para o build identificado e o smoke test virtual UEFI Secure Boot. **Boot físico, validação da sessão XFCE em hardware e instalação Calamares desta candidata permanecem pendentes.** Não transferir para a #460 os relatos de boot/instalação das gerações KDE #216 ou #240.

A ausência do marcador, a ausência de Secure Boot, a seleção incorreta do kernel ou a falta de conteúdo VGA reprova o smoke test. Não interpretar um job cancelado ou um artefato incompleto como aprovação.

## Validação física da ISO atual

A validação física deve usar a ISO normal, não uma imagem instrumentada ou um artefato de diagnóstico.

1. Baixe o artefato brasil-linux-calamares-amd64-experimental da execução da ISO.
2. Extraia a ISO, SHA256SUMS e provenance/source-revision.txt.
3. Calcule o SHA-256 local e compare todos os 64 caracteres com SHA256SUMS. Não grave nem inicialize uma imagem cujo hash não corresponda.
4. Registre o commit, o ID da execução, o hash e o modo de firmware utilizado.
5. Inicialize pelo pendrive no ThinkPad T495; repita na Machinist somente quando isso acrescentar validação útil. Aguarde o desktop XFCE, não considere apenas o menu de boot como aprovação.
6. Registre cada equipamento separadamente. Não transfira a aprovação de uma ISO anterior para uma nova geração.

### Checklist da sessão Live XFCE

- [ ] SHA-256 local corresponde ao arquivo SHA256SUMS.
- [ ] UEFI inicia a mídia e abre LightDM sem tela preta ou ciclo de login.
- [ ] XFCE abre e permanece estável durante uso normal.
- [ ] Painel, menu BRASIL, área de trabalho, Thunar e janelas funcionam.
- [ ] Resolução, monitor, brilho e aceleração gráfica funcionam.
- [ ] Teclado, mouse, touchpad, USB e dispositivos de armazenamento são reconhecidos.
- [ ] Ethernet e Wi-Fi conectam à rede.
- [ ] Saída de áudio, microfone e reprodução de vídeo funcionam.
- [ ] GNOME Software abre e exibe fontes APT, Flatpak e firmware compatíveis.
- [ ] Navegador e aplicações incluídas abrem normalmente.
- [ ] Reinicialização e desligamento funcionam.
- [ ] Suspensão e retomada são testadas quando aplicável.
- [ ] Ferramentas de auditoria e diagnóstico executam sem expor dados pessoais.

## Instalação Calamares

A ISO principal inclui Calamares; não existe uma variante separada sem instalador. A instalação deve ser testada somente em SSD/HDD separado, dedicado ao teste, com pelo menos 40 GiB e sem dados importantes. Faça backup e, sempre que possível, desconecte o disco do sistema diário. Se houver qualquer dúvida sobre o destino selecionado, cancele antes de aplicar o particionamento.

- [ ] Calamares abre e identifica corretamente o disco de teste.
- [ ] Idioma, teclado, fuso horário e usuário podem ser configurados.
- [ ] A instalação UEFI/GPT conclui sem erro no disco dedicado.
- [ ] O primeiro boot do sistema instalado inicia LightDM e a sessão XFCE.
- [ ] A loja GNOME Software, APT, Flatpak e rede funcionam.
- [ ] As fontes APT instaladas estão corretas, sem duplicidade e sem erro de assinatura.
- [ ] systemd-timesyncd está ativo e o relógio sincroniza após conectar à rede.
- [ ] A política de atualizações automáticas atua somente sobre Debian Security, com alimentação AC e sem reinicialização automática.
- [ ] GRUB, Secure Boot pós-instalação, reinicialização, desligamento e recuperação são verificados.
- [ ] Logs do Calamares e erros do primeiro boot são revisados.

Não testar instalação ao lado do Windows, criptografia ou particionamento manual antes de aprovar o ciclo básico em disco dedicado. Uma VM com disco virtual descartável pode ser usada como pré-verificação opcional, sem discos físicos do host conectados, mas não substitui a validação física planejada.

## Evidências históricas — gerações KDE anteriores

As evidências abaixo continuam válidas para as respectivas imagens e testes, mas não aprovam o desktop XFCE atual:

- **ISO #216:** protótipo Calamares KDE; o usuário relatou geração da ISO, boot físico e instalação no ThinkPad T495. A captura de 23/12/2026 mostra Debian 13, KDE Plasma 6.3.6 e Wayland. A instalação foi anterior à transição para XFCE.
- **ISO #217:** protótipo base sem Calamares; o smoke test QEMU não encontrou marcador de prontidão. Os resultados foram classificados como inconclusivos para a inicialização da sessão, e não como aprovação do desktop atual.
- **ISO #240:** candidata Calamares KDE no commit 53806b86e4ef3c1eed050026090586fe0776c15b, SHA-256 7445ccfcc9dfe921d21a2137da7068afa0cd30eb485b4e25b8c96418d48aec70. O usuário relatou boot físico no T495 e na Machinist. A conferência local do hash e o modo de firmware não foram informados; a instalação dessa geração não foi repetida.

Os relatos anteriores de rede, áudio, vídeo, USB, APT e sincronização de horário pertencem às instalações/imagens testadas naquele momento. Não devem ser atribuídos automaticamente à primeira ISO XFCE.

## Critério final

Uma candidata só pode ser considerada validada quando houver artefato identificado, SHA-256 conferido, proveniência revisada, smoke test UEFI Secure Boot aprovado e testes físicos aplicáveis registrados. O estado do projeto continua experimental até a conclusão dos portões definidos em docs/RELEASE-STABILIZATION.md.


## Aceitação para usuários vindos do Windows

A primeira utilização deve ser avaliada separadamente dos testes técnicos de boot e instalação. Use o roteiro [BEGINNER-EXPERIENCE.md](BEGINNER-EXPERIENCE.md) e associe os resultados ao commit e SHA-256 exatos da ISO.

- [ ] Completar Wi-Fi, navegação, gestão de arquivos, áudio, USB, instalação/remoção de aplicativo e desligamento sem terminal.
- [ ] Confirmar que GNOME Software permite localizar, instalar e remover um aplicativo de teste com APT/Flatpak sem expor detalhes técnicos desnecessários.
- [ ] Verificar mensagens de erro, traduções pt_BR, teclado ABNT2, acessibilidade e ajuda para iniciantes.
- [ ] Executar instalação Calamares somente em disco dedicado descartável; verificar se o risco de particionamento e o disco escolhido ficam claros.
- [ ] Observar pelo menos três pessoas sem experiência habitual em Linux, sem instruções durante a primeira tentativa; registrar tarefas concluídas, hesitações e pontos de confusão sem coletar dados pessoais.
- [ ] Corrigir bloqueadores e repetir os fluxos afetados.

Classifique cada tarefa como aprovada, reprovada, inconclusiva ou não testada. Não considere um fluxo aprovado por existir um pacote, por funcionar em QEMU ou por ter sido testado em outra ISO. Não declarar a distribuição pronta para iniciantes enquanto houver bloqueadores em tarefas essenciais ou risco de perda de dados pouco claro.
