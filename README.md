# BRASIL-LINUX 27 Xfce

Distribuição comunitária baseada exclusivamente no **Linux Mint 27 Xfce (Adrien)**, com **Ubuntu 26.04 LTS (Resolute)** como base upstream. A edição amd64 preserva o boot, a sessão Live e o instalador oficial do Linux Mint, acrescentando a identidade e os componentes BRASIL-LINUX.

> **Estado:** ISO candidata construída e testada pelo usuário em equipamento real, sem problemas relatados. A Beta pública ainda não foi publicada.

## Base e experiência

- Linux Mint 27 Xfce; Ubuntu 26.04 LTS como base do Mint.
- Instalador Live do Linux Mint; não utiliza Calamares nem uma receita Xubuntu separada.
- APT/DEB e repositórios oficiais Mint/Ubuntu, incluindo Multiverse.
- Flatpak e Flathub disponíveis.
- Snap/snapd não fazem parte da distribuição.
- Repositório APT oficial do Google Chrome configurado; Chrome é opcional.
- Identidade visual BRASIL-LINUX integrada ao Xfce, preservando componentes essenciais do Mint.
- Gerenciamento de kernel, drivers e atualizações de sistema permanece com as ferramentas Mint/Ubuntu.

## Estado de validação

- [x] ISO oficial Linux Mint 27 Xfce autenticada antes da remasterização.
- [x] ISO BRASIL-LINUX derivada construída com sucesso no GitHub Actions.
- [x] Validação automatizada da compatibilidade dos pacotes BRASIL no rootfs Mint.
- [x] Usuário confirmou instalação e funcionamento em equipamento real, sem problemas relatados.
- [x] Cinco verificações pós-instalação foram confirmadas: pacotes BRASIL, atualizações APT/Mint, ausência de Snap e funcionamento de Flatpak, repositório Chrome e verificações básicas de serviços/kernel/drivers.
- [ ] Concluir auditoria de compatibilidade, segurança, licenças e marcas.
- [ ] Preparar e revisar a Beta pública com identificação de build e SHA-256 verificados.

A confirmação em um equipamento real não representa certificação de compatibilidade universal. Consulte [ROADMAP.md](ROADMAP.md), [docs/VALIDATION-MATRIX.md](docs/VALIDATION-MATRIX.md) e [docs/RELEASE-STABILIZATION.md](docs/RELEASE-STABILIZATION.md).

## Construção

A cadeia oficial de build está em `build/mint-27/`. O workflow `.github/workflows/build-mint-27-iso.yml` autentica/reutiliza a ISO oficial e aplica os overlays BRASIL. Os workflows de validação e teste usam a mesma base Mint.

Consulte [build/mint-27/README.md](build/mint-27/README.md) para o processo técnico. Não execute receitas antigas de Debian, Xubuntu, live-build ou Calamares.

## Hardware e documentação

A edição é amd64 genérica. O ThinkPad T495 e outros equipamentos são usados na matriz de compatibilidade, sem tornar a ISO dependente de um modelo específico. O suporte de áudio permanece fora do escopo das alterações desta migração.

- [Política de atualizações](docs/UPDATE-POLICY.md)
- [Política de kernel](docs/KERNEL.md)
- [Repositório APT BRASIL](docs/APT-REPOSITORY.md)
- [Matriz de validação](docs/VALIDATION-MATRIX.md)
- [Relatar problemas](docs/BUG-REPORTING.md)
- [Segurança](docs/SECURITY.md)
- [Auditoria de licenças e marcas](docs/COPYRIGHT-AND-LICENSE-AUDIT.md)
- [Compatibilidade ThinkPad T495](docs/THINKPAD-T495-COMPATIBILITY.md)
- [Roadmap](ROADMAP.md)

## Licença

O código e os materiais originais controlados pelo projeto são licenciados sob GNU GPL-3.0-or-later. Componentes de terceiros mantêm suas próprias licenças.
