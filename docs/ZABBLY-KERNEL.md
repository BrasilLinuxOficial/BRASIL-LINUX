# Kernel Zabbly com Secure Boot no BRASIL Linux

## Objetivo e limites

O BRASIL Linux não compila mais um kernel vanilla por conta própria neste fluxo. O workflow busca o kernel binário oficial do Zabbly para Debian 13 (Trixie) amd64, verifica o repositório pelo APT e aplica a assinatura EFI MOK do BRASIL Linux à imagem do kernel.

O código-fonte, a configuração de compilação, os módulos e os pacotes originais continuam sendo produzidos pelo Zabbly. O BRASIL Linux não altera o código-fonte nem recompila o kernel. A única alteração feita no pacote binário é acrescentar a assinatura Secure Boot à imagem EFI e regenerar `DEBIAN/md5sums`.

A build principal da ISO executa a assinatura como etapa obrigatória e incorpora o pacote assinado à mídia. O arquivo fica disponível em `/usr/share/brasil-linux/kernel-packages/`, acompanhado do certificado público em `/usr/share/keyrings/brasil-linux-kernel-mok.der` e das instruções em `/usr/share/doc/brasil-linux-zabbly-kernel/`.

O kernel Zabbly é incluído como opção, mas **não é instalado nem selecionado automaticamente**. A sessão live e o instalador continuam usando o kernel Debian, preservando o caminho de inicialização conhecido. O pacote só deve ser instalado depois que o usuário inscrever a chave MOK e decidir testar o kernel no hardware. A ISO não configura o repositório Zabbly no APT e não habilita atualizações automáticas do kernel.

## Suporte MOK na configuração Zabbly

A configuração `x86_64` publicada pelo Zabbly inclui:

- `CONFIG_EFI_STUB=y`
- `CONFIG_MODULE_SIG=y`
- `CONFIG_MODULE_SIG_ALL=y`
- `CONFIG_MODULE_SIG_HASH="sha512"`
- `CONFIG_SYSTEM_TRUSTED_KEYRING=y`
- `CONFIG_SECONDARY_TRUSTED_KEYRING=y`
- `CONFIG_INTEGRITY_MACHINE_KEYRING=y`
- `CONFIG_LOAD_UEFI_KEYS=y`

O workflow confere essas opções no arquivo `/boot/config-<kernel-release>` dentro do `.deb` baixado. Assim, cada execução verifica o pacote binário escolhido, e não apenas uma configuração do repositório de código-fonte.

O kernel Zabbly já assina seus módulos internos durante o processo oficial de compilação. O workflow verifica que os módulos contidos no pacote possuem assinaturas e preserva essas assinaturas originais. Não os re-assina com a chave MOK do BRASIL Linux.

A imagem EFI `/boot/vmlinuz-<kernel-release>` é assinada separadamente com o certificado MOK do BRASIL Linux usando `sbsign`; a assinatura é validada por `sbverify`.

## Duas cadeias de confiança distintas

1. **APT Zabbly:** o workflow baixa `https://pkgs.zabbly.com/key.asc`, confere o fingerprint `4EFC590696CB15B87C73A3AD82CC8797C838DCFD`, configura `Signed-By` e executa `apt-get update` com validação normal das assinaturas do repositório. Os `.deb` originais são baixados pelo APT depois da validação dos metadados assinados.
2. **UEFI Secure Boot:** a imagem EFI do kernel é assinada com a chave MOK do BRASIL Linux. O certificado público DER é publicado no artefato para inscrição no MokManager.

Depois do reempacotamento, o `.deb` alterado não é mais o arquivo binário original coberto pelo hash do repositório APT do Zabbly. O manifesto registra o hash original e o hash do pacote assinado; `SHA256SUMS` protege a transferência do artefato. Não declare o `.deb` modificado como um pacote binário oficialmente assinado pelo Zabbly.

## Segredos do GitHub

O workflow reutiliza os dois repository secrets já configurados:

| Secret | Conteúdo |
|---|---|
| `KERNEL_MOK_SIGNING_PEM` | Arquivo `kernel-signing.pem`, com a chave privada criptografada seguida do certificado público |
| `KERNEL_MOK_PASSPHRASE` | Senha da chave privada |

A chave privada é copiada para o runner em modo `0600`, validada, descriptografada apenas em arquivo temporário protegido para uso do `sbsign` e removida no encerramento do job. Não aparece em logs ou artefatos.

Não envie a chave privada nem a senha para issues, commits ou conversas. O certificado `.der` e o `.pem` público são os únicos materiais de chave publicados.

## Integração na build principal da ISO

Em cada build normal da ISO na branch `main`, o workflow `.github/workflows/iso-base.yml` executa uma etapa `prepare-signed-kernel` antes de começar o live-build. Ela:

