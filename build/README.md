# Configuração de build

Os arquivos em packages/ são listas para live-build. A disponibilidade depende dos componentes APT habilitados e da suite Debian. A ISO usa main/contrib/non-free/non-free-firmware nas fontes Debian e inclui firmware redistribuível para hardware comum. Isso amplia a cobertura, mas não garante todo firmware especializado. A política de licenças e redistribuição deve ser revisada antes de cada release.

## Ambiente Live e perfis instalados

A ISO principal sempre inicia no **KDE Plasma Live**. O pendrive contém a imagem live/filesystem.squashfs com Plasma, SDDM e KDE Discover, usada para experimentar o sistema e executar o Calamares.

No Calamares, a pessoa escolhe um dos dois perfis:

- **KDE Plasma (padrão):** o instalador copia a imagem Live KDE para o destino. É o caminho offline.
- **Xfce Leve (opcional):** o helper executa debootstrap Debian Trixie na partição de destino e instala a base comum e o Xfce por APT, usando as fontes Deb822 assinadas do Debian e do repositório BRASIL Linux.

O perfil Xfce **não instala KDE no destino e não faz purga posterior de Plasma**. O manifesto build/packages/target-common.list contém a base comum, sem metapacotes KDE. O pacote brasil-xfce-branding adiciona Xfce, LightDM, LightDM GTK Greeter, Breeze, Zenity, o agente PolicyKit mate-polkit e a configuração Xfconf; mate-polkit é instalado como um componente de autenticação, não como o ambiente MATE. O helper também aplica locale PT-BR/ABNT2 e configura o remoto oficial Flathub; não instala KDE Discover ou outro centro de software gráfico.

A ISO contém apenas um SquashFS vazio muito pequeno para o caminho Xfce, usado pelo módulo unpackfs como operação sem cópia de um sistema completo. Não há uma segunda imagem de sistema Xfce incorporada. O desktop é baixado durante a instalação via APT, somente quando escolhido.

## Identidade e serviços compartilhados

Os dois perfis utilizam a mesma identidade BRASIL Linux, wallpapers, idioma, teclado, kernel Debian e BRASIL, firmware, drivers, APT, utilitários de diagnóstico, Bluetooth e serviços de energia. A configuração de cada desktop usa mecanismos nativos: KDE Plasma no perfil KDE e Xfconf/LightDM no perfil Xfce.

O KDE Discover existente permanece exclusivo do perfil KDE, com os backends Flatpak e fwupd. O serviço de energia T495 não depende de Plasma; seu lançador gráfico KDE está em um pacote separado. O assistente MOK oferece KDialog no KDE e Zenity no Xfce.

A ISO usa português do Brasil (pt_BR.UTF-8) e ABNT2 genérico (pc105, br, abnt2). A variante XKB br(thinkpad) permanece disponível para seleção quando o teclado físico de um ThinkPad exigir esse mapeamento.

## Validação

O teste automatizado valida a ordem packagechooser → shellprocess → unpackfs → packages do Calamares, a configuração APT assinada, as dependências Debian do Xfce e a ausência de pacotes KDE no manifesto do destino. Isso não substitui um build completo da ISO, nem a instalação e validação do perfil Xfce em hardware físico.
