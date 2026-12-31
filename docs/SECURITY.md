# Segurança

## Princípios
- Usar repositórios Debian oficiais e fontes adicionais explicitamente aprovadas.
- Manter atualizações de segurança habilitadas na imagem instalada.
- Habilitar `systemd-timesyncd` para sincronização automática do relógio via NTP, sem impor um fuso horário global.
- Verificar assinaturas APT e não desabilitar validação de certificados.
- Aplicar privilégio mínimo em GitHub Actions. A validação de PR usa somente leitura; o build privilegiado da ISO roda apenas em push/execução manual na main, nunca em código de PR não confiável.
- Não armazenar tokens, chaves privadas ou credenciais no repositório.
- Revisar scripts executados como root. O checkout desabilita persist-credentials; chroot não deve ser tratado como sandbox para código não confiável.
- Relatórios de diagnóstico devem minimizar dados pessoais: não imprimir caminhos de montagem, nomes de usuário ou endereços IP sem necessidade. Redações automáticas não garantem anonimização total; revisar antes de compartilhar.
- Scripts de diagnóstico aplicam `umask 077`, criam relatórios com modo `0600` e usam `scripts/blackstar-redact.py` para mascarar MAC, IPv4/IPv6, UUID e caminhos `/home/<user>`. Alvos de relatório que sejam links simbólicos são rejeitados pelos inventários de hardware. Revisar os relatórios antes de compartilhar.
- Gerar checksums; assinar artefatos antes de releases públicas.

## Repositórios e atualizações
- Não publicar uma imagem de produção com o repositório de segurança desabilitado.
- O script live-build usa `--security true`, `--apt-secure true` e mirrors HTTPS oficiais separados: `deb.debian.org/debian` para o arquivo principal e `cloudfront.debian.net/debian-security` (CDN Debian via CloudFront) para atualizações de segurança no chroot e na imagem binária.
- O build deve falhar se `trixie-security` ou o hostname `cloudfront.debian.net/debian-security` (CDN Debian via CloudFront) não aparecerem nas fontes APT geradas para o chroot. A configuração do live-build também precisa manter o mirror de segurança da imagem binária. A ISO final não é extraída nem inspecionada pelo CI; a conferência do conteúdo live é manual no computador físico.
- O workflow constrói em um chroot Debian Trixie sobre runner Ubuntu, para usar a toolchain Debian sem depender da versão live-build do host. As GitHub Actions externas são fixadas em SHAs completos revisados; atualizar uma Action exige conferir o SHA oficial do release.
- O workflow atualiza o bundle de CAs no chroot, registra relógio/resolução DNS/teste HTTPS e usa `https://cloudfront.debian.net/debian-security/` para `trixie-security`, como endpoint HTTPS do CDN Debian via CloudFront, documentado pelo Debian como cache do conteúdo de segurança originado em `security.debian.org`. A sondagem TLS verifica o hostname CloudFront e o caminho do `InRelease`, mantendo TLS e assinaturas APT obrigatórios. Não usar HTTP, `Verify-Peer=false`, `Verify-Host=false` ou `trusted=yes`. `live-build` recebe opções APT estritas por `--apt-options`, inclusive `APT::Update::Error-Mode=any`, retries, timeout e `Acquire::https::CAInfo=/etc/ssl/certs/ca-certificates.crt`; o bootstrap define o mesmo bundle de CAs explicitamente. Isso seleciona o bundle de confiança do sistema atualizado por `ca-certificates`. Antes de executar a etapa chroot, o build copia o bundle para o rootfs criado no bootstrap e para `cache/bootstrap` quando presente; a cópia é conferida. A mesma proteção cobre a fase binary, que pode reconstruir o chroot a partir do cache bootstrap. A verificação do peer/hostname e as assinaturas APT não são desabilitadas.
- A atualização APT usa `APT::Update::Error-Mode=any` para impedir que índices incompletos sejam tratados como uma atualização bem-sucedida.
- A presença da suite nos arquivos de configuração não comprova, sozinha, que os índices foram baixados ou que os pacotes foram obtidos com assinaturas válidas.
- A validação automatizada não substitui inspeção dos logs e teste de boot.
- O hook `brasil-binary-apt-policy.conf.binary` é usado somente para diagnóstico durante a fase binária da build. Depois de `lb binary_chroot`, o marcador `BRASIL_BINARY_APT_POLICY_BEGIN` é localizado e o arquivo temporário é removido de `/etc/apt` no snapshot final. A imagem instalada não deve executar relatórios ou simulações adicionais quando o usuário rodar `apt update`.
- Instalações já existentes atualizam `brasil-release` para a versão 1.0.3 ou posterior. O pacote depende de `linux-image-amd64` e prepara uma migração em duas fases: primeiro seleciona o kernel Debian no GRUB e mantém o kernel BRASIL como recuperação; depois de um reboot confirmado pelo kernel Debian, uma unidade remove somente os pacotes customizados antigos. A unidade não executa `apt autoremove` e não remove dependências não relacionadas. A chave MOK inscrita no firmware nunca é apagada automaticamente: o proprietário deve solicitar a remoção específica pelo `mokutil --delete` e confirmar no MokManager.
- Backports e repositórios externos devem ser seletivos, documentados e testados.
- Não misturar suites Debian indiscriminadamente.
- O processo de build deve falhar se a atualização de índices ou verificação de assinaturas falhar.

