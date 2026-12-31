# Flatpak e Flathub

O BRASIL Linux usa Synaptic como gerenciador gráfico leve para pacotes APT.
Synaptic não gerencia Flatpak. Para não introduzir uma segunda pilha gráfica
(GTK4/libadwaita ou Qt/KDE), o sistema mantém o runtime Flatpak e o remoto
Flathub sem instalar GNOME Software nem KDE Discover. Instalações Flatpak são
feitas pelo comando Flatpak.

O Flathub é pré-configurado para todos os usuários por meio do arquivo oficial
flathub.flatpakrepo, instalado em
/usr/share/flatpak/remotes.d/flathub.flatpakrepo. O Flatpak documenta esse diretório
como mecanismo de pré-configuração estática de remotos system-wide fornecidos
pela distribuição. O diretório /etc/flatpak/remotes.d permanece livre para
substituições administrativas locais.

Durante a criação da ISO, o host do build baixa o descriptor oficial usando
HTTPS com validação TLS normal. A transferência não é executada dentro do
chroot, cujo arquivo de resolução DNS pode estar indisponível durante algumas
fases do live-build. Antes da instalação, o build valida a seção, o nome
Flathub, o endpoint oficial e a chave GPG codificada em Base64. O arquivo é
copiado para a raiz live e sua preservação é comparada byte a byte no snapshot
final da ISO.

A verificação GPG de metadados e aplicativos não é desativada. Nenhum aplicativo
Flatpak é instalado por padrão. Synaptic continua limitado aos pacotes APT; o
Flatpak é uma opção separada para quem precisar de aplicativos distribuídos
pelo Flathub.

Depois de iniciar o sistema instalado, o remoto pode ser conferido com:

    flatpak remotes --system --show-details

A saída deve incluir flathub e a URL https://dl.flathub.org/repo/. Para listar
aplicativos: `flatpak remote-ls --app flathub`. Para instalar: `flatpak install
--user flathub ID_DO_APLICATIVO`.

Referências:
- Flatpak Command Reference: pré-configuração estática em /usr/share/flatpak/remotes.d e /etc/flatpak/remotes.d.
- Flatpak Hosting a Repository: formato .flatpakrepo e inclusão da chave GPG.
