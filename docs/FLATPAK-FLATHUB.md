# Flatpak e Flathub

O BRASIL Linux mantém o KDE Discover como seu único centro gráfico de
aplicativos. A imagem inclui o pacote \`flatpak\` e o backend oficial
\`plasma-discover-backend-flatpak\`, permitindo pesquisar e instalar aplicativos
Flatpak pela interface que já acompanha o KDE Plasma.

O Flathub é pré-configurado para todos os usuários por meio do arquivo oficial
\`flathub.flatpakrepo\`, instalado em
\`/etc/flatpak/remotes.d/flathub.flatpakrepo\`. Esse é o mecanismo documentado
pelo Flatpak para pré-configurar remotos de sistema em imagens Linux.

Durante a criação da ISO, o arquivo é obtido exclusivamente por HTTPS. O build
confere a seção, o nome Flathub, o endpoint oficial e a chave GPG codificada em
Base64 antes de instalá-lo. A verificação GPG de metadados e aplicativos não é
desativada. O build não executa \`flatpak remote-add\` dentro do chroot: isso
evita inicializar o repositório OSTree antes de o sistema final inicializar.

Nenhum aplicativo Flatpak é instalado por padrão. O usuário escolhe os
aplicativos pelo KDE Discover, que continua sendo o único centro de software.

Depois de iniciar o sistema instalado, o remoto pode ser conferido com:

\`\`\`bash
flatpak remotes --system --show-details
\`\`\`

A saída deve incluir \`flathub\` e a URL \`https://dl.flathub.org/repo/\`.

Referência: [documentação oficial do Flatpak — configuração de remotos](https://docs.flatpak.org/en/latest/flatpak-command-reference.html).
