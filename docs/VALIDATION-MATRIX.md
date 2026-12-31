# Matriz de validação

## Arquitetura que está sendo validada

A arquitetura atual é **BRASIL Linux Clássico**, baseada em Debian 13 Trixie amd64, com XFCE como único desktop, LightDM, GNOME Software com plugins Debian e Calamares como instalador único. A instalação é offline, extraindo o SquashFS que acompanha a ISO. Os registros KDE/Plasma de gerações anteriores são históricos.

Build, QEMU, teste físico e instalação são evidências independentes. Uma aprovação antiga não deve ser transferida automaticamente para uma nova ISO ou para uma mudança de desktop.

## Proteção da branch main

O ruleset `main` está ativo e se aplica a `refs/heads/main`. A política exige que os checks abaixo passem antes da integração, sem aceitar status antigo da base:

- `validate`
- `validate-calamares-apt-debian`
- `Analyze (actions)`
- `Analyze (python)`

A regra também bloqueia exclusão e force-push da branch, permite somente merge por squash e exige a resolução das conversas de revisão. Não exige uma quantidade mínima de aprovações. As verificações de segurança e qualidade configuradas exigem CodeQL sem alertas de severidade `error` e limite de cobertura de código de 100%.

## Matriz atual

| Área | Método | Evidência exigida | Estado/critério |
|---|---|---|---|
| Validate repository | GitHub Actions em PR e push | Resultado do workflow e logs | Automático; a revisão do commit atual deve passar |
| CodeQL | CodeQL Python e Actions | Resultado de análise | Automático |
| Build ISO | Workflow principal, Debian Trixie | ISO, logs, ID do workflow e commit | Obrigatório para cada candidata |
| APT durante o build | HTTPS, TLS, assinaturas e trixie-security | Logs do build e fontes APT | Portão obrigatório |
| Repositório APT BRASIL | Metadados InRelease e Release.gpg | Verificação GPG e índice Packages | Publicação assinada; verificar após alterações em pacotes |
| Proveniência | Manifesto, ferramentas, fontes e revisão de origem | provenance/source-revision.txt e arquivos de proveniência | Gerada no build |
| SHA-256 | Verificação após download | Comparação local com SHA256SUMS | Manual, obrigatória antes de gravar a ISO |
| Boot UEFI Secure Boot | Um único smoke test QEMU com OVMF, SMM e pflash protegido | Kernel Debian amd64, SecureBoot enabled, marcador XFCE e VGA visível | **Aprovado na candidata #460** (run 53016424363; SHA-256 `1f0a1e4f664f1d394447cbe99318b63681fa845fcf9302e049b79ea05bc7814d`); não representa BIOS ou firmware físico |
| Boot BIOS/Legacy | Hardware que ofereça esse modo | Registro do equipamento e firmware | Não é testado pelo smoke test QEMU atual |
| Boot físico XFCE | Pendrive no ThinkPad T495 e, quando útil, Machinist | ISO/commit/hash e relato por equipamento | Pendente para a arquitetura XFCE atual |
| Sessão XFCE/LightDM | Uso da sessão Live | Login, painel, menu, janelas e estabilidade | Manual |
| Rede | Ethernet e Wi-Fi | Resultado por equipamento e logs quando necessário | Manual |
| Armazenamento e USB | Detectar, montar, ler e gravar em mídia de teste | Resultado físico | Manual |
| GPU e vídeo | Driver, firmware, OpenGL/Vulkan e aceleração de vídeo | Relatórios e testes por GPU | Manual |
| Áudio | Saída, microfone e PipeWire | Resultado físico | Manual |
| GNOME Software | APT, Flatpak/Flathub e fwupd compatível | Abrir loja, pesquisar e executar operações de teste seguras | Manual |
| Reinicialização/desligamento | Sessão Live e sistema instalado | Resultado por equipamento | Manual |
| Suspensão/retomada | Hardware físico | Logs e resultado após retomada | Manual |
| Instalação Calamares XFCE | Disco dedicado de teste, UEFI/GPT | Conclusão, primeiro boot e logs | Pendente para a ISO XFCE atual |
| APT após instalação | Sistema instalado | apt update, fontes Deb822 e ausência de duplicidade/erro de assinatura | Manual |
| Atualizações automáticas | Sistema instalado em AC | Simulação de unattended-upgrades e revisão das origens elegíveis | Manual |
| AppArmor | Pacote oficial Debian Trixie e `apparmor.service` habilitado em `sysinit.target`; a unidade preserva as condições de exclusão da sessão Live; build rejeita `apparmor-profiles` e `apparmor-profiles-extra` instalados | Simulação APT, inspeção do unit instalado, teste de habilitação offline e consulta ao banco dpkg no snapshot final | Testes automatizados de pacote/unidade e exclusão de perfis experimentais; confirmar execução e estado do LSM na instalação física |
| NTP | Sistema instalado conectado à rede | timedatectl e timedatectl timesync-status | Manual |
| Secure Boot instalado | Sistema instalado, não apenas Live | Estado do firmware e cadeia de boot Debian | Manual |
| Recuperação | Instalação de teste | Procedimento e logs reproduzíveis | Manual |

## Teste QEMU atual

O workflow executa somente um smoke test UEFI com Secure Boot. O teste seleciona a entrada do kernel Debian amd64 depois de confirmar visualmente o menu, verifica SecureBoot enabled dentro do convidado e exige o marcador BLACKSTAR_QEMU_XFCE_SESSION_READY com kernel terminado em -amd64.

O verificador VGA exige conteúdo visível no quadro inteiro, na região central e no painel; um painel isolado em desktop preto não é suficiente. O helper de prontidão é inerte em hardware físico: exige virtualização e /dev/ttyS0. A linha de boot normal continua boot=live components. O resultado QEMU não comprova instalação, rede real, GPU física, áudio, suspensão ou compatibilidade universal.

