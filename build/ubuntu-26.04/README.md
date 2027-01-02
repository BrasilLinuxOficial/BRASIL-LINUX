# Receita Ubuntu/Xubuntu 26.04 — legado isolado

Este diretório registra a antiga tentativa de build Ubuntu/Xubuntu 26.04, baseada em livecd-rootfs, seeds Xubuntu, Casper customizado, Calamares e hooks Snap.

**Não faz parte da cadeia de build BRASIL-LINUX Mint 27 Xfce.** Os workflows ativos usam exclusivamente `build/mint-27/`. A receita executável, os manifests, o hook Snap e os scripts auxiliares Xubuntu foram removidos desta branch porque não são utilizados pela arquitetura Mint.

## Política de manutenção

- Não executar nem recuperar scripts desta receita na ISO Mint.
- Reaproveitar código histórico somente após adaptação explícita à base Mint e testes próprios.
- Não introduzir dependências Xubuntu, Calamares ou Snap na ISO Mint.
- A branch Debian `main` permanece independente e não foi alterada.

A ISO Mint 27 Xfce já foi construída com sucesso anteriormente, e a instalação e os cinco critérios funcionais pós-instalação foram confirmados pelo usuário.
