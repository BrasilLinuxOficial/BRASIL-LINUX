# Roadmap BRASIL-LINUX 27 Xfce

## Base oficial

O único produto em desenvolvimento é **BRASIL-LINUX 27 Xfce**, baseado em **Linux Mint 27 Xfce (Adrien)** sobre **Ubuntu 26.04 LTS (Resolute), amd64**. Não há uma edição Debian nem uma segunda receita de distribuição nesta branch.

A ISO deriva da imagem oficial autenticada do Linux Mint e preserva o instalador Live do Mint. A experiência BRASIL inclui identidade visual e pacotes próprios, APT/DEB, Multiverse, Flatpak/Flathub e o repositório APT oficial do Google Chrome. Snap/snapd não fazem parte da distribuição.

A ISO candidata foi compilada e testada pelo usuário em equipamento real, sem problemas relatados. A Beta pública ainda não foi publicada. Alterações exclusivamente documentais ou de CI não justificam reconstruir a ISO.

## Concluído

- [x] Adotar Linux Mint 27 Xfce como única base de distribuição.
- [x] Usar Ubuntu 26.04 LTS como upstream do Mint.
- [x] Preservar boot, sessão Live e instalador oficial do Mint.
- [x] Manter APT/DEB, Multiverse, Flatpak e Flathub.
- [x] Configurar o repositório APT oficial do Google Chrome sem instalar o navegador por padrão.
- [x] Excluir Snap/snapd da imagem.
- [x] Integrar os pacotes BRASIL de identidade, segurança, wallpaper e branding Xfce.
- [x] Validar instalação dos pacotes BRASIL no rootfs Mint.
- [x] Construir a ISO candidata e passar as validações automatizadas.
- [x] Usuário instalar e testar a ISO candidata em equipamento real, sem problemas relatados.
- [x] Restringir os gatilhos de build da ISO a alterações que afetam seu conteúdo ou o processo de build/verificação.

## Próximas etapas

- [ ] Auditar compatibilidade dos pacotes, dependências e scripts de manutenção na base Mint/Ubuntu.
- [ ] Auditar segurança, licenças, marcas e proveniência da ISO.
- [ ] Revisar documentação e remover instruções obsoletas que não correspondam ao Mint.
- [ ] Completar a matriz de hardware, incluindo rede, vídeo, suspensão, armazenamento e periféricos.
- [ ] Atualizar as notas Beta 1 com identificação de build e SHA-256 verificados quando houver uma nova compilação funcional.
- [ ] Publicar a Beta 1 somente após revisão final e autorização.

## Regras de manutenção

- Não reintroduzir uma base Debian ou uma receita Xubuntu independente.
- Não instalar Calamares em paralelo; o instalador é o Live Installer do Mint.
- Não adicionar Snap/snapd.
- Não alterar configurações de áudio nesta migração.
- Não adicionar componentes KDE/Cinnamon à edição Xfce.
- Não remover componentes do Mint sem comprovar que são dispensáveis e testar a consequência.
- Não reconstruir a ISO por mudanças apenas documentais ou de CI.
- Não declarar validação que não tenha evidência.
