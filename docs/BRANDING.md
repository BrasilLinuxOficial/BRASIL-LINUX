# Identidade visual do BRASIL Linux

## Wallpapers claros e escuros do KDE Plasma

O pacote único `brasil-wallpaper` fornece duas opções coordenadas para o KDE
Plasma: **BRASIL Linux** (clara, padrão) e **BRASIL Linux — Escuro**. Ambas
usam SVGs vetoriais por resolução e proporção, mantendo o desenho nítido sem
esticar o logotipo nem depender de recorte genérico.

O mascote foi redesenhado como um pinguim frontal, simétrico e de anatomia
simples: corpo único, barriga branca contínua, olhos alinhados, bico central,
duas nadadeiras laterais e dois pés visíveis. O novo desenho elimina as formas
assimétricas e sobrepostas da arte anterior.

A opção clara continua registrada pela alternativa Debian
`desktop-plasma5-wallpaper`. A versão escura é instalada separadamente em
`/usr/share/wallpapers/BRASIL-Linux-Dark`. Um sincronizador da sessão Plasma
acompanha alterações em `kdeglobals` e no arquivo de configuração da área de
trabalho. Ao detectar uma mudança de esquema, ele troca a imagem somente
quando o wallpaper atualmente selecionado pertence ao conjunto BRASIL. Assim,
o wallpaper passa de claro para escuro e volta automaticamente conforme o
esquema de cores. Imagens escolhidas pelo usuário fora das pastas BRASIL não
são modificadas.

Resoluções incluídas em cada tema:
- 16:9: 1920 × 1080, 2560 × 1440, 3840 × 2160 e 7680 × 4320;
- 16:10: 3840 × 2400;
- 3:2: 3840 × 2560;
- 4:3: 3840 × 2880;
- ultrawide 21:9: 5120 × 2160;
- super ultrawide 32:9: 7680 × 2160;
- retrato 9:16: 2160 × 3840.

Cada variante mantém o emblema e as inscrições centralizados, com fundo
vetorial adaptado à proporção. Novas resoluções podem ser acrescentadas
seguindo o padrão de nome `<largura>x<altura>.svg` em
`contents/images/`.

A integração usa o mecanismo do Debian Trixie, não uma configuração paralela
do Plasma:

- a opção clara é instalada em
  `/usr/share/desktop-base/brasil-theme/wallpaper`; a escura em
  `/usr/share/wallpapers/BRASIL-Linux-Dark`;
- o pacote registra essa pasta na alternativa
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
`/usr/share/wallpapers`. Isso evita entradas duplicadas no seletor de
papel de parede do Plasma 6, que indexa caminhos distintos mesmo quando
apontam para a mesma pasta.

O pacote depende de `desktop-base`, `plasma-workspace` e `python3`, é
incluído na imagem live pela receita de pacotes compartilhada e acompanha a
instalação do sistema. A validação cobre o registro da alternativa, a
preferência manual, a reversão, a identificação de esquemas claros/escuros e
a preservação de wallpapers personalizados.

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
