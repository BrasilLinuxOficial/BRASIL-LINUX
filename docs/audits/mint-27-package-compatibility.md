# Auditoria de compatibilidade dos pacotes BRASIL com Linux Mint 27

Data da revisão: 2027-01-01  
Branch auditada: `migration/ubuntu-26.04-lts`  
Base-alvo: Linux Mint 27 Xfce / Ubuntu 26.04 Resolute

## Resultado

A infraestrutura de pacotes BRASIL ainda não está pronta para ser instalada na base Mint. A mudança anterior para Ubuntu alterou parte dos metadados, mas deixou código operacional Debian/Trixie dentro dos pacotes. **Não instalar nem publicar os pacotes atuais na ISO Mint até resolver os bloqueadores abaixo.**

Esta auditoria é estática: os arquivos foram lidos no HEAD da branch. Não foi feita instalação em rootfs Mint nem resolução APT contra os arquivos `adrien`/ `resolute`.

## Bloqueadores confirmados

### 1. `brasil-security-updates` rejeita a própria base Ubuntu

Arquivos:
- `scripts/configure-security-auto-updates.sh`
- `build/brasil-security-updates/postinst`
- `build/brasil-security-updates/postrm`
- `build/brasil-security-updates/control`
- `build/brasil-release/postinst`

O helper `configure-security-auto-updates.sh --installed-system` exige `BRASIL_BASE_CODENAME=trixie`. Já o `os-release` publicado nesta branch define `BRASIL_BASE_ID=ubuntu` e `BRASIL_BASE_CODENAME=resolute`.

O `postinst` de `brasil-security-updates` só chama o helper quando encontra precisamente `BRASIL_BASE_ID=ubuntu` e `BRASIL_BASE_CODENAME=resolute`; portanto, na base atual, ele chama um helper que rejeita esse mesmo sistema. Como o script maintainer usa `set -e`, a configuração do pacote pode falhar durante o dpkg.

O `postinst` de `brasil-release` também tenta chamar o helper, mas captura a falha e apenas imprime um aviso. O `postrm` e o helper escrevem explicitamente política de origens Debian Security e não constituem uma política Ubuntu/Mint válida.

**Ação necessária:** redesenhar e testar a política para Ubuntu Resolute, definindo exatamente quais origens/codenames são autorizados. O repositório Mint `adrien` deve ser tratado separadamente, sem presumir que o padrão Ubuntu unattended-upgrades atualize pacotes Mint. Preservar opt-outs e configurações locais, sem habilitar upgrades amplos. Não basta substituir a palavra `Debian` por `Ubuntu`.

### 2. `brasil-release` ainda empacota o migrador de kernel Debian

Arquivo:
- `scripts/build-brasil-packages.sh`
- `scripts/brasil-kernel-migrate.sh`
- `build/brasil-release/brasil-kernel-transition-cleanup.service`

O construtor de pacotes instala `brasil-kernel-migrate` e a unidade `brasil-kernel-transition-cleanup.service` dentro do pacote `brasil-release`. O migrador exige `linux-image-amd64`, procura kernels `*-amd64` e tem lógica para remover pacotes de kernel BRASIL antigos/MOK. Isso é uma transição específica Debian, não uma função aceitável na base Mint/Ubuntu.

O pacote `brasil-release` desta branch depende de `linux-generic`, o que evidencia a contradição entre metadados Ubuntu e payload Debian.

**Ação necessária:** separar a migração histórica de kernel Debian em pacote/receita exclusivo da base Debian; removê-la do payload Ubuntu/Mint após confirmar todos os consumidores, serviços, testes e documentação. Para Mint, preservar o metapacote e o gerenciamento de kernel oficial Mint; nenhum script BRASIL deve remover kernels.

### 3. Identidade da distribuição ainda não distingue Mint de Ubuntu

Arquivo:
- `build/brasil-release/os-release`

O arquivo atual identifica BRASIL e Ubuntu Resolute, mas não registra Linux Mint como upstream imediato. O BRASIL precisa manter `ID=brasil`, registrar de forma compatível o upstream Mint e a base Ubuntu, e preservar os metadados que ferramentas Mint realmente consultarem. Não falsificar `ID=linuxmint` nem substituir a identidade BRASIL.

**Ação necessária:** após inspeção da ISO original, definir os campos BRASIL e compatibilidade, mantendo `/etc/linuxmint/info` e outros marcadores exigidos pelas ferramentas Mint, se aplicável.

## Itens que ainda exigem validação

