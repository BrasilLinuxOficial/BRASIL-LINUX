# BRASIL Linux

Distribuição Linux comunitária em desenvolvimento, com foco em desempenho mensurável, segurança, compatibilidade e manutenção sustentável.

> **Estado:** ISO experimental com uma única build principal, sempre incluindo Calamares. Ainda não é uma ISO de produção.
> **Base:** Debian 13 (Trixie), amd64. A atualização Stable mais recente é Debian 13.8 (21/11/2026); o build acompanha as suites Trixie para continuar recebendo correções, sem fixar o número da atualização pontual. A ISO de referência anterior foi instalada e considerada funcional pelo usuário em seu computador; a transição para XFCE exige nova validação física.

## Objetivos
- Construir uma ISO live x86-64 baseada inicialmente em Debian 13.
- Manter uma única base, uma única ISO com Calamares e perfis Universal e Performance.
- Oferecer XFCE como único ambiente gráfico no Live e no sistema instalado, com identidade visual original BRASIL Clássico e instalação offline.
- Automatizar builds, testes e publicação pelo GitHub Actions.
- Documentar otimizações com baseline, resultados e procedimento de reversão.
- Manter atualizações seguras e rastreáveis; automatizar somente correções Debian Security no sistema instalado e oferecer migração por APT assinado para instalações existentes, conforme a [política de atualizações](docs/UPDATE-POLICY.md).

## Estado real
- [x] ISO #24 aprovada no workflow [50822773262](https://github.com/gustavoaraujodemelo2-hue/BRASIL-LINUX/actions/runs/50822773262); o usuário confirmou instalação e funcionamento normal em hardware físico.
- [x] Em 24/12/2026, o usuário confirmou inicialização física da ISO no Lenovo ThinkPad T495 e em um computador Machinist. Os relatos ainda não estão associados a commit, artefato e SHA-256 específicos; não equivalem a uma certificação completa de compatibilidade.
- [x] APT do Debian Trixie, incluindo `trixie-security`, executado com HTTPS, validação TLS e verificação de assinaturas.
- [x] Na validação histórica da ISO #24: SHA-256, estrutura El Torito, SquashFS Debian 13 e manifesto de pacotes KDE/firmware verificados. Para novas ISOs, os testes funcionais além do boot serão executados no computador físico.
- [x] Boot BIOS, UEFI e Secure Boot testados na validação da ISO #24; isso não substitui novos testes físicos para cada ISO.
- [x] Conteúdo do repositório restaurado à árvore da ISO #24 na integração [PR #43](https://github.com/gustavoaraujodemelo2-hue/BRASIL-LINUX/pull/43).
- [x] Auditoria geral de hardware e auditoria MR9A incluídas na ISO live.
- [x] Construir a candidata XFCE #460 com Calamares no commit `eb641a995b7f8357e92653b26d6e4e9414c12631`; SHA-256 `1f0a1e4f664f1d394447cbe99318b63681fa845fcf9302e049b79ea05bc7814d`; build e smoke test QEMU UEFI Secure Boot aprovados.
- [ ] Validar fisicamente a candidata #460: boot e sessão XFCE no T495, periféricos e operações essenciais; a aprovação QEMU não substitui esses testes.
- [ ] Executar a instalação Calamares da candidata #460 em disco separado e validar primeiro boot e sistema instalado.
- [x] Instalação experimental pelo Calamares concluída no ThinkPad T495 com a ISO #216, com primeiro boot do sistema instalado e funcionamento básico de APT e sincronização de horário informados pelo usuário; recuperação e ampla compatibilidade do instalador continuam pendentes.
- [x] Candidata Calamares KDE #240 (geração histórica): commit `53806b86`; SHA-256 `7445ccfcc9dfe921d21a2137da7068afa0cd30eb485b4e25b8c96418d48aec70`. O usuário confirmou boot físico no T495 e na Machinist; esses relatos não validam a geração XFCE atual.
- [x] Decisão de produto em 26/12/2026: Calamares passa a estar sempre presente na única build principal; removidos os seletores que geravam ISOs alternativas sem instalador ou com diagnóstico.
- [ ] Drivers, suspensão/retomada e jogos validados de forma abrangente em hardware físico.
- [ ] Primeira release estável, após cumprir os portões da [política de estabilidade](docs/STABILITY-POLICY.md).

