# Arquitetura do BRASIL-LINUX 27 Xfce

## Base única

A arquitetura de produto é **Linux Mint 27 Xfce (Adrien), amd64**, baseado em **Ubuntu 26.04 LTS (Resolute)**. Esta branch mantém uma única base de distribuição. Não há build Debian, Xubuntu ou instalação paralela por Calamares.

A ISO oficial Mint é autenticada antes da remasterização. O projeto preserva o boot híbrido, Casper, sessão Live e Live Installer do Mint, aplicando apenas os overlays BRASIL declarados.

## Camadas

1. **Base e pacotes:** componentes oficiais Linux Mint e Ubuntu; APT/DEB; Multiverse.
2. **Boot e instalação:** boot e Live Installer originais do Mint; um único SquashFS; nenhuma instalação Calamares paralela.
3. **Hardware:** kernel, microcódigo, firmware, drivers e bibliotecas fornecidos pelos repositórios Mint/Ubuntu, com seleção compatível com a ISO upstream.
4. **Desktop:** Xfce do Linux Mint com identidade visual BRASIL-LINUX. Não adicionar sessões Cinnamon ou KDE.
5. **Aplicações:** aplicações da edição Mint, Flatpak/Flathub e repositório APT oficial do Google Chrome; Chrome opcional.
6. **Operação:** atualizações, segurança, diagnóstico, recuperação e documentação.
7. **Engenharia:** build autenticado, testes, checksums e proveniência vinculados ao commit.

## Políticas de produto

- Snap/snapd não fazem parte da distribuição.
- APT/DEB permanece o formato de pacotes do sistema; Flatpak é complementar.
- O repositório Chrome não instala o navegador por padrão.
- O gerenciamento de kernel permanece sob responsabilidade das ferramentas oficiais do Mint e dos repositórios Mint/Ubuntu.
- Atualizações automáticas de segurança são restritas às origens Ubuntu Security/ESM configuradas para Resolute; não há reinicialização automática e a política respeita a alimentação AC.
- Não alterar presets ou configurações de áudio nesta migração.
- Não incluir pacotes específicos de hardware na ISO padrão sem auditoria e justificativa.

## Compatibilidade

A edição é amd64 genérica. O ThinkPad T495 e outros equipamentos são referências de teste, não requisitos para iniciar ou instalar o sistema. Cada afirmação de compatibilidade deve estar ligada a teste documentado na ISO correspondente.

## Construção e qualidade

A cadeia oficial está em `build/mint-27/`. Os workflows ativos autenticam/inventariam a ISO oficial, validam os pacotes BRASIL no rootfs Mint e constroem a ISO derivada. Alterações documentais e de CI não devem disparar rebuilds da ISO.

A aprovação automatizada não substitui testes físicos. A instalação e o funcionamento básico da ISO candidata foram confirmados pelo usuário; a matriz mais ampla continua sendo atualizada com evidências.
