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
- `build/installer/`, `prepare-calamares-target.sh`, `cleanup-calamares-target.sh` e testes Calamares pertencem à antiga receita Xubuntu. Permanecem arquivados para referência, sem uso na cadeia Mint.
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
