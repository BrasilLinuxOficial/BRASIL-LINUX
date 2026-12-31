# Política de estabilidade e releases

## Objetivo

Preservar a última combinação do BRASIL validada em hardware, reduzir regressões e manter atualizações de segurança. Esta política segue práticas documentadas por projetos de distribuição: mudanças revisadas por etapas, testes antes da promoção, proveniência dos pacotes e critérios explícitos para atualizações estáveis.

## Referência conhecida

- A ISO #24, construída a partir do commit `60cda1687886213794a3be08c144a40ca43e5891`, é a referência histórica que o usuário instalou e confirmou funcionar em seu computador.
- A restauração do conteúdo dessa referência foi integrada em `main`; a árvore de arquivos foi preservada, mas os commits posteriores continuam no histórico Git.
- Em 24/12/2026, o usuário confirmou inicialização física de uma candidata KDE anterior no ThinkPad T495 e em um computador Machinist. Esses relatos não estão associados a uma conferência local do SHA-256 e não aprovam automaticamente uma ISO candidata posterior.
- A candidata atual da arquitetura XFCE é a #460. Seu build e smoke test QEMU UEFI Secure Boot foram aprovados; boot físico, sessão XFCE e instalação Calamares desta exata candidata continuam pendentes. Os identificadores e limites estão em `docs/RELEASE-STABILIZATION.md` e `docs/VALIDATION-MATRIX.md`.
- Uma referência histórica não é automaticamente uma release atualizada nem substitui os testes da ISO recompilada.

## Regras de mudança

1. Não desenvolver diretamente em `main`; usar branches curtas e pull requests.
2. Uma mudança funcional por PR sempre que viável. Evitar agrupar alterações independentes de kernel, boot, drivers, desktop e instalador.
3. Não aceitar regressão de boot, instalação, atualização, rede, armazenamento, sessão gráfica ou segurança.
4. Não enfraquecer CodeQL, validação, assinatura APT, TLS, proteção de branches ou testes para obter CI verde.
5. Manter o conjunto mínimo de parâmetros de boot já aprovado. Qualquer alteração deve ter justificativa e diff isolado, além de testes nos modos de inicialização efetivamente suportados e afetados. Não presumir suporte a BIOS/Legacy enquanto essa decisão não estiver documentada e validada.
6. Não introduzir repositórios Debian Testing/Unstable nem repositórios de terceiros na imagem estável sem decisão documentada e teste específico.

## Atualizações e snapshots

