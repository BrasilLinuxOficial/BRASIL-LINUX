# Construção da ISO BRASIL-LINUX 27 Xfce

A única receita suportada está em `build/mint-27/` e deriva da ISO oficial Linux Mint 27 Xfce, cuja base upstream é Ubuntu 26.04 LTS (Resolute). Não use live-build, debootstrap, livecd-rootfs, seeds Xubuntu ou Calamares.

## GitHub Actions

Use o workflow **Build BRASIL-LINUX Mint 27 Xfce ISO** na branch `migration/ubuntu-26.04-lts`. O workflow autentica a ISO upstream, prepara o rootfs, aplica os pacotes e overlays BRASIL, verifica o resultado e gera a ISO derivada.

Workflows complementares:
- `verify-mint-27-base.yml`: autenticação e inventário da ISO oficial.
- `validate-mint-27.yml`: validação estrutural, scripts e políticas.
- `test-mint-rootfs.yml`: teste de instalação dos pacotes no rootfs Mint.

## Requisitos e segurança

A imagem oficial deve passar pela verificação criptográfica antes de ser modificada. Não desabilite validação TLS, assinatura GPG ou checksums como workaround. Não misture repositórios ou pacotes de outra distribuição.

A ISO candidata já foi construída e testada pelo usuário em hardware real. Uma nova compilação só se justifica por mudança funcional que afete o payload ou o processo de build/verificação.
