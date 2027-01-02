# Flatpak e Flathub

O BRASIL-LINUX 27 Xfce inclui Flatpak e configura o remoto Flathub para disponibilizar aplicativos que não estejam nos repositórios APT. O Gerenciador de Aplicativos do Linux Mint oferece a interface gráfica para pesquisar e instalar aplicativos compatíveis. Não é necessário instalar uma segunda loja.

## Configuração do Flathub

O remoto é pré-configurado para todos os usuários por meio do descriptor oficial:

`/usr/share/flatpak/remotes.d/flathub.flatpakrepo`

O arquivo é fornecido pela imagem e permite que o Flatpak configure o remoto do sistema. O diretório `/etc/flatpak/remotes.d` continua disponível para ajustes administrativos locais.

Durante a construção da ISO, o processo de build obtém o descriptor oficial usando HTTPS com validação TLS normal. Antes de incluí-lo na imagem, valida o nome do remoto, o endpoint oficial e a chave GPG codificada no descriptor. O arquivo é então incluído no sistema Live e sua presença é verificada na imagem final.

A verificação GPG de metadados e aplicativos não é desativada. Nenhum aplicativo Flatpak de terceiros é instalado por padrão.

## Utilização

Depois de iniciar o sistema instalado, o usuário pode abrir o Gerenciador de Aplicativos do Mint e procurar aplicativos Flatpak disponíveis. Também é possível consultar os remotos configurados pelo terminal:

```bash
flatpak remotes --system --show-details
```

A saída deve incluir o remoto `flathub` e o endereço `https://dl.flathub.org/repo/`.

Flatpak e APT são formatos e fontes distintos. Aplicativos Flatpak são atualizados pelo Flatpak/Gerenciador de Aplicativos; pacotes DEB e componentes do sistema são atualizados pelo APT e pelo Gerenciador de Atualizações do Mint.

## Política do produto

- Flatpak/Flathub fazem parte da experiência de aplicativos do BRASIL-LINUX.
- Aplicativos Flatpak não são instalados em massa por padrão.
- A verificação de assinaturas GPG permanece habilitada.
- Snap/snapd não deve ser instalado nem adicionado à ISO.

Referências:
- Documentação oficial do Flatpak sobre configuração de remotos do sistema.
- Documentação oficial do Flathub sobre o descriptor `.flatpakrepo` e assinatura GPG.