- `brasil-t495-power`: depende de `power-profiles-daemon (>= 0.30)`; verificar versão e interface disponíveis em Resolute e testar somente no T495. Não modificar presets de áudio.
- `brasil-t495-power-kde`: depende de Plasma/KDialog e não deve entrar na edição Xfce.
- `brasil-bluez-obex-policy`: verificar se a versão BlueZ e o caminho da unidade de usuário no Mint correspondem ao drop-in instalado.
- `brasil-xfce-branding`: revisar dependências, diretórios de temas, autostart e configurações padrão contra Xfce/Mint; não sobrescrever configurações de usuário.
- `brasil-wallpaper`: revisar integração com desktop-base e Xfce; é principalmente conteúdo, mas os scripts maintainer precisam de teste.
- `brasil-linux-archive-keyring` e o repositório APT BRASIL: validar fingerprint, Release/InRelease assinado, suites e origem; não reutilizar `trixie`.
- Chrome APT oficial, Multiverse e Flatpak: auditar separadamente na ISO Mint e no sistema instalado.
- Snap: auditar todos os pacotes, serviços, sockets, arquivos de integração e camadas da ISO; uma regra APT de pinning não prova ausência de Snap.

## Próxima sequência segura

1. Obter e verificar criptograficamente a ISO oficial Mint 27 Xfce.
2. Inventariar pacotes, `os-release`, `/etc/linuxmint/info`, fontes APT, keyrings, initrd, SquashFS e Live Installer da imagem original.
3. Corrigir o pacote `brasil-security-updates` para origens Ubuntu Resolute com testes de simulação e preservação de opt-outs; separar os metadados de upstream Mint.
4. Remover o migrador Debian do payload Ubuntu/Mint somente após busca de todos os consumidores e testes específicos; manter a lógica Debian na branch/receita Debian.
5. Fazer build dos .deb em builder Ubuntu 26.04 limpo, executar `dpkg-deb --contents`, `lintian`, simulação de dependências e instalar/remover em rootfs descartável Mint.
6. Somente depois integrar os pacotes à ISO derivada.

## Fontes de evidência no repositório

- `build/brasil-release/control`: depende de `linux-generic`.
- `build/brasil-release/os-release`: declara `BRASIL_BASE_CODENAME=resolute`.
- `build/brasil-release/postinst`: executa o helper de atualizações de segurança.
- `build/brasil-security-updates/postinst`: só executa o helper em BRASIL Ubuntu Resolute.
- `scripts/configure-security-auto-updates.sh`: exige Trixie no modo instalado e configura origens Debian Security.
- `scripts/build-brasil-packages.sh`: inclui o migrador de kernel Debian no pacote `brasil-release`.
- `scripts/brasil-kernel-migrate.sh`: procura e exige `linux-image-amd64`.


## Atualização da auditoria — 2027-01-01

A branch recebeu uma primeira correção dos bloqueadores identificados:

- O helper de atualizações automáticas agora exige BRASIL sobre Ubuntu Resolute, e a política ativa permite somente os pockets Ubuntu Security e os dois canais Ubuntu ESM; os padrões amplos `Allowed-Origins` e `Origins-Pattern` são limpos. Reinicialização automática permanece desativada e a exigência de alimentação AC é mantida.
- O `postrm` remove a política Ubuntu gerada pelo pacote, preservando arquivos locais divergentes e arquivos legados que não correspondam exatamente ao conteúdo conhecido.
- O construtor da branch de migração deixou de incluir `brasil-kernel-migrate` e a unidade de limpeza Debian no pacote `brasil-release`. O código-fonte e o teste do migrador foram preservados para a linha Debian.
- O `postinst` remove apenas o link de habilitação exato do serviço Debian antigo, se estiver presente; não remove kernels nem pacotes de kernel.
- A identidade BRASIL declara Linux Mint 27 como upstream, preserva `ID=brasil`, `UBUNTU_CODENAME=resolute` e o identificador de base Ubuntu Resolute.

**Limite desta correção:** o helper ainda precisa ser executado e validado em um rootfs real Linux Mint 27. O teste automatizado de política usa uma raiz simulada com `apt-config`; não prova que os metadados reais dos pockets Resolute/ESM correspondem aos padrões até a ISO e os índices APT oficiais serem inspecionados. A integração com o Live Installer Mint também permanece pendente. A receita Xubuntu antiga não foi removida.


### Codinome de origem Ubuntu

Como `unattended-upgrades` lê `VERSION_CODENAME` do `os-release`, e a identidade BRASIL Mint usa `VERSION_CODENAME=adrien`, as regras de segurança não usam `${distro_codename}`. Elas especificam explicitamente os suites Ubuntu `resolute-security`, `resolute-apps-security` e `resolute-infra-security`. Isso evita tentar localizar pockets inexistentes `adrien-*`. A referência técnica é a implementação de `unattended-upgrades`, que deriva o codinome do `os-release`, e a documentação oficial Ubuntu para os canais Security/ESM.