- Builds de desenvolvimento usam Debian Stable (Trixie) e seus repositórios oficiais, incluindo `trixie-security`, com TLS e verificação de assinaturas APT obrigatórios.
- Não fixar a série a uma atualização pontual (por exemplo, `13.8`): acompanhar as suites `trixie`, `trixie-updates` e `trixie-security` permite receber as correções estáveis publicadas pelo Debian. Registrar a atualização pontual efetiva em cada build, junto à identidade `ID=debian`, `VERSION_ID=13` e `VERSION_CODENAME=trixie`.
- Na revisão de 31 de dezembro de 2026, Debian 13.8 é a atualização Stable mais recente, lançada em 21 de novembro de 2026 ([anúncio oficial](https://www.debian.org/News/2026/20261121.pt.html)). Manter Trixie como base até que o Debian publique uma nova versão Stable e a migração seja avaliada em PR separada; não migrar automaticamente para `testing`/Forky.
- Cada build registra commit, execução, versões das ferramentas, fontes APT e inventário completo de pacotes com versões.
- O manifesto registra o estado efetivamente instalado; ele não fixa automaticamente futuras compilações.
- Para investigar ou reproduzir uma build antiga, usar Debian Snapshot com um timestamp e versões de dependências explicitamente registrados. Não fixar permanentemente a imagem publicada em um snapshot antigo: isso impediria receber correções de segurança.
- Não declarar build bit-a-bit reproduzível sem executar duas compilações independentes com ambiente e dependências controlados e comparar os hashes.

## Portões de validação

### Em cada pull request

- Validate repository, sintaxe, formatação e testes dos scripts.
- CodeQL e demais verificações de segurança habilitadas.
- Revisão do diff, permissões, origem das dependências e impacto no boot.
- Não executar código de PR não confiável em jobs privilegiados.

### Para cada ISO candidata

- Construir a ISO principal com Calamares, usando Debian Trixie e APT atualizado com `trixie-security`.
- Preservar inventário de pacotes, fontes APT, configuração live-build, logs, checksum e proveniência como artefatos.
- Conferir localmente o SHA-256 após o download e antes de gravar a mídia; o resultado verificado no CI não substitui essa conferência local.
- O único smoke test funcional automatizado de boot da ISO é uma inicialização QEMU UEFI com Secure Boot. Ele verifica o kernel Debian amd64, `SecureBoot enabled` dentro do convidado, o marcador de prontidão da sessão XFCE e conteúdo VGA visível. Não testa BIOS/Legacy nem firmware físico. Os detalhes e o resultado de cada candidata estão na [matriz de validação](VALIDATION-MATRIX.md).
- Os testes automatizados de scripts, dependências APT, manifests e configuração complementam a revisão do build, mas não substituem o uso da ISO em hardware físico.
- Na validação física, usar a ISO identificada pelo mesmo commit e SHA-256. Registrar o equipamento, o modo de firmware e os resultados de boot, LightDM/XFCE, reinicialização, desligamento, rede, armazenamento/USB, áudio, vídeo, GPU e aplicações essenciais.
- Executar a instalação Calamares em disco de teste separado, sem dados importantes, com pelo menos 40 GiB. Validar primeiro boot e o sistema instalado, incluindo fontes APT, atualizações de segurança, NTP, Secure Boot e recuperação. Nunca usar o disco de uso diário como destino de teste.

Uma aprovação em VM não certifica compatibilidade física. Um build bem-sucedido não certifica sessão gráfica ou instalação. A aprovação de uma candidata deve estar associada ao seu commit e SHA-256; resultados de imagens anteriores não podem ser transferidos automaticamente.

A automação de boot permanece deliberadamente limitada a um único smoke test UEFI Secure Boot. Não ampliar a matriz QEMU nem reduzir os critérios de verificação sem uma justificativa técnica e uma PR dedicada. Isso não elimina os testes automatizados de repositório e dependências, nem os testes físicos exigidos para release.

## Promoção e rollback

- `main` é a linha de integração protegida; não publicar diretamente a partir de branches de feature.
- Uma ISO só pode ser promovida após todos os portões aplicáveis e registro da evidência na matriz de validação.
- Releases devem ser identificadas por tags versionadas e imutáveis, acompanhadas de SHA-256, manifesto de pacotes, commit de origem e notas de versão.
- Manter artefatos e metadados das releases aprovadas para permitir recuperação. Nunca substituir silenciosamente uma ISO já publicada.
- Se uma candidata falhar, interromper a promoção, identificar o commit/alteração e reverter por PR. Não fazer reset/force-push no histórico protegido.
- Uma branch permanente `stable` só deve ser criada depois de aplicar e verificar nela as mesmas proteções de escrita e checks exigidos em `main`. Até lá, tags de release sobre commits aprovados evitam uma falsa sensação de proteção.

## Critérios para uma release estável

Não declarar estável se houver falha de boot ou instalação, falha de atualização de segurança, origem de pacotes não verificável, regressão crítica de hardware, ausência de checksum/proveniência ou validação física pendente. Como a ISO principal atual inclui Calamares, a instalação e o primeiro boot do sistema instalado fazem parte dos portões de release. A [matriz de validação](VALIDATION-MATRIX.md) e o [plano de estabilização](RELEASE-STABILIZATION.md) são as fontes do estado real dos testes.
