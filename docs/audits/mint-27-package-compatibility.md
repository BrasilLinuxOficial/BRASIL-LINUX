# Auditoria de compatibilidade BRASIL-LINUX / Linux Mint 27 Xfce

Data: 2027-01-01  
Branch: `migration/ubuntu-26.04-lts`  
Alvo: Linux Mint 27 Xfce (Adrien) / Ubuntu 26.04 Resolute amd64

## Estado

A ISO oficial Mint 27 Xfce passou pela verificação criptográfica e pelo inventário estrutural automatizado. Isso valida a imagem de origem, não uma ISO BRASIL. Ainda não há derivação, instalação em rootfs Mint real nem validação em hardware.

## Correções aplicadas nesta branch

- O pacote `brasil-release` não deve impor `linux-generic` nem qualquer kernel Debian/Ubuntu específico. O gerenciamento de kernel fica sob controle do Mint.
- O construtor compartilhado desta branch não empacota `brasil-kernel-migrate` nem `brasil-kernel-transition-cleanup.service`; o código histórico continua preservado para a linha Debian.
- A identidade mantém `ID=brasil`, registra Linux Mint como upstream e Ubuntu Resolute como base.
- A política de segurança limita unattended-upgrades aos pockets Ubuntu Security/ESM Resolute, desativa reboot automático e exige AC. O pocket Mint `adrien` não é tratado como Ubuntu Security.
- A migração da política Debian antiga remove somente o arquivo cujo conteúdo corresponde exatamente ao fragmento BRASIL conhecido, antes de avaliar a configuração APT efetiva. Arquivos locais modificados são preservados.
- A auditoria da ISO não deve publicar o arquivo SquashFS extraído de vários GB; publica somente metadados, listagem, fontes APT e inventários textuais necessários à revisão.

## Riscos e pendências

### Identidade e integração Mint
- Confirmar, a partir do rootfs oficial, quais ferramentas consultam `/etc/linuxmint/info` e outros marcadores Mint.
- Não falsificar `ID=linuxmint`; manter a identidade BRASIL e preservar os metadados upstream que o instalador e as ferramentas Mint exigirem.

### Segurança APT
- O teste automatizado usa rootfs simulado e `apt-config`; ainda é necessário testar em rootfs Mint 27 real com os índices assinados de `adrien` e `resolute-security`.
- Confirmar se os pockets ESM estão configurados; ausência de ESM não pode ser tratada como origem obrigatória disponível.
- Preservar opt-outs e arquivos de configuração locais divergentes.

### Pacotes e desktop Xfce
- `brasil-xfce-branding`: comparar dependências, LightDM, autostart, temas, menu, ícones e defaults com o rootfs Mint. Não sobrescrever preferências de usuários existentes.
- `brasil-wallpaper`: validar `desktop-base` e integração Xfce; garantir que o padrão não dependa de Plasma.
- `brasil-t495-power`: confirmar `power-profiles-daemon >= 0.30` e a interface AMDGPU no Ubuntu Resolute; testar apenas no ThinkPad T495. Não alterar áudio.
- `brasil-t495-power-kde`: pacote opcional de outra edição, não instalar na edição Xfce.
- `brasil-bluez-obex-policy`: a descrição atual é específica a Debian Trixie/BlueZ 5.82; não instalar em Mint sem confirmar versão e necessidade.
- `brasil-linux-archive-keyring`: validar fingerprint, Release/InRelease assinado, suites e origem APT BRASIL antes de habilitar o repositório.
- Chrome: incluir somente o repositório APT oficial, sem instalar Chrome por padrão. Confirmar Multiverse.
- Flatpak/Flathub é complementar; Snap/snapd não deve aparecer em nenhuma camada ou no sistema instalado.

### Instalador e cadeia de build
- `build/installer/`, `prepare-calamares-target.sh`, `cleanup-calamares-target.sh` e testes Calamares foram removidos desta branch após confirmar que eram exclusivos da receita Xubuntu e esperavam camadas Casper ausentes na ISO Mint. O manifesto Calamares permanece apenas em `build/ubuntu-26.04/`, marcado como legado.
- O Mint Live Installer deve ser preservado e inspecionado na ISO real. Não substituir por Calamares/Ubiquity nem reconstruir a ISO com live-build.
- O diretório `build/ubuntu-26.04/` é legado Xubuntu/Canonical. Não chamar nem copiar seus hooks, manifests, seeds ou scripts para Mint sem auditoria específica.

