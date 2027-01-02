# Matriz de validação — BRASIL-LINUX 27 Xfce

## Produto e base

Produto único: Linux Mint 27 Xfce (Adrien), baseado em Ubuntu 26.04 LTS (Resolute), amd64. O instalador é o Live Installer do Mint. Não existe edição Debian ou receita Xubuntu nesta branch.

## Evidência da ISO candidata

A candidata foi construída no GitHub Actions e testada pelo usuário em equipamento real, sem problemas relatados.

- Build: [run 53301952270](https://github.com/BrasilLinuxOficial/BRASIL-LINUX/actions/runs/53301952270).
- Artefato: [brasil-linux-mint-27-xfce-amd64](https://github.com/BrasilLinuxOficial/BRASIL-LINUX/actions/runs/53301952270/artifacts/18468141002).
- ISO: `BRASIL-LINUX-27-Xfce-amd64.iso`.
- Commit de origem da ISO: `935b43055b5c29c6484be646456fcc15a57f4352`.

A confirmação do usuário é válida para essa candidata e não deve ser generalizada para todo hardware ou builds futuras.

## Matriz

| Área | Estado | Evidência / próxima ação |
|---|---|---|
| Autenticidade da base Mint | Aprovado | ISO oficial verificada por assinatura GPG e SHA-256 antes da remasterização. |
| Construção da ISO | Aprovado | Build GitHub Actions concluída com sucesso; artefato acima. |
| Instalação em hardware | Aprovado para a candidata | Usuário confirmou instalação e funcionamento sem problemas relatados. |
| Pacotes BRASIL | Aprovado | Instalação e resolução de dependências verificadas no rootfs Mint e na candidata testada. |
| APT e atualizações Mint | Aprovado para testes básicos | Usuário confirmou funcionamento pós-instalação. |
| Snap/snapd | Aprovado | Ausência na imagem validada; política de bloqueio mantida. |
| Flatpak/Flathub | Aprovado para teste básico | Usuário confirmou funcionamento pós-instalação. |
| Repositório Google Chrome | Aprovado para configuração | Repositório oficial configurado; Chrome permanece opcional. |
| Serviços, kernel e drivers | Parcial | Verificações básicas confirmadas; matriz ampliada ainda pendente. |
| Atualizações automáticas de segurança | Aprovado em validação automatizada | Restritas a Ubuntu Security/ESM Resolute, somente AC, sem reinicialização automática. |
| Live Installer Mint | Aprovado para instalação da candidata | Instalador oficial preservado e instalação real confirmada pelo usuário. |
| BIOS/UEFI e Secure Boot em diversos equipamentos | Parcial | Ampliar testes físicos; não inferir cobertura universal. |
| Wi-Fi, Bluetooth, áudio, vídeo e suspensão | Parcial | Executar testes adicionais e registrar equipamento/ISO exatos. |
| Licenças e marcas | Pendente | Concluir auditoria antes da Beta pública. |

## Próximos testes

- [ ] Repetir somente quando houver nova ISO funcional ou mudança que afete a instalação.
- [ ] Ampliar cobertura de hardware amd64, incluindo Wi-Fi, Bluetooth, vídeo, USB e armazenamento.
- [ ] Verificar suspensão/retomada, energia e periféricos.
- [ ] Validar atualização de kernel pelo Gerenciador de Kernels Mint.
- [ ] Revisar recuperação de boot e Secure Boot em hardware representativo.
- [ ] Concluir auditoria de licenças, marcas, dependências e proveniência.
- [ ] Vincular os resultados à ISO exata, commit e SHA-256 antes da publicação Beta.

Não usar resultados de protótipos antigos para aprovar a ISO Mint atual. Não declarar uma área aprovada sem evidência correspondente.
