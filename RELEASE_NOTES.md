# BRASIL-LINUX 27.0 Beta 1 — Notas de lançamento (rascunho)

> **Rascunho de preparação — não é uma versão publicada.** A ISO candidata foi gerada, passou pelas verificações automatizadas e foi testada em equipamento real em 2 de janeiro de 2027, sem problemas relatados. A aprovação técnica desta imagem de teste está concluída; a publicação ainda depende da revisão final das notas, da identificação da compilação e da conferência do checksum SHA-256.

## 🇧🇷 Português do Brasil

### Novidades
- **Base Linux Mint 27 Xfce:** esta edição está sendo preparada a partir do Linux Mint 27 com ambiente Xfce. O instalador utilizado é o do próprio Linux Mint.
- **Base Ubuntu 26.04 LTS:** os pacotes e atualizações da base utilizam os repositórios compatíveis do Ubuntu e do Linux Mint.

### Programas
- **Instalação de aplicativos:** o sistema utiliza pacotes DEB pelo APT e oferece suporte a Flatpak.
- **Sem Snap na instalação padrão:** Snap e snapd não fazem parte da seleção padrão de programas.
- **Google Chrome opcional:** o repositório APT oficial do Google fica configurado para quem quiser instalar o Chrome. O navegador não é imposto como padrão.

### Segurança e atualizações
- **Atualizações automáticas de segurança:** a configuração da distribuição limita essas atualizações às origens Ubuntu Security/ESM previstas para a base.
- **Sem reinicialização automática:** a política da distribuição não reinicia o computador automaticamente após atualizações.
- **Preferências preservadas:** a configuração local existente e a opção do administrador de desativar atualizações automáticas devem ser respeitadas.

### Melhorias
- **Identidade BRASIL-LINUX no Xfce:** a imagem inclui os pacotes de identidade visual e componentes próprios da distribuição, mantendo os componentes essenciais do Linux Mint.

### Problemas conhecidos
- Esta seção deve ser preenchida somente com problemas reproduzidos na ISO candidata à publicação. Não há, neste rascunho, uma lista de problemas confirmados para a Beta 1.

### Estado dos testes
- A ISO candidata foi gerada com sucesso. As verificações automatizadas de compilação, integridade da base Mint e compatibilidade dos pacotes terminaram sem falhas.
- A ISO candidata foi instalada e testada em equipamento real, sem problemas relatados. Esse resultado complementa as verificações automatizadas; não equivale a uma certificação de compatibilidade com todos os modelos de computador.

### Antes de instalar
- Por ser uma versão Beta, podem existir falhas. Faça cópia de segurança dos seus arquivos antes de instalar ou substituir outro sistema.
- Teste os dispositivos, a conexão de rede, o áudio, a suspensão e os programas importantes para sua rotina.
- Informe problemas com o máximo de detalhes possível, incluindo modelo do equipamento, descrição do que aconteceu e passos para reproduzir.

---

## 🇺🇸 English

### What's new
- **Linux Mint 27 Xfce base:** this edition is being prepared from Linux Mint 27 with the Xfce desktop. It uses the Linux Mint installer.
- **Ubuntu 26.04 LTS base:** base packages and updates use the compatible Ubuntu and Linux Mint repositories.

### Applications
- **Software installation:** the system uses DEB packages through APT and supports Flatpak.
- **No Snap in the default installation:** Snap and snapd are not part of the default software selection.
- **Google Chrome is optional:** the official Google Chrome APT repository is configured for users who choose to install Chrome. The browser is not mandatory.

### Security and updates
- **Automatic security updates:** the distribution configuration limits these updates to the Ubuntu Security/ESM origins intended for this base.
- **No automatic restart:** the distribution policy does not automatically restart the computer after updates.
- **Existing preferences are preserved:** existing local settings and an administrator's explicit choice to disable automatic updates should be respected.

### Improvements
- **BRASIL-LINUX identity on Xfce:** the image includes the distribution's visual identity and components while retaining the Linux Mint components required by the desktop.

### Known issues
- Add only issues reproduced on the release-candidate ISO. No confirmed Beta 1 issue list is available in this draft.

### Test status
- The candidate ISO was built successfully. Automated build, Mint base integrity and package compatibility checks completed without failures.
- The candidate ISO was installed and tested on real hardware, with no issues reported. This complements the automated checks; it does not certify compatibility with every computer model.

### Before installing
- This is a Beta release and may contain bugs. Back up your files before installing or replacing another operating system.
- Test your devices, network connection, audio, suspend/resume and the applications you rely on.
- When reporting an issue, include your hardware model, what happened and the steps needed to reproduce it.

---

**Publication checklist / Lista antes da publicação**
- Confirmar que a ISO final contém todos os recursos descritos.
- Confirmar instalação em máquina real e atualizar a lista de problemas conhecidos.
- Adicionar número/identificação da compilação, data, checksum SHA-256 e link do artefato publicado.
- Remover este aviso de rascunho somente após a aprovação da versão.
