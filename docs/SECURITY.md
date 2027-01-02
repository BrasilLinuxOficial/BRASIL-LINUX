# Segurança do BRASIL-LINUX 27 Xfce

## Princípios

- Usar exclusivamente a base Linux Mint 27 Xfce / Ubuntu 26.04 LTS e suas fontes oficiais assinadas.
- Manter verificação APT, TLS e assinaturas habilitadas; nunca usar `trusted=yes`, `allow-insecure` ou desativar validação de certificados.
- Manter atualizações de segurança habilitadas no sistema instalado, respeitando a política local do administrador.
- Aplicar privilégio mínimo em GitHub Actions e não executar código não confiável com secrets disponíveis.
- Não armazenar tokens, chaves privadas ou credenciais no repositório.
- Revisar scripts executados como root e preservar logs/proveniência sem expor credenciais.
- Relatórios de diagnóstico devem minimizar dados pessoais. A redação automática não garante anonimização total; revisar antes de compartilhar.
- Scripts de diagnóstico aplicam `umask 077`, criam relatórios privados e mascaram identificadores de rede e caminhos pessoais. Revisar o conteúdo antes de anexar a uma issue pública.
- Gerar checksums e assinar artefatos antes de releases públicas.

## Base, repositórios e atualizações

A imagem upstream é a ISO oficial Linux Mint 27 Xfce. O processo deve autenticar assinatura e checksum antes de qualquer remasterização. A cadeia de build preserva o boot, Casper e Live Installer do Mint.

As fontes de sistema são as oficiais Linux Mint (`adrien`) e Ubuntu 26.04 (`resolute`, `resolute-updates`, `resolute-backports` e `resolute-security`), além do repositório BRASIL assinado direcionado à suite `resolute`. Não adicionar fontes ou pacotes de outra distribuição.

A política de atualizações automáticas aceita somente as origens Ubuntu Security/ESM configuradas para Resolute. Não autoriza atualizações gerais, não reinicia automaticamente e condiciona a execução à alimentação AC. Consulte [UPDATE-POLICY.md](UPDATE-POLICY.md).

O APT deve falhar se a atualização de índices ou a verificação de assinaturas falhar. A presença de uma fonte nos arquivos de configuração não comprova que os índices foram baixados ou que os pacotes foram obtidos com assinaturas válidas.

Snap/snapd não fazem parte da imagem. A biblioteca `libsnapd-glib-2-1`, caso presente como dependência da base, não é o daemon Snap e não deve ser removida sem auditoria de dependências.

## Kernel, Secure Boot e firmware

O kernel, módulos, initramfs, shim, GRUB EFI e firmware são fornecidos pela base Linux Mint/Ubuntu e seus repositórios oficiais. O projeto não compila nem distribui kernel próprio, não instala migrador de kernel BRASIL e não remove kernels automaticamente.

Preservar o gerenciamento de kernel do Mint e manter Secure Boot ativo quando suportado pelo equipamento. A presença de pacotes assinados não certifica o comportamento em todo firmware físico; validar boot e instalação em hardware representativo.

## GitHub Actions

- Definir permissões mínimas por workflow.
- Fixar Actions externas por SHA completo.
- Evitar executar código não confiável com secrets disponíveis.
- Usar `contents: read` por padrão; conceder escrita somente a jobs que realmente publiquem artefatos.
- Preservar logs e proveniência vinculados ao commit exato.
- Não armazenar credenciais de assinatura em logs ou artefatos.
- Não disparar rebuild da ISO por mudanças exclusivamente documentais ou de CI.
- A aprovação automatizada não substitui a instalação e os testes físicos.

## Sistema instalado

O pacote `brasil-security-updates` aplica a política de atualizações descrita em [UPDATE-POLICY.md](UPDATE-POLICY.md). A sessão Live não deve executar atualizações periódicas em segundo plano. As preferências locais do administrador devem ser preservadas.

AppArmor, firewall, serviços habilitados, permissões, Secure Boot no firmware físico e recuperação continuam sujeitos a avaliação e testes próprios. Não declarar hardening completo sem validação.

## Reporte de vulnerabilidades

A política pública de divulgação está em [SECURITY.md](../SECURITY.md). Quando o recurso privado **Report a vulnerability** do GitHub estiver disponível, use-o. Se não estiver, abra somente uma solicitação neutra de canal privado; não publique detalhes técnicos, arquivos, logs ou provas de conceito em issues públicas.

O aplicativo **BRASIL — Relatar um problema** e o formulário público de bugs destinam-se somente a defeitos funcionais e de compatibilidade não sensíveis. Nunca use esse fluxo para vulnerabilidades, credenciais ou dados pessoais.
