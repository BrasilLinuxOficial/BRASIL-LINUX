# Identidade visual do BRASIL Linux

## Wallpapers claros e escuros do KDE Plasma

O pacote único `brasil-wallpaper` fornece duas opções coordenadas para o KDE
Plasma: **BRASIL Linux** (clara, padrão) e **BRASIL Linux — Escuro**. As duas
versões usam imagens JPEG fotográficas em resolução nativa de **1920 × 1080
(16:9)**: a clara para esquemas luminosos e a noturna para esquemas escuros.

Os arquivos-fonte mantidos no repositório são:

- `wallpapers/brasil-wallpaper-claro.jpg`;
- `wallpapers/brasil-wallpaper-escuro.jpg`.

A imagem clara é instalada em
`/usr/share/desktop-base/brasil-theme/wallpaper/contents/images/1920x1080.jpg`.
A imagem escura é instalada em
`/usr/share/wallpapers/BRASIL-Linux-Dark/contents/images/1920x1080.jpg`.
Cada tema inclui o link `default-wallpaper` para sua imagem principal.

A opção clara continua registrada pela alternativa Debian
`desktop-plasma5-wallpaper`. A versão escura é instalada separadamente. Um
sincronizador da sessão Plasma acompanha alterações em `kdeglobals` e no
arquivo de configuração da área de trabalho. Ao detectar uma mudança de
esquema, ele troca a imagem somente quando o wallpaper atualmente selecionado
pertence ao conjunto BRASIL. Assim, o wallpaper passa de claro para escuro e
volta automaticamente conforme o esquema de cores. Imagens escolhidas pelo
usuário fora das pastas BRASIL não são modificadas.

Ao atualizar instalações que ainda apontam para os antigos arquivos vetoriais
BRASIL, o sincronizador migra a seleção para a imagem JPEG correspondente ao
esquema ativo. As antigas imagens SVG permanecem no código-fonte histórico,
mas não são mais incluídas no pacote fotográfico 1.3.0.

A integração usa o mecanismo do Debian Trixie, não uma configuração paralela
do Plasma:

- a opção clara é instalada em
  `/usr/share/desktop-base/brasil-theme/wallpaper`; a escura em
  `/usr/share/wallpapers/BRASIL-Linux-Dark`;
- o pacote registra a pasta clara na alternativa
  `desktop-plasma5-wallpaper`, usada pelo caminho padrão
  `/usr/share/wallpapers/DebianTheme`;
- a prioridade 60 supera a prioridade 50 do tema ativo do `desktop-base`
  quando a alternativa está em modo automático;
- uma seleção manual feita pelo administrador por meio de
  `update-alternatives` não é substituída;
- o sincronizador da sessão só alterna imagens BRASIL e não substitui
  wallpapers personalizados escolhidos pelo usuário;
- ao remover o pacote, a alternativa BRASIL é retirada e o Debian volta a
  selecionar uma alternativa ainda instalada.

O pacote não cria um segundo link para a mesma pasta em
`/usr/share/wallpapers`. Isso evita entradas duplicadas no seletor de papel
de parede do Plasma 6, que indexa caminhos distintos mesmo quando apontam para
a mesma pasta.

O pacote depende de `desktop-base`, `plasma-workspace` e `python3`, é
incluído na imagem live pela receita de pacotes compartilhada e acompanha a
instalação do sistema. A validação cobre os JPEGs, suas dimensões, os metadados
Plasma, os links padrão, o registro da alternativa, a preferência manual, a
reversão, a identificação de esquemas claros/escuros, a migração dos caminhos
SVG antigos e a preservação de wallpapers personalizados.

## Alterações pelo usuário

A imagem é o padrão inicial, não um bloqueio. O usuário pode escolher outro
papel de parede nas Configurações do Sistema do KDE Plasma. O sincronizador
observa a configuração existente, mas não grava preferências próprias em
`~/.config`, não substitui o tema Breeze e não instala um segundo centro de
programas.

## Licença da arte

A arte é fornecida pelo projeto BRASIL Linux. O pacote não presume nem
concede uma licença pública independente para a marca; os direitos e as
autorizações de redistribuição/modificação devem ser definidos pelo titular.
O restante do sistema, incluindo Debian, KDE, firmware, drivers e outros
componentes, mantém suas próprias licenças.
