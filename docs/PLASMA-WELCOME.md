# KDE Plasma Welcome Center no BRASIL Linux

O BRASIL Linux usa o pacote oficial Debian `plasma-welcome` para apresentar
o ambiente no primeiro login. O pacote inclui o aplicativo e o módulo KDED
`kded_plasma-welcome.so`, que o próprio Plasma carrega automaticamente. O
módulo abre o Welcome Center quando o usuário ainda não viu a experiência e
também pode exibir a página de novidades após atualizações relevantes.

O projeto não cria um daemon, serviço systemd ou autostart duplicado. A
personalização da distribuição fica no arquivo:

`/usr/share/plasma/plasma-welcome/intro-customization.desktop`

Esse arquivo fornece a primeira apresentação em inglês e em português
brasileiro, além do endereço da documentação do BRASIL Linux. As demais
páginas, navegação, rede, personalização e gerenciamento de aplicativos
continuam sendo fornecidos e mantidos pelo KDE.

O Welcome Center é traduzido pelo próprio pacote `plasma-welcome`, que
disponibiliza mensagens `pt_BR` no Debian Trixie. As tarefas oficiais de
localização KDE já fazem parte da imagem e definem `pt_BR.UTF-8` como padrão.

O KDE Discover continua sendo o único centro gráfico de aplicativos. A
apresentação explica como usá-lo, mas não instala outra loja nem executa
instalações automáticas.

## Validação da imagem

O teste `scripts/tests/test-plasma-welcome.sh` confere o manifesto, a
personalização pt_BR e a resolução do pacote nos repositórios Debian Trixie.
Durante a build, o sistema verifica o binário, o módulo KDED e o arquivo de
apresentação tanto na raiz de construção quanto no snapshot final usado pelo
Calamares.

## Referências oficiais

- Debian Trixie — pacote `plasma-welcome`:
  https://packages.debian.org/trixie/plasma-welcome
- Lista de arquivos do pacote, incluindo o binário, o módulo KDED e a tradução pt_BR:
  https://packages.debian.org/trixie/amd64/plasma-welcome/filelist
- KDE Plasma Welcome Center — personalização da primeira página e modo Live:
  https://github.com/KDE/plasma-welcome