## Build mais recente em andamento — run #463

O [workflow #463](https://github.com/BrasilLinuxOficial/BRASIL-LINUX/actions/runs/53030547498) foi iniciado na `main` pelo commit `9288d6a01dd37dd5ad6294bdf86084cbc52fea2c`. Na última consulta, o job `build` estava em `in_progress` na etapa de diagnóstico de rede e bootstrap Debian Trixie. Ainda não havia ISO, checksum ou resultado QEMU publicado. Até o build e o smoke test terminarem com sucesso, esta execução não substitui a última candidata aprovada abaixo.

## Última candidata XFCE com smoke test aprovado — #460 — 31/12/2026

A execução [#460](https://github.com/BrasilLinuxOficial/BRASIL-LINUX/actions/runs/53016424363) construiu a ISO principal com Calamares no commit `eb641a995b7f8357e92653b26d6e4e9414c12631`.

- Artefato da ISO: `brasil-linux-calamares-amd64-experimental`, ID `18350823730` (aproximadamente 1,9 GB).
- SHA-256 da ISO, registrado no `SHA256SUMS` e verificado novamente antes do QEMU: `1f0a1e4f664f1d394447cbe99318b63681fa845fcf9302e049b79ea05bc7814d`.
- O pacote `brasil-xfce-branding 1.0.48` foi instalado no Live e conferido como candidato `1.0.48` do repositório APT BRASIL assinado.
- O único smoke test QEMU UEFI terminou com sucesso: Secure Boot ativo dentro da VM, kernel Debian amd64, marcador de prontidão XFCE e conteúdo VGA visível. Logs e capturas: artefato `brasil-linux-iso-boot-test`, ID `18350504608`.

O digest `sha256:fdb8fb155f35edf88c74c813ca2952fe380cf6f70efbcb851b580d4f4a58cc25` é o digest do artefato compactado do GitHub, não o SHA-256 da ISO. O checksum da imagem é o valor acima.

**Limite:** essa evidência aprova a construção e o smoke test virtual da candidata #460. Não comprova boot em computador físico, instalação Calamares em hardware, periféricos, rede real, áudio, GPU ou suspensão/retomada. Esses itens continuam pendentes para esta ISO.

## Evidências anteriores — não transferíveis à arquitetura XFCE

### Calamares KDE #216 — 23/12/2026

A execução [#216](https://github.com/gustavoaraujodemelo2-hue/BRASIL-LINUX/actions/runs/51362310650) construiu um protótipo KDE no commit 0f44d7d1cae90d1c3e0e01f0e3d7b842a728de7c; SHA-256 da ISO 729a3d852e6dfc566d1313ede42a90e361b3831374fedd8418bedb96047d6648. O usuário relatou boot físico e instalação pelo Calamares no ThinkPad T495. A captura compartilhada mostra KDE Plasma 6.3.6/Wayland. Esse resultado é histórico e não valida a sessão XFCE atual.

### ISO base #217 — 23/12/2026

A execução [#217](https://github.com/gustavoaraujodemelo2-hue/BRASIL-LINUX/actions/runs/51385036817) produziu uma imagem sem o instalador. O QEMU não confirmou marcador de prontidão. As capturas e logs não permitem classificar todos os modos como falha conclusiva do Linux. Essa imagem não corresponde à ISO principal atual com Calamares.

### Calamares KDE #240 — 24/12/2026

A execução [#240](https://github.com/gustavoaraujodemelo2-hue/BRASIL-LINUX/actions/runs/51682691831) gerou a ISO no commit 53806b86e4ef3c1eed050026090586fe0776c15b, SHA-256 7445ccfcc9dfe921d21a2137da7068afa0cd30eb485b4e25b8c96418d48aec70. O usuário confirmou boot físico nos computadores ThinkPad T495 e Machinist. Não foi informado hash conferido localmente, modo de firmware nem instalação dessa geração. O desktop era KDE, portanto o resultado de boot não aprova o desktop XFCE atual.

## Procedimento físico da candidata XFCE

1. Baixar a ISO brasil-linux-calamares-amd64-experimental e o arquivo SHA256SUMS da mesma execução.
2. Confirmar localmente o SHA-256 antes de gravar.
3. Registrar commit, workflow, hash e modo de firmware.
4. Inicializar no T495 e registrar sessão LightDM/XFCE; repetir em outro computador somente quando acrescentar evidência.
5. Testar rede, armazenamento/USB, áudio, vídeo, GNOME Software, reinicialização e desligamento.
6. Instalar Calamares somente em disco dedicado ao teste, de pelo menos 40 GiB, sem dados importantes; não selecionar o disco de uso diário.
7. No sistema instalado, conferir XFCE, APT, fontes Deb822, sincronização de horário, atualizações de segurança, Secure Boot e recuperação.

### Limites de hardware já relatados

O usuário confirmou boot físico da candidata KDE #240 no T495 e na Machinist, e instalação/primeiro boot de um protótipo anterior no T495. Também relatou funcionamento básico de APT, sincronização de horário, rede cabeada, áudio, vídeo e USB nas gerações testadas. Esses relatos não equivalem à validação da ISO XFCE atual e não certificam recursos não testados, como suspensão, Bluetooth, todas as interfaces ou recuperação.

## Regra de aprovação

Classificar cada item como aprovado, reprovado, inconclusivo ou não testado. Não inferir aprovação por presença de pacote, por teste em VM ou pelo resultado de outra ISO. Só promover uma candidata após associar todos os resultados ao seu commit e SHA-256.
