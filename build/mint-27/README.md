# BRASIL-LINUX sobre Linux Mint 27 Xfce

Este diretório é a nova área de migração para Linux Mint 27 "Adrien" Xfce (amd64), baseado em Ubuntu 26.04 Resolute.

**Ainda não é um construtor de ISO.** A primeira etapa é capturar e inspecionar a ISO oficial Mint 27 Xfce e sua autenticidade. Não copie para cá o construtor Xubuntu/Canonical: o Mint 27 usa Live Installer e sua composição de Live/boot deve ser preservada.

## Etapas obrigatórias antes do builder

1. Baixar a ISO somente por um mirror listado pela página oficial.
2. Baixar `sha256sum.txt` e `sha256sum.txt.gpg` do mesmo canal oficial.
3. Verificar a assinatura GPG e o SHA-256 antes de extrair qualquer conteúdo.
4. Registrar versão, nome do arquivo, hash, assinatura, URL do mirror e data da captura.
5. Inventariar conteúdo ISO, SquashFS, initrd, fontes APT/keyrings, pacotes e Live Installer.
6. Implementar derivação idempotente com diretório de trabalho descartável e sem sobrescrever a ISO original.

Consulte `docs/decisions/0002-linux-mint-27-xfce-base.md` para arquitetura, critérios de aceite e política de preservação.

Não adicione `mint-meta-xfce` ou qualquer pacote presumido à ISO antes de comparar o conjunto real da ISO oficial e simular a resolução APT no repositório `adrien`/Ubuntu `resolute`.
