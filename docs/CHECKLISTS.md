# Checklists BRASIL-LINUX 27 Xfce

## Base e arquitetura

- [x] Linux Mint 27 Xfce (Adrien), amd64, como base única.
- [x] Ubuntu 26.04 LTS (Resolute) como upstream.
- [x] Boot, sessão Live e Live Installer oficiais do Mint preservados.
- [x] APT/DEB, Multiverse, Flatpak e Flathub.
- [x] Repositório APT oficial do Google Chrome configurado; Chrome opcional.
- [x] Snap/snapd ausentes da imagem.
- [x] Gerenciamento de kernel e ferramentas Mint preservados.
- [x] Identidade BRASIL-LINUX integrada ao Xfce.

## ISO candidata

- [x] ISO upstream Mint autenticada antes da remasterização.
- [x] Build automatizada da ISO BRASIL-LINUX concluída.
- [x] Validações automatizadas de compatibilidade executadas.
- [x] Usuário confirmou instalação e funcionamento em equipamento real, sem problemas relatados.
- [x] Cinco verificações pós-instalação confirmadas; consulte [TESTING.md](TESTING.md).
- [ ] Ampliar testes físicos na matriz de hardware.
- [ ] Revisar checksum e proveniência da build que será publicada como Beta.

## Segurança e manutenção

- [x] Atualizações automáticas limitadas às origens Ubuntu Security/ESM Resolute.
- [x] Sem reinicialização automática; execução condicionada à alimentação AC.
- [x] Preferências locais de atualização devem ser preservadas.
- [ ] Concluir auditoria de licenças, marcas, dependências e proveniência.
- [ ] Revisar recuperação de boot e atualização do kernel Mint.
- [ ] Revisar todos os documentos e scripts para remover instruções de bases antigas.

## Publicação Beta

- [ ] Congelar escopo da Beta 1.
- [ ] Confirmar que as notas descrevem apenas recursos presentes na ISO.
- [ ] Identificar arquivo ISO, commit, data e SHA-256 verificado.
- [ ] Publicar artefato e notas somente após revisão e autorização.
