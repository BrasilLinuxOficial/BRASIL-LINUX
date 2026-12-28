# Ambientes gráficos do BRASIL Linux

## Dois perfis exclusivos em uma ISO

A ISO principal continua iniciando em uma sessão Live com KDE Plasma. No Calamares, a instalação oferece dois resultados:

- **BRASIL Linux KDE (padrão):** instala o sistema da ISO, com KDE Plasma, SDDM, KDE Discover e seu backend Flatpak. Funciona sem precisar baixar outro ambiente.
- **BRASIL Linux Leve — Xfce (opcional):** exige internet durante a instalação. Ao marcar essa opção, o Calamares instala o perfil Xfce e remove do sistema de destino KDE Plasma, Plasma Welcome, KDE Discover, seus backends, SDDM, KDialog, Konsole e a integração gráfica KDE exclusiva do ThinkPad T495. O gerenciador de login passa a ser LightDM com LightDM GTK Greeter.

Os perfis são **mutuamente exclusivos no sistema instalado**. A seleção Xfce não deixa KDE instalado como segundo ambiente e não oferece troca entre Plasma e Xfce na tela de login. A sessão Live com KDE é apenas o ambiente usado para experimentar a ISO e executar o instalador; ela não determina o ambiente final.

A opção Xfce instala um único pacote de perfil BRASIL Linux através do módulo netinstall do Calamares. Esse pacote declara as dependências Debian do Xfce, LightDM, greeter GTK, Breeze e Zenity. Se a instalação do pacote falhar, o grupo crítico faz o Calamares interromper a instalação em vez de apresentar um sistema incompleto como concluído.

## O que permanece igual

A separação dos desktops não cria duas distribuições nem duas bases diferentes. Ambos os perfis usam a mesma camada de sistema BRASIL Linux:

- Debian Trixie, kernel Debian assinado como opção padrão, kernel BRASIL 6.18, certificado MOK e mecanismo de recuperação;
- microcódigo, firmware, drivers, Mesa, áudio PipeWire, rede, Bluetooth, zRAM, perfis de energia, serviços e configuração APT assinada;
- identificação e marca BRASIL Linux, papel de parede claro/escuro em caminhos compartilhados, utilitários de diagnóstico e relator de problemas;
- português do Brasil (pt_BR.UTF-8), teclado ABNT2 genérico e disponibilidade da variante ThinkPad;
- serviços compartilhados do projeto, incluindo integração de energia do ThinkPad T495 e política Bluetooth OBEX.

A identidade visual é aplicada por pacotes Debian próprios e por configurações nativas de cada desktop. Plasma usa seus mecanismos KDE; Xfce usa Xfconf e LightDM GTK Greeter. Os dois usam as mesmas imagens BRASIL e uma apresentação coordenada com tema e ícones Breeze.

## Componentes exclusivos

No perfil KDE, o KDE Discover continua sendo o centro de programas existente, com suporte Flatpak e integração fwupd. Não é instalado outro centro de programas.

No perfil Xfce, KDE Discover, Plasma, SDDM e KDialog não ficam instalados. O pacote Flatpak e seus componentes de sistema podem permanecer disponíveis, mas esta configuração não adiciona uma segunda loja gráfica. O assistente MOK usa Zenity no Xfce e KDialog no KDE. O serviço de energia do ThinkPad T495 é compartilhado, enquanto seu lançador gráfico permanece apenas no pacote adicional KDE.

O perfil Xfce usa diretamente pacotes Debian do ambiente e não instala a metatarefa task-xfce-desktop. LightDM e seu greeter são declarados explicitamente, evitando instalar uma pilha desktop adicional por meio de uma tarefa genérica.

## Desempenho e validação

O Xfce é a alternativa destinada a computadores modestos, mas a seleção do ambiente, por si só, não comprova suporte a 4 GB de RAM. Antes de publicar essa capacidade como validada, é necessário testar o sistema instalado em hardware real com 4 GB: uso ocioso, navegador, vídeo, áudio, rede, suspensão/retomada e atualizações.

Os testes automatizados verificam a lista de dependências, a exclusividade do perfil, a preservação do kernel e dos serviços comuns, a configuração do LightDM e a reversibilidade dos mecanismos de instalação. Eles não substituem os testes físicos de instalação e uso prolongado.
