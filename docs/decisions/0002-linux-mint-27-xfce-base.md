# Migração da base para Linux Mint 27 Xfce

## Decisão

A base-alvo do BRASIL-LINUX passa a ser Linux Mint 27 "Adrien", edição Xfce, arquitetura amd64. O Mint 27 é baseado no Ubuntu 26.04 LTS (Resolute) e tem suporte anunciado até abril de 2031.

A migração está isolada nesta branch. A branch Debian `main` permanece intacta. A ISO Mint foi construída com sucesso no GitHub Actions e o usuário confirmou instalação e funcionamento, incluindo os cinco testes pós-instalação acordados. A receita Xubuntu foi desativada nos workflows e está isolada em `build/ubuntu-26.04/` para auditoria final antes da remoção física.

## Modelo de integração escolhido

O caminho implementado deriva a ISO oficial Linux Mint 27 Xfce, verifica sua autenticidade antes de qualquer modificação e preserva o mecanismo Live/boot/instalador do Mint. O workflow de build concluiu com sucesso no run 53220111848; a ISO foi instalada pelo usuário e os cinco testes pós-instalação foram confirmados. Não reutilizar `livecd-rootfs`, seeds Xubuntu, Casper customizado ou Calamares como se fossem a cadeia oficial do Mint.

O Mint 27 substituiu o Ubiquity pelo Live Installer. A ISO derivada deve manter esse instalador e seus módulos/configurações até que uma alteração seja necessária e testada. Não instalar Calamares em paralelo.

## Fontes APT

A estrutura pretendida segue a separação oficial do Mint:

- Linux Mint: suite `adrien`, componentes `main upstream import backport`;
- Ubuntu: `resolute`, `resolute-updates`, `resolute-backports`, componentes `main restricted universe multiverse`;
- Ubuntu Security: `resolute-security`;
- BRASIL-LINUX: repositório próprio assinado, com suite independente (não reutilizar `trixie` nem publicar pacotes BRASIL dentro da suite Mint/Ubuntu).

As fontes e seus keyrings devem ser obtidos/confirmados a partir da ISO oficial Mint 27 Xfce. Não substituir a configuração oficial por uma cópia presumida. Não duplicar os arquivos .sources/.list que já existirem.

## Kernel e firmware

O Mint 27 documenta kernel Linux 7.0 e publica ISOs HWE conforme novas séries de kernel ficam disponíveis. O Mint 27 oferece gerenciamento de séries de kernel no System Administration. A política BRASIL deve preservar esse mecanismo, manter o metapacote oficial da série rastreada e não executar limpeza automática de kernel por scripts BRASIL.

Não manter a dependência Debian `linux-image-amd64`, nem assumir que `linux-generic` isoladamente reproduz todo o gerenciamento Mint. Confirmar o metapacote presente na ISO e a política do Mint antes de alterar `brasil-release`.

## Pacotes e desktop

A ISO oficial é a fonte de verdade para o conjunto de pacotes. `mint-meta-xfce`, `mint-meta-core`, Update Manager, Driver Manager, Welcome, Software Manager e demais ferramentas só devem ser adicionados se estiverem presentes na edição oficial ou forem necessários para reproduzir seu comportamento. Não instalar Cinnamon nem componentes de outros desktops.

Os pacotes BRASIL .deb continuam tecnicamente utilizáveis, mas precisam de auditoria individual de Depends/Pre-Depends, scripts maintainer, triggers, serviços, caminhos de configuração e pressupostos Ubuntu/Debian. Não publicar pacotes até que os testes de instalação em Mint 27 passem.

## Regras que permanecem

- Não incluir Snap nem snapd; verificar pacotes, serviços, sockets, integrações e cada camada da ISO.
- Manter Flatpak/Flathub como opção complementar.
- Manter o repositório APT oficial do Google Chrome, sem instalar Chrome por padrão.
- Manter Multiverse habilitado.
- Preservar identidade visual BRASIL-LINUX e suporte ao ThinkPad T495.
- Não modificar configurações de áudio nesta migração.
- Não fazer upgrade in-place de sistemas Debian/Ubuntu existentes.
- Não apagar a branch `main` nem abrir PRs de migração sem pedido explícito.

## Auditoria e desativação da cadeia Xubuntu anterior