1. atualiza o APT no Debian Trixie e valida o fingerprint da chave oficial do Zabbly;
2. baixa o pacote oficial para amd64 e verifica a configuração do kernel e as assinaturas dos módulos;
3. assina a imagem EFI com o certificado MOK do BRASIL Linux e valida a assinatura;
4. transfere o pacote assinado e o certificado público para a etapa que constrói a ISO.

A mídia inclui o pacote em `/usr/share/brasil-linux/kernel-packages/`, o certificado em `/usr/share/keyrings/brasil-linux-kernel-mok.der` e os documentos de instalação em `/usr/share/doc/brasil-linux-zabbly-kernel/`. O pacote não é instalado automaticamente e o APT do sistema continua apontando somente para o Debian. Isso evita que um kernel ainda não validado no T495 substitua o caminho de boot conhecido ou passe a receber atualizações sem assinatura.

O workflow separado **Download and sign Zabbly kernel for Secure Boot** continua disponível para gerar o artefato isoladamente, sem construir a ISO.

## Inscrever o certificado MOK

Faça esta etapa no computador que vai iniciar o kernel assinado:

1. Verifique a cópia do pacote dentro da ISO ou do sistema instalado:

       cd /usr/share/brasil-linux/kernel-packages
       sha256sum -c SHA256SUMS

2. Solicite a inscrição do certificado público já incluído na mídia:

       sudo mokutil --import /usr/share/keyrings/brasil-linux-kernel-mok.der

3. Reinicie. No MokManager, escolha **Enroll MOK**, confira o certificado, confirme a inscrição e informe a senha temporária criada para essa etapa.
4. Inicie novamente pelo kernel Debian e confirme:

       sudo mokutil --test-key /usr/share/keyrings/brasil-linux-kernel-mok.der

5. **Somente se você precisar carregar módulos externos/DKMS assinados com uma chave MOK**, revise primeiro todos os certificados atualmente inscritos:

       sudo mokutil --list-enrolled

   O comando `sudo mokutil --trust-mok` ativa a confiança do kernel em **todos** os certificados MOK inscritos, não apenas no certificado BRASIL Linux. Use-o somente depois de reconhecer e aprovar todas as chaves listadas. O comando solicita uma senha de autorização; reinicie e siga a confirmação do MokManager se ela aparecer. Depois do procedimento, reinicie para que o kernel leia a variável UEFI `MokListTrustedRT`.

Os módulos internos do Zabbly não exigem essa opção: o kernel já contém a chave pública usada para assiná-los durante a compilação. A inscrição do certificado BRASIL continua necessária para o shim aceitar a imagem EFI assinada.

O comando `--trust-mok` é disponibilizado pelo `mokutil` 0.7.2 do Debian Trixie. A inscrição MOK e a confiança das chaves MOK no kernel são operações diferentes.

## Instalação controlada no ThinkPad T495

Só instale depois que o certificado estiver inscrito e o teste `mokutil --test-key` confirmar a inscrição. A partir do diretório do pacote incluído na mídia:

    cd /usr/share/brasil-linux/kernel-packages
    sudo apt install ./linux-image-*-brasil-signed.deb

Instale também os headers correspondentes somente se precisar de módulos externos/DKMS; os headers permanecem disponíveis no artefato original quando publicados. Mantenha o kernel Debian `linux-image-amd64` instalado como fallback.

Na primeira inicialização, escolha explicitamente o kernel Zabbly no GRUB. Se houver qualquer falha, volte ao kernel Debian em **Advanced options**. Não desative Secure Boot para contornar erro de assinatura.

Valide pelo menos:

- `uname -r`, `mokutil --sb-state` e `mokutil --test-key`.
- ausência de erros de assinatura no `journalctl -k -b`.
- carregamento de módulos e drivers.
- CPUFreq, `bios_limit`, temperaturas e comportamento sob carga.
- rede, Wi-Fi, Bluetooth, áudio, vídeo, USB, suspensão/retomada e reinicialização.

Um pacote baixado e assinado não comprova compatibilidade com o T495. A aprovação depende do teste físico.

## Política de atualizações e validação física

Não instale diretamente o metapacote `linux-zabbly` do repositório no sistema instalado: ele pode trazer uma nova imagem EFI ainda não assinada pela chave MOK do BRASIL Linux. A ISO distribui somente o pacote de imagem assinado, não instala metapacotes Zabbly e não adiciona a fonte APT externa.

Para cada nova versão, a próxima build principal da ISO executa novamente o fluxo de download, validação e assinatura. A atualização em sistemas já instalados continuará sendo uma ação controlada; não há atualização automática do kernel Zabbly.

O pacote foi integrado à mídia, mas isso não comprova compatibilidade com o ThinkPad T495. A primeira instalação e inicialização devem ser feitas manualmente depois da inscrição MOK, mantendo o kernel Debian como fallback. Só considere tornar o Zabbly padrão depois de validar inicialização, Secure Boot, drivers, CPUFreq, temperatura, rede, áudio, vídeo, USB, suspensão/retomada e reinicialização em hardware físico.
