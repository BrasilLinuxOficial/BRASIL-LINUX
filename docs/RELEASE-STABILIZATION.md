# Estabilização do BRASIL-LINUX 27 Xfce

## Escopo

A única base de produto é Linux Mint 27 Xfce (Adrien) sobre Ubuntu 26.04 LTS (Resolute), amd64. A ISO preserva o Live Installer do Mint. Não há instalador Calamares nem edição Debian/Xubuntu.

## Evidências existentes

A ISO candidata foi construída no GitHub Actions e testada pelo usuário em equipamento real, sem problemas relatados. O usuário também confirmou cinco verificações pós-instalação: pacotes BRASIL, atualizações APT/Mint, ausência de Snap e funcionamento de Flatpak, repositório Chrome e verificações básicas de serviços/kernel/drivers.

Esses relatos são evidência da candidata testada. Não certificam todos os equipamentos nem substituem a matriz adicional.

## Portões antes da Beta pública

1. **Integridade:** identificar a ISO exata, commit de origem, artefato e SHA-256.
2. **Base:** confirmar autenticação da ISO Mint upstream e preservação do instalador Live.
3. **Pacotes:** confirmar dependências e scripts de manutenção no Mint/Ubuntu.
4. **Segurança:** revisar fontes APT, assinaturas, atualizações automáticas, ausência de Snap e permissões.
5. **Hardware:** manter evidências dos testes realizados e registrar limitações conhecidas.
6. **Licenças e marcas:** concluir auditoria de componentes e identidade visual.
7. **Documentação:** revisar notas de lançamento em português brasileiro e inglês.
8. **Publicação:** disponibilizar a Beta somente após revisão final e autorização.

## Regras de estabilização

- Não reconstruir a ISO por alterações exclusivamente documentais ou de CI.
- Não repetir testes já confirmados sem alteração funcional ou motivo concreto.
- Não inferir compatibilidade universal a partir de um único equipamento.
- Não alterar configurações de áudio nesta migração.
- Não substituir componentes Mint sem necessidade demonstrada e teste de regressão.
