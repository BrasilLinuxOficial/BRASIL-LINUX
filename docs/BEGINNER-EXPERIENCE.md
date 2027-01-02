# Experiência de primeira utilização — BRASIL Linux Clássico

## Objetivo

Permitir que uma pessoa habituada ao Windows, sem experiência prévia com Linux e sem conhecimento de terminal, consiga concluir as tarefas cotidianas por interfaces gráficas. A familiaridade visual ajuda na transição, mas não substitui clareza, segurança e documentação.

Este documento define critérios verificáveis. Não afirma que os fluxos já foram testados nem autoriza marcar a distribuição como pronta para iniciantes antes da validação da ISO identificada.

## Princípios de produto

1. **GUI primeiro:** tarefas comuns devem ter um caminho gráfico documentado. O terminal pode existir como ferramenta avançada, mas não pode ser requisito para uso cotidiano.
2. **Linguagem simples:** mensagens devem explicar o que aconteceu, o impacto e a próxima ação; evitar siglas sem explicação.
3. **Ações reversíveis:** antes de operações destrutivas, mostrar claramente o dispositivo/arquivo afetado e pedir confirmação.
4. **Sem surpresas:** não instalar, remover, atualizar ou alterar configurações críticas silenciosamente além das políticas já documentadas.
5. **Familiaridade sem imitação proprietária:** preservar identidade original BRASIL Linux e usar padrões de desktop reconhecíveis, sem redistribuir marcas ou ativos proprietários.
6. **Acessibilidade e pt-BR:** idioma, teclado ABNT2, escala, contraste, foco por teclado e nomes compreensíveis devem ser verificados.
7. **Estabilidade primeiro:** não adicionar serviços, extensões ou aplicativos residentes apenas para ornamentar a experiência.

## Roteiro de aceitação de primeira utilização

### A. Primeiro boot e sessão

- [ ] A ISO inicia no hardware de teste e apresenta LightDM sem tela preta, ciclo de login ou mensagens incompreensíveis.
- [ ] O usuário consegue iniciar a sessão XFCE e identificar painel, menu de aplicativos, área de trabalho, janelas e gerenciador de arquivos.
- [ ] O menu e os atalhos usam nomes claros em português brasileiro quando a tradução estiver disponível.
- [ ] O usuário consegue bloquear a sessão, sair, reiniciar e desligar por opções gráficas.
- [ ] O sistema não apresenta notificações repetitivas ou alertas sem orientação prática.

### B. Tarefas essenciais sem terminal

- [ ] Conectar e desconectar de uma rede Wi-Fi protegida usando a interface gráfica.
- [ ] Ajustar volume, selecionar saída de áudio e conectar um dispositivo Bluetooth, quando o hardware suportar.
- [ ] Ajustar resolução, escala e monitor externo.
- [ ] Abrir, copiar, mover, renomear, excluir e restaurar arquivos pela interface disponível.
- [ ] Conectar uma mídia USB, identificar onde ela aparece, e ejetá-la com segurança.
- [ ] Abrir navegador e aplicações pré-instaladas pelo menu.
- [ ] Instalar e remover um aplicativo de teste pelo GNOME Software, sem usar comandos APT no terminal.
- [ ] Compreender a diferença entre aplicações APT, Flatpak e firmware sem ser obrigado a conhecer esses termos técnicos.
- [ ] Verificar atualizações disponíveis e entender quando será necessário reiniciar, sem reinicialização automática inesperada.
- [ ] Encontrar ajuda para impressora e periféricos sem depender de comandos copiados da internet.

### C. Instalação e primeiro início

- [ ] O Live Installer do Linux Mint apresenta as opções de idioma, teclado e fuso horário de forma compreensível.
- [ ] A tela de particionamento explica com clareza qual disco será alterado e o risco de perda de dados.
- [ ] O usuário consegue cancelar sem aplicar mudanças se não tiver certeza do disco de destino.
- [ ] O teste de instalação é feito em disco dedicado, descartável e sem dados importantes; nunca em disco pessoal de uso diário.
- [ ] Após instalar, o primeiro boot apresenta LightDM e XFCE, com rede e loja disponíveis.
- [ ] O usuário consegue executar as tarefas essenciais do roteiro B na instalação, não apenas na sessão Live.

### D. Mensagens, suporte e recuperação

- [ ] Erros comuns de rede, falta de espaço, falha de instalação de aplicativo e atualização apresentam explicação e próximo passo.
- [ ] A central de ajuda explica como obter suporte e quais informações sanitizadas podem ser compartilhadas.
- [ ] Nenhum diagnóstico é enviado automaticamente; o usuário escolhe se deseja anexar ou compartilhar um relatório.
- [ ] A documentação distingue claramente instruções para iniciantes e procedimentos avançados.
- [ ] Há instruções de recuperação para falhas de inicialização e atualização, testadas antes de anunciar a função como suportada.

## Teste com pessoas iniciantes

Realizar uma sessão observada com pelo menos três participantes que não usem Linux habitualmente. Não orientar durante a execução inicial. Pedir que cada participante:

1. conecte-se ao Wi-Fi;
2. abra o navegador e localize um arquivo na pasta pessoal;
3. ajuste o volume e a resolução;
4. instale e depois remova um aplicativo de teste pelo GNOME Software;
5. encontre como desligar o computador.

Registrar, sem dados pessoais: tarefa, conclusão, tempo aproximado, hesitações, mensagens confusas e ajuda solicitada. Depois da primeira tentativa, recolher comentários e repetir somente os fluxos corrigidos. Não tratar uma amostra pequena como prova estatística de usabilidade.

## Critérios de aprovação

- Todas as tarefas essenciais do roteiro B devem ser concluídas sem terminal.
- Nenhuma tarefa pode induzir o usuário a formatar ou modificar o disco errado.
- Não pode haver bloqueador de login, rede, loja, atualização ou desligamento.
- Problemas não bloqueadores devem ter instrução clara e ser registrados.
- Resultados precisam estar associados ao commit e SHA-256 exatos da ISO e registrados na matriz de validação.
- A aprovação automatizada/QEMU não substitui teste físico nem observação com iniciantes.

## Fora do escopo desta checklist

Esta checklist não autoriza trocar o desktop XFCE, adicionar uma segunda loja, instalar ferramentas redundantes, alterar o kernel, introduzir parâmetros GRUB experimentais ou prometer compatibilidade universal. Qualquer recurso novo deve justificar dependências, manutenção, segurança e impacto na ISO antes de ser proposto.
