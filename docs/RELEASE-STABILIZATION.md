# Plano de estabilização e prontidão para release

**Revisão:** 31/12/2026  
**Estado:** estabilização em andamento; nenhuma release estável aprovada.  
**Escopo desta revisão:** documentação e critérios. A arquitetura atual é BRASIL Linux Clássico com XFCE único, LightDM, GNOME Software e Calamares offline. Os registros KDE/Plasma desta página descrevem gerações históricas, não a ISO XFCE atual. Nenhum pacote, kernel, GRUB, parâmetro de boot, configuração do Calamares ou conteúdo da ISO foi alterado.

## 1. Evidências físicas confirmadas pelo usuário

Os itens abaixo são relatos de testes físicos do usuário e não foram convertidos em afirmações sobre recursos que não foram testados:

| Equipamento | Resultado informado | Limite do registro |
|---|---|---|
| Lenovo ThinkPad T495 | A candidata Calamares #240 iniciou normalmente, conforme confirmação do usuário; a instalação anterior pelo Calamares e o primeiro boot instalado pertencem à ISO #216. | O boot live da #240 foi associado pelo usuário ao run #240; SHA-256 local e modo BIOS/UEFI/Secure Boot não foram informados. A instalação da #240 não foi repetida. |
| Computador Machinist | A candidata Calamares #240 iniciou normalmente, conforme confirmação do usuário. | O boot live foi associado pelo usuário ao run #240; modelo/revisão exatos, SHA-256 local e modo de firmware não foram informados. Isso não certifica a compatibilidade completa da placa. |

No protótipo KDE instalado no T495 pelo Calamares, o usuário informou que APT funciona normalmente e que data/hora sincronizam automaticamente. A captura compartilhada em 23/12/2026 mostra Debian 13 Trixie, Ryzen 7 PRO 3700U, Radeon Vega 10, KDE Plasma 6.3.6/KWin Wayland e conexão Wi-Fi. O usuário também relatou testes básicos de internet cabeada, áudio, reprodução de vídeo, USB e pendrives em gerações anteriores. Não foram anexados logs de todos esses testes; esses resultados não certificam a ISO XFCE atual.

**Importante:** os boots #240 e a instalação #216 pertencem a gerações KDE anteriores à arquitetura XFCE. Portanto, são evidências históricas válidas para aquelas imagens, mas não substituem a validação identificada da ISO XFCE atual.

## 2. Automação atual e histórico QEMU

A documentação desta revisão parte da `main` no commit `02d9644e6d96bb7d40f45166951e93a7d7dd1f45`. A ISO #456 foi construída a partir do commit `4d9aea2483600328119ef293720bff02be7d8ce5`; a diferença é documental e não altera o conteúdo da imagem.