Criar um workflow ou arquivo não equivale a concluir a validação funcional. O T495 já tem validação física parcial reportada, mas a matriz de componentes ainda está incompleta; nenhum perfil específico nem processamento Dolby está certificado. Consulte [ROADMAP.md](ROADMAP.md), [docs/VALIDATION-MATRIX.md](docs/VALIDATION-MATRIX.md), [docs/RELEASE-STABILIZATION.md](docs/RELEASE-STABILIZATION.md) e os planos específicos do T495.

## Arquitetura
A arquitetura provisória e os critérios de decisão estão em [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) e [docs/decisions/0003-provisional-base-and-architecture.md](docs/decisions/0003-provisional-base-and-architecture.md).

## Ambiente gráfico
- **BRASIL Linux Clássico:** XFCE como ambiente único no Live e no sistema instalado, com painel inferior, menu BRASIL, tema GTK e decoração Xfwm4 originais. O Calamares instala offline a partir do SquashFS incluído na ISO.
- **Compatibilidade Windows:** clique duplo em arquivos `.exe` e `.msi`; se necessário, o sistema oferece instalar o Wine pelos repositórios oficiais do Debian em uma janela gráfica. Consulte [Compatibilidade com aplicativos do Windows](docs/WINDOWS-COMPATIBILITY.md) para limites e segurança.
- **Loja de aplicativos:** GNOME Software, com plugins Debian para APT, Flatpak e fwupd; funciona dentro da sessão XFCE sem instalar GNOME Shell ou uma segunda sessão gráfica.
- Veja [Ambiente gráfico](docs/DESKTOP-ENVIRONMENTS.md) para a arquitetura e os limites de validação.

## Perfis
- **Universal:** configuração genérica amd64, compatibilidade ampla e defaults conservadores.
- **Performance:** conjunto opcional de ajustes testados, reversíveis e documentados. Não é uma segunda distribuição independente.

## Hardware de referência
Intel Xeon E5-2640 v4, AMD Radeon RX 6600 8 GB e 16 GB DDR4. Esse hardware orienta benchmarks, mas não limita a compatibilidade da edição Universal.

## Estabilidade e releases
- [Política de estabilidade, atualizações e releases](docs/STABILITY-POLICY.md)
- [Kernel oficial Debian e atualizações](docs/KERNEL.md)
- [Repositório APT oficial e publicação](docs/APT-REPOSITORY.md)
- [Plano de estabilização e prontidão para release](docs/RELEASE-STABILIZATION.md)

## Documentação
- [Comparação de bases](docs/BASE-COMPARISON.md)
- [Aceleração e decodificação de vídeo por hardware](docs/VIDEO-ACCELERATION.md)
- [Checklists mestres](docs/CHECKLISTS.md)
- [Matriz de validação](docs/VALIDATION-MATRIX.md)
- [Relatar bugs e revisar relatórios de diagnóstico](docs/BUG-REPORTING.md)
- [Construção da ISO](docs/BUILDING-ISO.md)
- [Instalação offline do XFCE a partir da própria ISO](docs/XFCE-OFFLINE-INSTALL.md)
- [Construção (detalhes e critérios)](docs/BUILDING.md)
- [Segurança](docs/SECURITY.md)
- [Política para reporte privado de vulnerabilidades](SECURITY.md)
- [Auditoria de copyright e licenciamento](docs/COPYRIGHT-AND-LICENSE-AUDIT.md)
- [Otimização](docs/OPTIMIZATION.md)
- [Compatibilidade Lenovo ThinkPad T495](docs/THINKPAD-T495-COMPATIBILITY.md)
- [Áudio Dolby DAX3 do ThinkPad T495](docs/THINKPAD-T495-DOLBY-AUDIO.md)
- [Machinist MR9A PRO V1.2](docs/MR9A-PRO.md)
- [Roadmap](ROADMAP.md)

## Licença

O código e os materiais originais do BRASIL Linux controlados pelo projeto são licenciados sob **GNU GPL-3.0-or-later**; consulte [LICENSE](LICENSE) e [LICENSE-DECISION.md](LICENSE-DECISION.md).

Essa licença não substitui as licenças próprias do Debian, kernel, pacotes, firmware, drivers, fontes, temas, imagens ou outros componentes de terceiros incluídos na ISO. A distribuição é uma coleção de componentes com licenças distintas.