Os workflows de build, inspeção e validação Xubuntu foram removidos da pasta ativa `.github/workflows/`. Foram substituídos pelos workflows Mint. O diretório `build/ubuntu-26.04/` está marcado como legado e não deve ser executado nem reutilizado sem revisão. Seu conteúdo não foi apagado em bloco para preservar evidências e permitir recuperar componentes genéricos após análise. A unidade `brasil-kernel-transition-cleanup.service` foi removida desta branch porque não é instalada pelo empacotador atual e conflita com a política Mint de gerenciamento de kernel; a limpeza do symlink legado permanece no `postinst` para upgrades. O script e o teste de migração de kernel Debian foram removidos desta branch Mint: eram acoplados à unidade Debian já retirada, não eram empacotados pelo construtor atual e não eram executados pelos workflows Mint. O histórico Debian permanece na branch `main`, que não foi alterada.

## Auditoria do estado anterior

A branch Ubuntu contém uma cadeia específica Xubuntu/Canonical:

- `build/ubuntu-26.04/build-xubuntu.sh` define `PROJECT=xubuntu`, `SUBPROJECT=live` e `SUITE=resolute`, chama `livecd-rootfs` e transforma seeds Xubuntu;
- manifests próprios instalam XFCE genérico e Calamares;
- testes/auditorias são orientados às camadas Casper e às seeds Xubuntu;
- o pacote `brasil-release` declara `linux-generic`, mas os testes ainda esperam Debian `linux-image-amd64` e identidade Debian;
- `configure-security-auto-updates.sh`, `build-apt-repository.sh`, `postrm` e testes relacionados ainda contêm política/origens `Debian Security` e suite `trixie`.

Esses componentes não devem ser renomeados em massa. A receita Mint será criada em diretório separado e só herdará scripts após revisão.

## Plano de execução

1. Capturar e verificar a ISO oficial Mint 27 Xfce e os arquivos SHA256/GPG publicados na página oficial.
2. Inspecionar ISO: boot BIOS/UEFI/Secure Boot, filesystem(s) SquashFS, initrd, kernel, fontes APT, keyrings, pacotes instalados, Live Installer, scripts de sessão e política de kernel.
3. Criar uma receita reprodutível que derive da ISO oficial, preserve o instalador Mint e aplique somente overlays BRASIL declarados.
4. Configurar repositório BRASIL assinado e política de segurança compatível com origens Mint/Ubuntu; preservar arquivos administrados pelo usuário.
5. Migrar os pacotes BRASIL um a um e validar dependências no arquivo Mint/Ubuntu.
6. Auditar ausência de Snap em cada filesystem e no sistema instalado.
7. Gerar ISO candidata e testar instalação/boot em VM UEFI com Secure Boot e BIOS legado; testar rede, vídeo, áudio sem alterar presets, Bluetooth, suspensão, idioma pt-BR, Chrome APT, Flatpak e atualizações.
8. A receita Xubuntu/Ubuntu já está desativada nos workflows. Fazer a remoção física somente após auditoria de referências e testes históricos; a branch Debian `main` continua separada.

## Critérios de aceite

- A imagem-base foi verificada criptograficamente usando os arquivos oficiais do Mint.
- A ISO final mantém boot e Live Installer do Mint, sem Calamares paralelo.
- `/etc/os-release` identifica BRASIL-LINUX e registra Linux Mint 27 / Ubuntu Resolute como base upstream de forma compatível.
- APT aponta para Mint `adrien`, Ubuntu `resolute*` e repositório BRASIL assinado; sem suites `trixie` ou fontes Debian.
- Metapacotes e política de kernel Mint permanecem íntegros.
- Não existe Snap instalado nem integração residual Snap em nenhuma camada.
- Todos os pacotes BRASIL têm dependências resolvíveis e testes de instalação/remoção aprovados.
- A instalação e o primeiro boot foram confirmados pelo usuário em hardware real; os cinco testes pós-instalação também foram confirmados. Testes adicionais de matriz BIOS/UEFI e hardware podem ampliar a cobertura, mas não bloqueiam o reconhecimento da ISO já instalada.

## Fontes oficiais

- Linux Mint 27 Xfce: https://www.linuxmint.com/edition.php?id=330
- Linux Mint 27, novidades e política de kernel: https://www.linuxmint.com/rel_adrien_whatsnew.php
- Todas as versões e bases suportadas: https://www.linuxmint.com/download_all.php
- Anúncio oficial: https://blog.linuxmint.com/?p=5131
