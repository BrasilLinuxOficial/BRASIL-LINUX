# Ambientes gráficos do BRASIL Linux

## Dois perfis na mesma ISO

A ISO mantém o **KDE Plasma na sessão Live**. É o ambiente que inicia pelo pendrive, permite experimentar o sistema e abre o Calamares. Não há uma segunda ISO e o perfil Xfce não substitui o KDE Live.

Na instalação, o Calamares apresenta uma escolha obrigatória, com KDE como padrão:

- **BRASIL Linux KDE:** instala no disco a imagem do sistema Live, incluindo KDE Plasma, SDDM e o KDE Discover existente. É o caminho offline e não precisa baixar outro ambiente.
- **BRASIL Linux Leve — Xfce:** prepara o sistema diretamente na partição de destino usando debootstrap e APT. O APT baixa a base Debian/BRASIL Linux, o kernel, firmware, drivers e o pacote de identidade Xfce. O sistema de destino é criado sem KDE, Plasma, Discover, SDDM ou KDialog.

A escolha Xfce não copia o sistema Live KDE para depois remover componentes. O helper executa debootstrap numa partição de destino inicialmente vazia e instala os pacotes apropriados dos repositórios Debian e BRASIL Linux assinados. O Calamares só prossegue para os módulos seguintes depois que o preparo do destino termina com sucesso.

## Tamanho da ISO e conexão

A ISO contém o SquashFS KDE normal e um pequeno SquashFS vazio, usado para que o módulo unpackfs mantenha o mesmo fluxo dos dois perfis. **Não é embutida uma segunda imagem completa Xfce**. O Xfce e o sistema-base correspondente são baixados via APT somente quando essa opção é escolhida.

O perfil KDE continua sendo instalável sem conexão com a internet, desde que a ISO e o disco estejam disponíveis. O perfil Xfce exige conexão durante a instalação para debootstrap e APT. Se a conexão falhar, o Calamares informa a falha e não apresenta a instalação incompleta como concluída.

## O que permanece igual

Os dois sistemas instalados usam a mesma base tecnológica e os mesmos componentes comuns do projeto:

- Debian Trixie, kernel Debian assinado como fallback, kernel BRASIL 6.18, certificado MOK e ferramenta de cadastro Secure Boot;
- drivers, firmware, microcódigo, Mesa, áudio PipeWire, NetworkManager, Bluetooth, zRAM e perfis de energia;
- APT com fontes Deb822 e verificação de assinatura, pacote de identidade BRASIL e wallpapers compartilhados;
- português do Brasil (pt_BR.UTF-8), teclado ABNT2 e disponibilidade da variante ThinkPad;
- utilitários BRASIL de auditoria de hardware, teste de hardware e relatório de problemas com redator de privacidade;
- serviços comuns do projeto, como a integração de energia do ThinkPad T495 e a política Bluetooth OBEX.

O manifesto de pacotes comuns é build/packages/target-common.list. Ele não contém pacotes KDE. Os componentes de ambiente ficam separados: o KDE vem da imagem KDE Live, e o Xfce vem do pacote brasil-xfce-branding e suas dependências Debian.

## Componentes específicos

No perfil KDE, o KDE Discover continua sendo o centro de programas existente, com o backend Flatpak e integração fwupd. Não é adicionado outro centro de software.

No perfil Xfce, Flatpak e o remoto Flathub podem estar disponíveis para uso pelo terminal, mas não é instalada uma loja gráfica adicional. O gerenciador de login é LightDM com LightDM GTK Greeter. Breeze, ícones Breeze, papel de parede BRASIL e as configurações Xfconf dão ao Xfce a mesma identidade visual, sem instalar Plasma. O pacote também inclui mate-polkit, o agente gráfico PolicyKit recomendado pelo Debian para Xfce, para que operações administrativas em aplicações gráficas possam solicitar autenticação sem instalar o ambiente MATE.

O pacote de serviço de energia T495 é independente de desktop. Seu lançador de configuração específico do KDE continua separado e não faz parte do sistema Xfce. O assistente Secure Boot usa KDialog no KDE e Zenity no Xfce.

## Desempenho e validação

O Xfce é a opção voltada a computadores modestos, mas a escolha do ambiente, por si só, não comprova suporte validado a 4 GB de RAM. Antes de publicar essa capacidade como certificada, o perfil instalado precisa de teste físico com 4 GB: uso ocioso, navegador, vídeo, áudio, rede, suspensão/retomada e atualizações.

Os testes automatizados conferem a ordem dos módulos Calamares, os metadados Debian, a ausência de dependências KDE no manifesto do destino Xfce, o APT e a inclusão do pequeno SquashFS vazio na ISO. Eles não substituem a construção completa da ISO nem os testes físicos de instalação e uso prolongado.
