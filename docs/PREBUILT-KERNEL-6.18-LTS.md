# Kernel Longterm 6.18 do Pre Built Kernels

## Origem e política de código

A build principal usa os pacotes Debian amd64 do canal **Longterm 6.18** publicados pelo serviço Pre Built Kernels:

- Catálogo: https://prebuiltkernels.com/
- Pacotes .deb: https://prebuiltkernels.com/download/
- Origem do código: arquivos oficiais linux-6.18.x.tar.xz de https://cdn.kernel.org/pub/linux/kernel/v6.x/
- Registro de versões LTS: https://www.kernel.org/releases.html

O fornecedor declara que compila as fontes originais e não modificadas do kernel.org. A ressalva é que não usa uma configuração de compilação genérica do kernel.org: utiliza a configuração padrão do Ubuntu 26.04, com o ajuste documentado para desativar a inicialização automática das variáveis de pilha, destinado a facilitar a compilação de módulos DKMS antigos. Portanto, o código-fonte não recebe patches próprios, mas a configuração de build é escolhida pelo fornecedor.

O pacote mais recente é selecionado dinamicamente no catálogo: apenas entradas moniker=longterm, série 6.18.x, arquitetura amd64. A build falha se não encontrar uma versão 6.18 LTS, se os nomes dos pacotes não corresponderem ou se os hashes publicados não forem iguais aos arquivos baixados.

## Secure Boot

Os pacotes originais são distribuídos sem assinatura Secure Boot. A build do BRASIL Linux:

1. baixa os pacotes de imagem e headers publicados pelo fornecedor;
2. verifica os SHA-256 exibidos no catálogo oficial;
3. confere a configuração do kernel e exige assinaturas nos módulos internos;
4. assina a imagem EFI do kernel com a chave MOK do BRASIL Linux;
5. verifica a assinatura EFI com sbverify;
6. reempacota a imagem e atualiza DEBIAN/md5sums, preservando as assinaturas dos módulos originais.

O pacote de imagem reempacotado deixa de ser o .deb original do fornecedor. O manifesto distingue o hash original, o hash do pacote assinado e a assinatura MOK. Não descreva o pacote reempacotado como oficialmente assinado pelo fornecedor.

Os segredos GitHub KERNEL_MOK_SIGNING_PEM e KERNEL_MOK_PASSPHRASE continuam sendo usados. A chave privada não é adicionada ao repositório nem ao artefato; somente o certificado público DER/PEM é distribuído.

## Instalação na ISO Calamares

A única build de produção da ISO instala automaticamente:

- a imagem do kernel PBK 6.18 LTS;
- os headers correspondentes;
- o kernel Debian linux-image-amd64 como alternativa de recuperação.

O kernel 6.18.x deve ser a opção principal na instalação final; o kernel Debian permanece disponível no GRUB para recuperação.

O pacote PBK é instalado no sistema final, mas a primeira inicialização com Secure Boot exige a inscrição da MOK do BRASIL Linux antes de iniciar esse kernel. Caso o firmware/GRUB não aceite o PBK antes da inscrição, inicialize temporariamente pelo kernel Debian (menu **Advanced options**), execute o comando de inscrição MOK abaixo, reinicie e confirme o certificado no MokManager. Depois selecione a entrada PBK no GRUB. Não desative Secure Boot para contornar a etapa. O snapshot final é rejeitado se a imagem, os módulos, o initramfs ou os headers do PBK não estiverem instalados.

O pacote original, o pacote de headers e os documentos MOK também são preservados em /usr/share/brasil-linux/kernel-packages/ e /usr/share/doc/brasil-linux-prebuilt-kernel/. O certificado público fica em /usr/share/keyrings/brasil-linux-kernel-mok.der.

## Inscrição da chave MOK

Durante a primeira instalação/execução com Secure Boot, inscreva o certificado público do BRASIL Linux:

    sudo mokutil --import /usr/share/keyrings/brasil-linux-kernel-mok.der

Reinicie, selecione **Enroll MOK** no MokManager, confirme o certificado e informe a senha temporária criada no comando. Depois que o sistema iniciar:

    sudo mokutil --test-key /usr/share/keyrings/brasil-linux-kernel-mok.der
    sudo mokutil --sb-state
    uname -r

O comando mokutil --trust-mok não é necessário para os módulos internos quando suas assinaturas já são aceitas pela chave pública incorporada ao kernel. Não habilite confiança ampla em todas as chaves MOK sem revisar primeiro os certificados inscritos.

Na mídia live, o kernel Debian amd64 continua sendo a primeira opção de inicialização, mantendo o boot da ISO compatível com Secure Boot sem depender da inscrição prévia da MOK PBK. O kernel PBK também estará disponível como entrada adicional no menu live.
Mantenha o kernel Debian instalado até validar o novo kernel em hardware físico. A aprovação exige testar inicialização com Secure Boot, rede, áudio, vídeo, USB, Wi-Fi/Bluetooth quando disponíveis, suspensão/retomada, reinicialização, CPUFreq e carregamento de módulos.

## Atualizações

O serviço fornece downloads manuais gratuitos dos pacotes publicados e oferece repositórios APT Longterm automáticos mediante assinatura paga. O BRASIL Linux não adiciona esse repositório pago ao sistema instalado. Cada nova ISO consulta o catálogo e incorpora a versão 6.18.x Longterm mais recente disponível naquele momento, após repetir as verificações e a assinatura.

A versão do kernel é externa e independente do Debian. O pacote é pré-compilado pelo fornecedor, não testado pelo projeto BRASIL Linux. A compatibilidade com o ThinkPad T495 e outros equipamentos só é considerada aprovada depois de testes físicos.