## GitHub Actions
- Definir permissões mínimas por workflow.
- Fixar actions por SHA completo nos pipelines de release.
- Evitar executar código não confiável com secrets disponíveis.
- Usar contents: read por padrão; conceder escrita somente a jobs que realmente publiquem releases.
- Preservar logs e proveniência dos artefatos.
- Não armazenar credenciais de assinatura em logs ou artefatos.
- O BRASIL Linux usa exclusivamente o kernel oficial Debian `linux-image-amd64`. A imagem do kernel, os módulos, o shim e o GRUB EFI são fornecidos e assinados pela cadeia de confiança do Debian. O projeto não gera nem distribui uma chave MOK própria, não solicita inscrição MOK e não compila ou publica um kernel alternativo. Manter Secure Boot ativo e as verificações de assinatura APT habilitadas.
- O único smoke test funcional automatizado da ISO é uma inicialização QEMU UEFI com Secure Boot, usando OVMF, chaves provisionadas, SMM e pflash protegido. O teste verifica a entrada do kernel Debian amd64, o estado SecureBoot enabled dentro do convidado, o marcador da sessão XFCE e conteúdo VGA visível no quadro, região central e painel. O helper de prontidão é inerte em hardware físico: exige virtualização e /dev/ttyS0. Não há matriz BIOS/Legacy no workflow atual. A aprovação comprova somente essa inicialização virtual; não certifica Secure Boot em todo firmware físico, instalação ou compatibilidade de hardware.

## Sistema instalado
A instalação Calamares e a atualização APT do pacote brasil-release 1.0.4 aplicam a [política de atualizações](UPDATE-POLICY.md): unattended-upgrades instala automaticamente somente atualizações das origens Debian Security, apenas com alimentação elétrica detectada por powermgmt-base e sem reinicialização automática. A automação respeita a desativação explícita do administrador. Atualizações Stable gerais, BRASIL, Flatpak e firmware permanecem sob decisão do usuário. A sessão Live e os chroots de build não ativam a política periódica.

O pacote `apparmor` oficial do Debian Trixie é incluído nos manifestos Live e do destino instalado. O builder verifica a unidade `apparmor.service` do pacote e a habilita em `sysinit.target` no snapshot compartilhado com o Calamares. A unidade mantém `ConditionSecurity=apparmor` e as duas condições do Debian para não iniciar na mídia Live (`/rofs/etc/apparmor.d` e `/run/live/overlay/work`); não é necessário acrescentar parâmetros ao kernel ou ao GRUB. A sessão Live mantém o comportamento de overlay do Debian, enquanto a raiz extraída pelo Calamares conserva a habilitação para o primeiro boot instalado.

