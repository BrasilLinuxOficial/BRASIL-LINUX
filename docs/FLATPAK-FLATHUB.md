# Flatpak e Flathub

O BRASIL Linux mantém o KDE Discover como seu único centro gráfico de
aplicativos. A imagem inclui o pacote `flatpak` e o backend oficial
`plasma-discover-backend-flatpak`, de modo que o Discover pode apresentar
aplicativos Flatpak junto aos pacotes APT.

O Flathub é pré-configurado como repositório Flatpak **system-wide** para
todos os usuários. A configuração oficial `flathub.flatpakrepo` é obtida
por HTTPS durante a criação da ISO e instalada em
`/etc/flatpak/remotes.d/flathub.flatpakrepo`. O arquivo contém a chave GPG
do próprio repositório; o build valida a URL HTTPS e a presença da chave
antes de aceitar a configuração.

A origem é ativada pelo mecanismo nativo de remotos pré-configurados do
Flatpak. A verificação GPG de metadados e aplicações continua habilitada.
Nenhum aplicativo Flatpak é instalado por padrão, evitando aumentar
desnecessariamente o tamanho da ISO e deixando o usuário escolher o que
precisa pelo Discover.

Para conferir a origem no sistema instalado:

```bash
flatpak remotes --system --show-details
```

O resultado deve incluir o remoto `flathub`. O Discover continua sendo a
interface gráfica usada para pesquisar e instalar aplicativos; não é
adicionado outro centro de software.
