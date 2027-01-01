# Receita Ubuntu/Xubuntu 26.04 — legado, não usar para Mint

Este diretório contém a implementação histórica da tentativa Ubuntu/Xubuntu 26.04, incluindo livecd-rootfs, seeds Xubuntu, Casper, Calamares, manifests e hooks Snap.

**Não é a receita ativa do BRASIL-LINUX.** A base aprovada é Linux Mint 27 Xfce (Adrien). Nenhum workflow ativo deve chamar scripts deste diretório ou publicar uma ISO com nome Xubuntu/Ubuntu.

O conteúdo foi mantido temporariamente para auditoria e recuperação de funcionalidades enquanto a cadeia Mint é validada. Não copie scripts, manifests, hooks, políticas APT ou configurações do instalador deste diretório para `build/mint-27` sem revisão específica: o Mint usa composição Live e Live Installer próprios.

A remoção definitiva deste legado só deve ocorrer depois de a receita Mint produzir uma ISO autenticada, instalável e testada em UEFI/BIOS. A branch Debian `main` permanece separada.