Não incluímos `apparmor-profiles` nem `apparmor-profiles-extra`: o Debian classifica os perfis do primeiro pacote como experimentais e alerta que eles não estão maduros para serem distribuídos em modo enforce por padrão ([documentação Debian](https://wiki.debian.org/AppArmor/HowToUse), [pacote Trixie](https://packages.debian.org/trixie/apparmor-profiles)). O builder também consulta o banco `dpkg` do snapshot final e falha se `apparmor-profiles` ou `apparmor-profiles-extra` estiver instalado; esses nomes podem aparecer na seção de sugestões do APT, mas não devem fazer parte da imagem. Após instalação, confirmar `cat /sys/module/apparmor/parameters/enabled` e `systemctl is-enabled apparmor.service`.

Firewall, serviços habilitados, permissões, Secure Boot no firmware físico e recuperação continuam sujeitos a avaliação e testes próprios. Não declarar hardening completo sem validação.

## Reporte de vulnerabilidades
A política pública de divulgação está em [SECURITY.md](../SECURITY.md). Ela explica como usar **Private vulnerability reporting** do GitHub quando o botão **Report a vulnerability** estiver disponível e qual solicitação neutra fazer quando o botão não aparecer.

A configuração **Private vulnerability reporting** precisa ser habilitada manualmente em Settings → Security and quality → Advanced Security. A existência dos arquivos SECURITY.md e .github/VULNERABILITY_REPORT.yml não ativa a função; confirme que o botão privado aparece antes de anunciar o canal como operacional. Até essa confirmação, não solicite nem aceite detalhes técnicos em issues públicas.

O aplicativo **BRASIL — Relatar um problema** e o formulário público de bugs destinam-se somente a defeitos funcionais e de compatibilidade não sensíveis. Eles geram/anexam dados em issues públicas; nunca use esse fluxo para vulnerabilidades, credenciais, dados pessoais ou provas de conceito.

## Proteção da branch main no GitHub

A ruleset `main` (ID `30071885`) está ativa e se aplica a `refs/heads/main`. Ela foi consultada em 31/12/2026. Os status checks abaixo são obrigatórios para PRs e usam política estrita, sem aceitar resultados antigos da branch-base:

- `validate` — validação estrutural e testes do repositório.
- `validate-calamares-apt-debian` — testes de resolução de dependências e integrações no Debian Trixie.
- `Analyze (python)` — CodeQL para Python.
- `Analyze (actions)` — CodeQL para GitHub Actions.

As demais regras observadas permanecem ativas:

- Exigir pull request e resolução de todas as conversas de revisão.
- Bloquear exclusão da branch e force-push; permitir somente merge por squash.
- Não exigir uma quantidade mínima de aprovações humanas (`required_approving_review_count=0`).
- Manter Copilot code review em pushes e PRs em rascunho.
- Exigir CodeQL sem alertas de erro, verificações de qualidade sem severidade `error` e cobertura mínima configurada em 100%.
- Não há atores de bypass configurados; a leitura do ruleset indicou `current_user_can_bypass=never`.

A configuração é administrativa e vive no GitHub, não em arquivos do repositório. A documentação de referência está em [Matriz de validação](VALIDATION-MATRIX.md) e no [ruleset ativo](https://github.com/BrasilLinuxOficial/BRASIL-LINUX/rules/30071885).

O build privilegiado da ISO não é requisito de status check de PR: não deve executar código de uma alteração não confiável em um ambiente privilegiado. A construção normal e o smoke test da ISO acontecem após a integração na `main`, e precisam ser revisados antes de distribuir uma candidata.
