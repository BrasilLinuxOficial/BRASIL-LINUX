# Solução de problemas — BRASIL-LINUX 27 Xfce

## Antes de relatar um problema

Confirme que o sistema é BRASIL-LINUX 27 Xfce baseado em Linux Mint 27 / Ubuntu 26.04 LTS. Registre a versão da ISO, commit ou identificação de build, kernel e hardware afetado. Não misture instruções de outra distribuição.

## Atualizações APT

Se o Gerenciador de Atualizações apresentar erro:
1. Verifique a conexão com a internet e a data/hora do sistema.
2. Execute a atualização novamente pela interface do Mint.
3. Se o erro persistir, registre a mensagem completa e a origem do repositório indicada.
4. Não desative a verificação de assinaturas, não use `trusted=yes` e não misture fontes de Debian ou de outra versão Ubuntu.

## Login e sessão Xfce

Se a sessão não iniciar:
- tente selecionar a sessão Xfce na tela de login, quando houver mais de uma opção;
- verifique espaço livre no disco;
- registre erros do LightDM e da sessão sem anexar dados pessoais;
- não remova pacotes do ambiente gráfico como tentativa genérica de correção.

Um aviso isolado no journal não prova falha de login. Confirme se o usuário conseguiu entrar, se a sessão Xfce iniciou e se há unidades systemd realmente falhadas.

## Rede, áudio, vídeo e periféricos

A disponibilidade depende do hardware e dos drivers carregados. Registre IDs PCI/USB, nome do driver e mensagens relevantes do kernel. Não instale módulos externos nem firmware de fontes não verificadas como primeira tentativa.

## Relatórios e privacidade

Use o aplicativo **BRASIL — Relatar um problema** para defeitos funcionais não sensíveis. Revise relatórios antes de anexar: MAC, IP, UUID, nomes de usuário, números de série e caminhos pessoais podem identificar o equipamento. Vulnerabilidades de segurança devem ser comunicadas pelo canal privado indicado na política do repositório, nunca em uma issue pública.
