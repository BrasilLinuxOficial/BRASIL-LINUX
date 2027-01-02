# Receita Ubuntu/Xubuntu 26.04 — legado isolado

Este diretório contém a implementação histórica da tentativa Ubuntu/Xubuntu 26.04: livecd-rootfs, seeds Xubuntu, Casper customizado, Calamares, manifests e hooks Snap.

**Não faz parte da cadeia de build BRASIL-LINUX Mint 27 Xfce.** Os workflows ativos estão em `.github/workflows/` e usam exclusivamente `build/mint-27/`. Não executar `build-xubuntu.sh` nem reutilizar manifests, hooks, fontes APT ou configurações do instalador daqui na ISO Mint.

## Política de manutenção

- Manter esta árvore isolada enquanto a auditoria de referências e cobertura de testes não demonstrar que cada arquivo pode ser removido.
- Recuperar código genérico apenas por adaptação e teste explícito na base Mint.
- Não preservar dependências Xubuntu/Calamares apenas por compatibilidade nominal; não introduzi-las na ISO Mint.
- Não apagar nem modificar a branch Debian `main`.

A ISO Mint 27 Xfce já foi construída com sucesso no GitHub Actions e o usuário confirmou instalação e funcionamento, incluindo os cinco testes pós-instalação combinados. Portanto, a existência desta pasta não é mais necessária para manter a cadeia de build ativa: ela é somente arquivo de referência até a limpeza final de consumidores e testes.
