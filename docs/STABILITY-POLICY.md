# Política de estabilidade — BRASIL-LINUX 27 Xfce

## Produto suportado

A única base de produto desta branch é **Linux Mint 27 Xfce (Adrien), baseado em Ubuntu 26.04 LTS (Resolute), amd64**. A ISO preserva o boot Live, Casper e o Live Installer do Mint. Não há edição Debian, Xubuntu ou instalador Calamares.

## Regras de estabilidade

- Não adicionar fontes APT de outra distribuição nem misturar pacotes Debian em uma instalação Mint/Ubuntu.
- Manter verificação de assinaturas APT, TLS e metadados autenticados.
- Não introduzir Snap/snapd na ISO.
- Preservar o Gerenciador de Atualizações e os componentes próprios do Linux Mint.
- Não substituir kernel, bootloader, firmware ou drivers da base por versões não validadas.
- Não instalar pacotes opcionais de hardware no perfil universal sem uma justificativa, teste e plano de reversão.
- Não remover componentes Mint por parecerem redundantes sem analisar dependências e funções.
- Não declarar estabilidade com base somente em build bem-sucedida ou teste QEMU.

## Atualizações

A política do pacote `brasil-security-updates` limita atualizações automáticas às origens de segurança Ubuntu/ESM configuradas para Resolute, condiciona a execução à alimentação AC e não reinicia automaticamente. Atualizações gerais, pacotes Mint, BRASIL, Flatpak e firmware permanecem sob controle do usuário por meio das ferramentas disponíveis no sistema.

## Construção e evidências

- A receita de ISO suportada está em `build/mint-27/`.
- O processo autentica a ISO oficial Linux Mint antes da remasterização.
- A cadeia preserva o instalador oficial do Mint e valida a ausência de Snap/snapd e de componentes antigos.
- Cada candidata deve ser identificada por commit, workflow e SHA-256 da ISO.
- Alterações exclusivamente documentais não devem reconstruir a ISO.
- A CI deve validar scripts, pacotes, metadados e documentação sem substituir testes de hardware.

## Critérios para avançar uma candidata

Não declarar uma candidata pronta para publicação se houver:
- falha de boot ou instalação;
- falha na atualização dos índices APT ou na verificação de assinaturas;
- dependência de pacote não disponível nas fontes Mint/Ubuntu/BRASIL aprovadas;
- regressão crítica de hardware;
- ausência de checksum ou proveniência verificável;
- problemas conhecidos que impeçam o uso básico sem estarem documentados.

A matriz de validação em `docs/VALIDATION-MATRIX.md` registra as evidências da ISO Mint candidata e as áreas que ainda precisam de cobertura física.
