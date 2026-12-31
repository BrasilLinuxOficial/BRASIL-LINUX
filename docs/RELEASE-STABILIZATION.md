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

Esta revisão documental parte da `main` no commit `9288d6a01dd37dd5ad6294bdf86084cbc52fea2c`. A última candidata XFCE com build e smoke test UEFI Secure Boot aprovados continua sendo a #460. Um build posterior, run #463, está em andamento a partir do commit acima e ainda não dispõe de artefato ou resultado QEMU; portanto, não substitui a candidata aprovada até concluir os dois portões.

- A validação do repositório e o CodeQL são executados separadamente do build da ISO.
- A publicação de pacotes próprios no APT assinado deve concluir antes da construção da ISO quando o commit altera esses pacotes.
- O build principal constrói uma ISO única com Calamares. O job QEMU executa um único smoke test UEFI com Secure Boot; não existe uma matriz BIOS/UEFI nem um seletor `qemu_diagnostic=true` no workflow atual.
- O smoke test seleciona o kernel Debian amd64, confirma `SecureBoot enabled` dentro do convidado, aguarda o marcador XFCE pela serial e verifica conteúdo VGA no quadro, região central e painel.
- O helper de prontidão exige virtualização e `/dev/ttyS0`; em hardware físico ele não executa. A linha de boot de produção permanece `boot=live components`.
- Os quatro checks obrigatórios da ruleset `main` foram aprovados na PR #253; o build da candidata #460 também concluiu com sucesso.

### Resultado da candidata XFCE — execução #460