## Sequência de implementação

1. Completar a inspeção do rootfs, APT sources/keyrings, pacote do instalador, initrd e boot.
2. Simular resolução de dependências dos pacotes BRASIL com índices reais Mint/Ubuntu.
3. Testar instalação, upgrade e remoção dos pacotes em rootfs Mint descartável.
4. Construir overlay idempotente sobre cópia da ISO oficial e auditar todas as camadas.
5. Testar Live Installer e instalação no disco em UEFI e BIOS.
6. Validar ausência de Snap, presença do Chrome APT/Multiverse/Flathub e suporte T495.
7. Só então remover o legado Xubuntu; manter a branch Debian `main` intacta.

## Limite de conclusão

A auditoria e os testes estáticos não equivalem a uma ISO funcional. Até completar as etapas acima, o estado correto é **migração em andamento; ISO BRASIL-LINUX Mint ainda não disponível para teste**.


## Evidência direta da ISO oficial autenticada

A execução do workflow de verificação concluiu com sucesso e publicou um inventário de 4 MB comprimidos. A análise do artefato confirmou:

- A imagem tem um único `/casper/filesystem.squashfs`, com aproximadamente 2,68 GiB, mais `vmlinuz` e `initrd.lz). Não há a cadeia de camadas `minimal.squashfs` / `minimal.standard.squashfs` que os módulos Calamares antigos esperavam.
- BIOS legacy está presente via ISOLINUX; UEFI está presente via EFI/GRUB.
- O pacote de instalação real é `live-installer` 2026.12.14.1, acompanhado de Casper 26.04.2. O pacote `live-installer` depende de `rsync`; seu código precisa ser lido antes de definir o overlay de instalação.
- `mint-meta-core` e `mint-meta-xfce` já estão instalados no rootfs Live. Não instalar esses metapacotes novamente.
- O manifesto oficial contém 2.028 pacotes, todos com nomes únicos; não foram detectados pacotes duplicados nessa captura.
- A fonte Deb822 oficial já contém Mint `adrien` com `main upstream import backport` e Ubuntu `resolute`, `resolute-updates`, `resolute-backports`, `resolute-security`, cada um com `main restricted universe multiverse`. Portanto Multiverse já vem ativo.
- Flatpak já está instalado. O repositório APT Google Chrome não aparece nas fontes capturadas; deverá ser adicionado ao overlay, sem instalar o navegador por padrão.
- Não há pacote `snapd` nem arquivo `.snap` na imagem. Existe `libsnapd-glib-2-1`, biblioteca DEB usada como dependência de CUPS/PipeWire; isso não instala o daemon Snap nem aplicativos Snap. Não remover essa biblioteca isoladamente, pois quebraria dependências da própria base.
- O kernel da imagem é da série 7.0 e os metapacotes Ubuntu `linux-generic`/`linux-image-generic` estão instalados. O Mint também instala `99-mintsysadm-keep-kernels`; preservar essa política e deixar o Mint gerir kernels.

Essas evidências tornam obsoletas as suposições de camadas Casper da receita Xubuntu e confirmam que a derivação deve operar sobre uma cópia da ISO Mint original, preservando Casper, GRUB/ISOLINUX, initrd e Live Installer. Não editar a ISO original nem copiar configurações Calamares.


### Fluxo real do Live Installer Mint

A inspeção do código original `live-installer` 2026.12.14.1 confirmou que ele:
- seleciona `/cdrom/casper/filesystem.squashfs` e `/cdrom/pool`;
- monta o SquashFS e copia o rootfs para `/target` com rsync, preservando ACLs, hardlinks e xattrs;
- exclui diretórios transitórios do Live;
- remove pacotes somente conforme `/cdrom/casper/filesystem.manifest-remove`;
- limpa arquivos Casper/Live, configura usuário, fstab, initramfs e GRUB;
- executa `mint-adjust.py` quando disponível e termina com `apt-get autoremove`.

O reconhecimento Mint depende de `ubuntu-system-adjustments` ou de `ubuntu` em `distro.like()`. O `os-release` BRASIL deve, portanto, manter `ID_LIKE` com `ubuntu`, como já está definido. A derivação deverá atualizar `filesystem.manifest`, revisar `filesystem.manifest-remove` sem incluir pacotes BRASIL e marcar manualmente os pacotes que precisam sobreviver ao `autoremove`. A instalação real deve confirmar esse comportamento.


### Ajuste de pacotes e integração Xfce para Mint

A lista real de pacotes confirmou que Mint usa `mintinstall`, `mintupdate` e `slick-greeter`; GNOME Software e LightDM GTK Greeter não estão instalados. Por isso:
- O painel BRASIL passa a abrir `mintinstall.desktop`; o menu abre `mintinstall` para aplicativos e `mintupdate-launcher` para atualizações.
- `brasil-xfce-branding` depende do metapacote já instalado `mint-meta-xfce` e dos bindings GTK necessários; deixa de puxar `xfce4` Debian, File Roller, GNOME Software, plugins GNOME e LightDM GTK Greeter.
- A configuração de LightDM/Slick Greeter da ISO Mint permanece intacta; o pacote BRASIL não sobrescreve o greeter.
- `brasil-wallpaper` é agora um pacote de dados com os quatro JPEGs em `/usr/share/backgrounds/brasil-linux`, sem dependência `desktop-base`, alternativas Plasma, daemon ou autostart KDE.
- O construtor da edição Mint Xfce deixa de gerar `brasil-t495-power-kde` e `brasil-bluez-obex-policy`; o segundo contém workaround específico para BlueZ antigo e não deve ser instalado no Mint sem revalidação. O pacote T495 comum continua opcional, não instalado por padrão.


### Política Snap e ajustes pós-instalação Mint

A ISO oficial já fornece `/etc/apt/preferences.d/nosnap.pref`, com `Package: snapd` e `Pin-Priority: -10`; a derivação deve preservar esse arquivo, não duplicar hooks de bloqueio. O pacote `snapd` e arquivos `.snap` não estão instalados. `libsnapd-glib-2-1` permanece como dependência DEB do stack CUPS/PipeWire.

O instalador remove `casper`, `live-installer` e `mint-live-session` conforme `filesystem.manifest-remove`. Após a cópia, `mint-adjust.py` executa regras `.execute`, `.overwrite`, `.menu` e `.preserve` do diretório `/usr/share/linuxmint/adjustments`. A auditoria capturou os arquivos reais:
- `15-mint-logos.overwrite` substitui logos de ícones em vários temas;
- `15-mimeapps.overwrite` e `15-mintsystem.overwrite` repõem defaults MIME e preferências APT Mint;
- `15-ubuntu-system-adjustments.menu` oculta entradas como `xfce4-file-manager.desktop`;
- `15-mint-artwork-sound.overwrite` e `15-ubuntu-system-adjustments.overwrite` ajustam sons do sistema;
- `20-apt-set-recommends.execute` restaura o comportamento Mint de recomendações APT.

O painel BRASIL usa `thunar.desktop`, não a entrada que o Mint oculta. Os arquivos de ajustes Mint e os sons permanecem intactos; não fazer alterações de áudio nesta etapa.


A simulação de instalação no rootfs Mint detectou e removeu uma recomendação residual: `brasil-release` ainda recomendava `brasil-bluez-obex-policy`, embora o workaround tenha sido retirado por ser específico de uma base BlueZ antiga. A recomendação foi removida e a versão do pacote passou de 1.0.5 para 1.0.6. A validação APT será executada com as recomendações padrão habilitadas, para detectar esse tipo de referência órfã.


### Repositório oficial do Google Chrome

A derivação configura `https://dl.google.com/linux/chrome/deb/` como `stable main`, limitado a `amd64`, com `signed-by=/etc/apt/keyrings/google-chrome.gpg`. O script valida o fingerprint primário Google `EB4C1BFD4F042F6DDDCCEC917721F63BD38B4796`, exporta apenas essa chave e não usa `apt-key`. A validação no rootfs deve confirmar que `google-chrome-stable` tem candidato APT, mas continua não instalado. A política BRASIL de unattended-upgrades permanece restrita a Ubuntu Security/ESM, portanto o repositório Google não entra na atualização automática de segurança.
