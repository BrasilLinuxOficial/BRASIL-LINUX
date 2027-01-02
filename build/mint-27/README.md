# BRASIL-LINUX sobre Linux Mint 27 Xfce

Área ativa da distribuição BRASIL-LINUX baseada em Linux Mint 27 "Adrien" Xfce (amd64), Ubuntu 26.04 Resolute. A ISO oficial é autenticada antes da remasterização; boot, Casper e Live Installer do Mint são preservados.

## Estado validado

- A ISO oficial Mint 27 Xfce é verificada por assinatura GPG e SHA-256. O GitHub Actions reutiliza a ISO em cache e baixa/verifica os arquivos pequenos de checksum e assinatura em cada execução.
- O workflow **Build BRASIL-LINUX Mint 27 Xfce ISO** concluiu com sucesso no run [53220111848](https://github.com/BrasilLinuxOficial/BRASIL-LINUX/actions/runs/53220111848), commit `0f8b5b78902e54b4352220d5a8ec9810dcfa2333`. O artefato publicado chama-se `brasil-linux-mint-27-xfce-amd64`.
- A validação de compatibilidade de pacotes e a verificação/inventário da ISO-base também passaram no run associado ao commit `7591ecf04673f093fde52b1680f64b43973b8bd7`.
- O usuário confirmou instalação e funcionamento da ISO gerada e confirmou os cinco pontos de validação pós-instalação: pacotes BRASIL instalados, atualizações APT/Mint, ausência de Snap e funcionamento de Flatpak, repositório Chrome e verificações básicas de serviços/kernel/drivers.
- O rootfs Mint real foi usado para instalar os pacotes BRASIL com recomendações APT padrão; resolução de dependências e simulação de autoremove passaram.
- A política de segurança foi validada no rootfs Mint: somente Ubuntu Security/ESM Resolute, sem reinicialização automática e com execução limitada à alimentação AC.
- O repositório Google Chrome usa keyring dedicado; o APT encontra candidato, mas Chrome não é instalado por padrão.
- O painel/menu BRASIL preserva os componentes Mint e usa `thunar.desktop`; não instala GNOME Software nem greeter alternativo.
- A base mantém Flatpak/Flathub, Multiverse e pinning anti-Snap. `libsnapd-glib-2-1` é biblioteca DEB da base e não deve ser removida como se fosse o daemon Snap.

## Arquitetura e contrato do instalador

A ISO contém um único `/casper/filesystem.squashfs`, `/casper/vmlinuz` e `/casper/initrd.lz`. O boot híbrido original (BIOS/ISOLINUX e UEFI/GRUB) é mantido por remasterização da ISO original com xorriso e replay dos metadados de boot. UUIDs Casper/Live são preservados.

O Live Installer Mint monta o SquashFS, copia o rootfs para o destino, processa `filesystem.manifest-remove`, executa `mint-adjust.py` e chama `apt-get autoremove`. Por isso, a receita atualiza `filesystem.manifest` e `filesystem.size`, não coloca pacotes BRASIL no manifesto de remoção e marca os pacotes BRASIL como manuais. O `ID_LIKE` mantém `ubuntu` para compatibilidade com o reconhecimento do instalador.

A ISO oficial já contém `live-installer`, `casper`, `mint-meta-core`, `mint-meta-xfce`, `mintinstall`, `mintupdate` e `slick-greeter`. Não adicionar cópias desses componentes nem instalar Calamares em paralelo.

## Regras de compatibilidade

- Manter identidade BRASIL-LINUX e metadados upstream Mint/Ubuntu sem falsificar `ID=linuxmint`.
- Preservar o gerenciamento de kernel do Mint; não incluir migrador Debian nem limpeza automática de kernels BRASIL.
- Não incluir Snap/snapd; manter Flatpak/Flathub.
- Manter Multiverse e repositório APT oficial do Google Chrome, sem instalar Chrome por padrão.
- Não misturar pacotes Debian na imagem Mint/Ubuntu.
- Não modificar presets/configurações de áudio nesta migração.
- Não adicionar componentes KDE/Cinnamon à edição Xfce.
- Não alterar a branch Debian `main`.

Consulte `docs/audits/mint-27-package-compatibility.md` para a auditoria de pacotes.

## Legado Xubuntu/Debian

A receita `build/ubuntu-26.04/` está fora da cadeia ativa. Os workflows antigos de build/inspeção/validação Xubuntu foram retirados de `.github/workflows/`; nenhum workflow ativo deve chamar `build-xubuntu.sh`, live-build/livecd-rootfs, seeds Xubuntu, Calamares ou hooks Snap dessa pasta.

A árvore `build/ubuntu-26.04/` permanece arquivada para rastreabilidade; não foi removida em bloco porque seus scripts e testes ainda precisam de análise individual. A unidade `build/brasil-release/brasil-kernel-transition-cleanup.service` foi removida desta branch: o empacotador atual não a instala, a receita Mint proíbe sua presença e o gerenciamento de kernel pertence ao Mint. O `postinst` conserva somente a limpeza idempotente do antigo link de ativação em instalações atualizadas. O script de migração de kernel Debian e seu teste específico foram removidos desta branch Mint após confirmar que não são usados pelo empacotador nem pelos workflows Mint; o histórico Debian permanece na branch `main`.

## Workflows ativos

- `.github/workflows/verify-mint-27-base.yml`: autentica e inventaria a ISO oficial.
- `.github/workflows/validate-mint-27.yml`: valida sintaxe, política APT e pacotes BRASIL.
- `.github/workflows/test-mint-rootfs.yml`: testa instalação dos pacotes no rootfs oficial Mint.
- `.github/workflows/build-mint-27-iso.yml`: gera a ISO BRASIL-LINUX a partir da base autenticada.

## Próxima auditoria

A instalação em hardware e os cinco testes pós-instalação foram confirmados pelo usuário. A próxima etapa não é repetir esses testes: é auditar referências residuais e separar claramente componentes compartilhados, componentes exclusivamente Debian e arquivos Xubuntu sem consumidores. Remover apenas o legado sem referências ativas, mantendo testes históricos úteis e sem tocar na branch `main`.