- **Build:** [workflow #460](https://github.com/BrasilLinuxOficial/BRASIL-LINUX/actions/runs/53016424363), concluído com sucesso em 31/12/2026.
- **Commit-fonte da ISO:** `eb641a995b7f8357e92653b26d6e4e9414c12631`; perfil `calamares`; `qemu_diagnostic=false`.
- **Artefato:** [brasil-linux-calamares-amd64-experimental](https://github.com/BrasilLinuxOficial/BRASIL-LINUX/actions/runs/53016424363/artifacts/18350823730), ID `18350823730`.
- **SHA-256 da ISO:** `1f0a1e4f664f1d394447cbe99318b63681fa845fcf9302e049b79ea05bc7814d`. O job QEMU conferiu `SHA256SUMS` e a proveniência antes de iniciar a VM. Essa verificação do CI não substitui a conferência local após o download.
- **Proveniência:** `run_id=53016424363`, `installer_profile=calamares`, `qemu_diagnostic=false`, `ref=refs/heads/main`.
- **Pacote BRASIL:** `brasil-xfce-branding 1.0.48` foi instalado no Live e confirmado como candidato `1.0.48` do repositório APT BRASIL assinado.
- **Smoke test:** [artefato de diagnóstico QEMU](https://github.com/BrasilLinuxOficial/BRASIL-LINUX/actions/runs/53016424363/artifacts/18350504608), ID `18350504608`; resultado `uefi=XFCE_SESSION_REACHED_SERIAL_VISIBLE_VGA`.
- **Secure Boot, kernel e sessão:** o smoke test confirmou Secure Boot ativo dentro do convidado, marcador de prontidão XFCE com kernel Debian amd64 e conteúdo VGA visível. A captura VGA tornou-se legível na segunda tentativa de captura; o job terminou com sucesso.

**Classificação:** build, integridade do artefato no CI, proveniência e smoke test virtual UEFI Secure Boot **aprovados** para a ISO identificada pelo commit e SHA-256 acima. Isso não aprova boot físico, hardware específico, rede real, áudio físico, aceleração gráfica real, instalação Calamares em hardware, Secure Boot após instalar ou estabilidade prolongada.

O digest do artefato compactado do GitHub Actions é diferente do SHA-256 da ISO. Para a imagem, use exclusivamente o SHA-256 registrado acima e no `SHA256SUMS`.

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

Até a candidata XFCE #460 ser validada fisicamente:

- Não adicionar recursos cosméticos ou aplicativos sem necessidade demonstrada.
- Não alterar `boot=live components`, GRUB, kernel, drivers, firmware, lista de pacotes ou configuração de inicialização.
- Não alterar a integração do Calamares sem bug reproduzível.
- Manter Debian Trixie, fontes APT oficiais, HTTPS e validação de assinaturas.
- Fazer mudanças por branch e PR, com diff pequeno, testes e revisão.
- Preservar a instalação funcional do T495; não usar o sistema instalado como ambiente de experimentação para correções não comprovadas.

## 5. Sequência mínima para uma ISO candidata

1. **Build identificado:** executar o build normal na `main`; guardar commit, ID do workflow, perfil, proveniência, manifesto de pacotes e `SHA256SUMS`. Não usar a variante `qemu_diagnostic=true` como candidata.
2. **Integridade:** baixar a ISO normal e conferir localmente o SHA-256 contra `SHA256SUMS`.
3. **Boot físico da candidata XFCE atual:** iniciar essa exata ISO no T495 e, quando acrescentar validação, na Machinist; registrar data, firmware/modo usado, commit e SHA-256. A #460 tem smoke test QEMU aprovado, mas seu boot físico ainda precisa ser registrado; o boot da #240 era de uma geração KDE e não substitui esse teste.
4. **Teste da sessão Live:** confirmar LightDM e XFCE utilizáveis, menu/painel, rede, áudio/vídeo, USB e GNOME Software nos equipamentos em que esses itens forem relevantes. Registrar separadamente por máquina.
5. **Calamares (hardware físico):** validar a candidata em um SSD/HDD separado, dedicado ao teste, com pelo menos 40 GiB e sem dados importantes, preferencialmente começando por UEFI/GPT. Não instalar no disco de uso diário do T495; sempre que possível, desconectá-lo temporariamente durante o teste. Confirmar cuidadosamente o modelo/capacidade do disco de destino antes de aplicar o particionamento. Se houver dúvida, cancelar. Confirmar conclusão da instalação, primeiro boot, login XFCE via LightDM, rede, GNOME Software, APT sem fontes duplicadas/erros de assinatura e sincronização automática do horário. Uma VM QEMU/KVM sem acesso aos discos físicos do host pode ser usada como pré-verificação opcional, sem substituir a validação em hardware real. Depois de aprovar o ciclo UEFI básico, avaliar BIOS/Legacy e Secure Boot em testes separados, se fizerem parte do escopo. Não inferir Secure Boot pós-instalação a partir do boot da mídia live.
6. **Operações essenciais ainda não relatadas:** verificar reinicialização e desligamento. Fazer Bluetooth e suspensão/retomada somente como validações adicionais de compatibilidade, sem introduzir mudanças preventivas no sistema.
7. **Revisão final:** conferir licenças, avisos de terceiros, notas de versão, problemas conhecidos, proveniência, checksum e política de assinatura antes de qualquer publicação.

Cada resultado deve ser classificado como **aprovado**, **reprovado**, **inconclusivo** ou **não testado**. Não marcar como aprovado algo que só foi inferido.

## 6. Critério para promoção

A ISO continua **experimental** até que uma candidata com commit e SHA-256 próprios conclua os portões aplicáveis da política de estabilidade e tenha seus resultados registrados em `docs/VALIDATION-MATRIX.md`.

A candidata XFCE #460 tem commit, SHA-256, build e smoke test QEMU UEFI Secure Boot registrados. Ainda faltam o boot físico dessa exata ISO, a validação funcional da sessão Live e a instalação Calamares em hardware de teste separado, com conferência do sistema instalado. Os boots físicos da #240 pertencem à geração KDE anterior e não podem ser transferidos à #460. Repetir somente os testes necessários; não transferir a aprovação de boot virtual para recursos não testados.

Secure Boot físico, BIOS legado, Bluetooth, suspensão/retomada, recuperação e estabilidade prolongada não devem ser anunciados como suportados/aprovados sem testes correspondentes. A ausência desses testes não é, por si só, evidência de defeito; é uma limitação que deve ser declarada conforme o escopo da release.