- A validação do repositório e o CodeQL são executados separadamente do build da ISO.
- A publicação de pacotes próprios no APT assinado deve concluir antes da construção da ISO quando o commit altera esses pacotes.
- O build principal constrói uma ISO única com Calamares. O job de QEMU executa um único smoke test UEFI com Secure Boot; não existe uma matriz BIOS/UEFI nem um seletor `qemu_diagnostic=true` no workflow atual.
- O smoke test seleciona o kernel Debian amd64, confirma `SecureBoot enabled` dentro do convidado, aguarda o marcador XFCE pela serial e verifica conteúdo VGA no quadro, região central e painel.
- O helper de prontidão exige virtualização e `/dev/ttyS0`; em hardware físico ele não executa. A linha de boot de produção permanece `boot=live components`.
- O workflow [#456](https://github.com/BrasilLinuxOficial/BRASIL-LINUX/actions/runs/53008532028) concluiu build e smoke test com sucesso. Os detalhes e limites dessa execução estão registrados abaixo; os resultados dos antigos runs #236–#240 permanecem como histórico e não validam a arquitetura XFCE atual.

### Resultado da candidata XFCE — execução #456

- **Build:** [workflow #456](https://github.com/BrasilLinuxOficial/BRASIL-LINUX/actions/runs/53008532028), concluído com sucesso em 31/12/2026.
- **Commit-fonte da ISO:** `4d9aea2483600328119ef293720bff02be7d8ce5`; perfil `calamares`; `qemu_diagnostic=false`.
- **Artefato:** [brasil-linux-calamares-amd64-experimental](https://github.com/BrasilLinuxOficial/BRASIL-LINUX/actions/runs/53008532028/artifacts/18347244378), ID `18347244378`.
- **SHA-256 da ISO:** `d1a090a66b241833730bd772e3fd69a3ac23d7e0833512119ee726fda4c12f93`. O job QEMU verificou o arquivo contra `SHA256SUMS` e conferiu a proveniência antes de iniciar a VM. Essa verificação do CI não substitui a conferência local após o download.
- **Proveniência:** `run_id=53008532028`, `installer_profile=calamares`, `qemu_diagnostic=false`, `ref=refs/heads/main`.
- **Smoke test:** [artefato de diagnóstico QEMU](https://github.com/BrasilLinuxOficial/BRASIL-LINUX/actions/runs/53008532028/artifacts/18349570603), ID `18349570603`; resultado `uefi=XFCE_SESSION_REACHED_SERIAL_VISIBLE_VGA`.
- **Secure Boot e kernel:** o log serial contém `SecureBoot enabled`; o marcador final confirma o kernel `6.12.123+deb13-amd64`.
- **Sessão observada:** LightDM autenticou a sessão live; o diagnóstico registra XFCE, painel, Xfwm4, xfdesktop, Thunar e serviços PipeWire ativos. O log contém o aviso conhecido de LightDM sobre `utmpx`, mas confirma a sessão PAM e a sessão de usuário criada pelo systemd-logind; `systemctl --failed` retornou zero unidades. No Debian Trixie, `/run/utmp` não é criado pelo systemd devido à migração do mecanismo legado não seguro para Y2038; não foi introduzida nenhuma regra para recriá-lo. A interpretação está em [Solução de problemas](TROUBLESHOOTING.md#aviso-do-lightdm-sobre-utmpx), conforme a [documentação Debian](https://wiki.debian.org/pam_lastlog2%20and%20wtmpdb) e o [bug Debian #1125514](https://bugs.debian.org/1125514).
- **VGA:** captura de `1280×800`; 99,9948% dos pixels visíveis no quadro completo, 99,9919% na região central e 100% na região do painel, com 647 bins de cor e oito colunas ativas no painel. O verificador marcou `visible=true`.

**Classificação:** smoke test virtual UEFI Secure Boot **aprovado** para a ISO identificada pelo commit e SHA-256 acima. Isso não aprova boot físico, hardware específico, rede real, áudio físico, aceleração gráfica real, instalação Calamares, Secure Boot após instalar ou estabilidade prolongada.

Não reduzir os critérios de visibilidade VGA, não converter resultado inconclusivo em aprovação e não alterar o boot de produção apenas para fazer o QEMU passar.
## 3. Candidata histórica KDE — execução #240

A candidata Calamares normal já foi construída:
- Run: [#240](https://github.com/gustavoaraujodemelo2-hue/BRASIL-LINUX/actions/runs/51682691831).
- Commit: `53806b86e4ef3c1eed050026090586fe0776c15b`.
- Perfil: `calamares`; `qemu_diagnostic=false`.
- Artifact: [blackstar-linux-calamares-installer-prototype-amd64](https://github.com/gustavoaraujodemelo2-hue/BRASIL-LINUX/actions/runs/51682691831/artifacts/17808666729), ID `17808666729`.
- ISO SHA-256: `7445ccfcc9dfe921d21a2137da7068afa0cd30eb485b4e25b8c96418d48aec70`.

Nos três modos QEMU, os screenshots históricos mostram a área de trabalho KDE completa e os JSONs passam as métricas global e central. Esse teste antecede o smoke test atual, que foi reduzido a um único modo UEFI com Secure Boot e verifica um marcador XFCE. Os resultados antigos não aprovam a ISO atual.

Em 24/12/2026, o usuário confirmou que a candidata identificada como #240 iniciou normalmente no Lenovo ThinkPad T495 e no computador Machinist. Esse é um resultado de boot live reportado em hardware físico para a candidata identificada pelo run #240. O modo BIOS/UEFI/Secure Boot não foi informado e a conferência local do SHA-256 não foi confirmada. A instalação Calamares desta geração também não foi repetida.

**Próximos portões:** confirmar localmente o SHA-256 da ISO baixada e registrar o modo de firmware utilizado em cada computador, se conhecido. Para validar a instalação desta geração no hardware físico, usar um SSD/HDD separado, dedicado ao teste, com pelo menos 40 GiB e sem dados importantes. Não instalar no disco de uso diário do T495; sempre que possível, desconectá-lo temporariamente durante o teste. Uma VM QEMU/KVM com disco virtual descartável pode ser usada como pré-verificação opcional, mas não substitui a validação física planejada. A instalação anterior da #216 não aprova automaticamente a instalação da #240.

## 4. Congelamento de escopo

Até a primeira candidata identificada ser validada:

- Não adicionar recursos cosméticos ou aplicativos sem necessidade demonstrada.
- Não alterar `boot=live components`, GRUB, kernel, drivers, firmware, lista de pacotes ou configuração de inicialização.
- Não alterar a integração do Calamares sem bug reproduzível.
- Manter Debian Trixie, fontes APT oficiais, HTTPS e validação de assinaturas.
- Fazer mudanças por branch e PR, com diff pequeno, testes e revisão.
- Preservar a instalação funcional do T495; não usar o sistema instalado como ambiente de experimentação para correções não comprovadas.

## 5. Sequência mínima para uma ISO candidata

1. **Build identificado:** executar o build normal na `main`; guardar commit, ID do workflow, perfil, proveniência, manifesto de pacotes e `SHA256SUMS`. Não usar a variante `qemu_diagnostic=true` como candidata.
2. **Integridade:** baixar a ISO normal e conferir localmente o SHA-256 contra `SHA256SUMS`.
3. **Boot físico da candidata XFCE atual:** iniciar essa exata ISO no T495 e, quando acrescentar validação, na Machinist; registrar data, firmware/modo usado, commit e SHA-256. O boot da #240 era de uma geração KDE e não substitui esse teste.
4. **Teste da sessão Live:** confirmar LightDM e XFCE utilizáveis, menu/painel, rede, áudio/vídeo, USB e GNOME Software nos equipamentos em que esses itens forem relevantes. Registrar separadamente por máquina.
5. **Calamares (hardware físico):** validar a candidata em um SSD/HDD separado, dedicado ao teste, com pelo menos 40 GiB e sem dados importantes, preferencialmente começando por UEFI/GPT. Não instalar no disco de uso diário do T495; sempre que possível, desconectá-lo temporariamente durante o teste. Confirmar cuidadosamente o modelo/capacidade do disco de destino antes de aplicar o particionamento. Se houver dúvida, cancelar. Confirmar conclusão da instalação, primeiro boot, login XFCE via LightDM, rede, GNOME Software, APT sem fontes duplicadas/erros de assinatura e sincronização automática do horário. Uma VM QEMU/KVM sem acesso aos discos físicos do host pode ser usada como pré-verificação opcional, sem substituir a validação em hardware real. Depois de aprovar o ciclo UEFI básico, avaliar BIOS/Legacy e Secure Boot em testes separados, se fizerem parte do escopo. Não inferir Secure Boot pós-instalação a partir do boot da mídia live.
6. **Operações essenciais ainda não relatadas:** verificar reinicialização e desligamento. Fazer Bluetooth e suspensão/retomada somente como validações adicionais de compatibilidade, sem introduzir mudanças preventivas no sistema.
7. **Revisão final:** conferir licenças, avisos de terceiros, notas de versão, problemas conhecidos, proveniência, checksum e política de assinatura antes de qualquer publicação.

Cada resultado deve ser classificado como **aprovado**, **reprovado**, **inconclusivo** ou **não testado**. Não marcar como aprovado algo que só foi inferido.

## 6. Critério para promoção

A ISO continua **experimental** até que uma candidata com commit e SHA-256 próprios conclua os portões aplicáveis da política de estabilidade e tenha seus resultados registrados em `docs/VALIDATION-MATRIX.md`.

O boot físico da candidata #240 já foi associado ao run correspondente pelo relato do usuário e registrado nos dois computadores. Ainda faltam a confirmação local do SHA-256, a identificação do modo de firmware e os testes funcionais/instalação que forem exigidos para o escopo de release. Repetir somente o que for necessário; não transferir a aprovação de boot para recursos não testados.

Secure Boot físico, BIOS legado, Bluetooth, suspensão/retomada, recuperação e estabilidade prolongada não devem ser anunciados como suportados/aprovados sem testes correspondentes. A ausência desses testes não é, por si só, evidência de defeito; é uma limitação que deve ser declarada conforme o escopo da release.
