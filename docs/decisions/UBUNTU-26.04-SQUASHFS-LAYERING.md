# Ubuntu 26.04: composição das camadas SquashFS no instalador

**Estado:** decisão técnica provisória; implementação do instalador bloqueada até teste de equivalência.

## Evidência da imagem oficial Xubuntu 26.04.1

O descritor `/casper/install-sources.yaml` identifica `xubuntu-desktop` como fonte padrão, com `type: fsimage-layered` e `path: minimal.standard.squashfs`.

A resolução hierárquica do nome exige estas camadas, nesta ordem lógica:

1. `minimal.squashfs` — base.
2. `minimal.standard.squashfs` — camada desktop sobre a base.

A camada `minimal.standard.live.squashfs` é específica do ambiente Live e não integra a fonte padrão de instalação.

A inspeção automatizada da ISO valida o descritor, a cadeia e a presença dos manifestos. Ela não monta as imagens nem prova que um método alternativo de extração produz a mesma árvore.

## Diferença semântica entre Curtin e Calamares

A documentação do Curtin define `fsimage-layered` como imagens montadas e sobrepostas em um único diretório, respeitando a hierarquia indicada pelos segmentos separados por pontos no nome do arquivo.

Referência: https://curtin.readthedocs.io/en/stable/topics/config.html#sources

O módulo `unpackfs` do Calamares aceita múltiplas entradas SquashFS e as processa em ordem. Na implementação Python consultada, cada entrada é montada individualmente e seu conteúdo é copiado ao destino com `rsync -aHAXSr --filter=-x trusted.overlay.*`. Isso é uma sequência de cópias, não a visão unificada criada pelo Curtin.

Referências:
- https://github.com/calamares/calamares/blob/calamares/src/modules/unpackfs/unpackfs.conf
- https://github.com/calamares/calamares/blob/calamares/src/modules/unpackfs/main.py

Portanto, configurar duas entradas SquashFS no `unpackfs` **não está aprovado** como substituto de `fsimage-layered`. A cópia sequencial pode não reproduzir corretamente ocultação de arquivos, whiteouts, metadados e atributos estendidos da composição overlay. A opção `-A` do rsync preserva ACLs e `-X` preserva xattrs, mas isso, isoladamente, não implementa a semântica de união do OverlayFS.

## Decisão

- Não configurar ainda duas entradas SquashFS sequenciais no Calamares.
- Não usar `minimal.standard.live.squashfs` como camada do sistema instalado.
- Não gerar uma configuração final de instalação até haver comparação reproduzível da árvore resultante.
- Manter a validação estrutural da ISO como pré-requisito, sem tratá-la como prova de instalação.

## Teste de equivalência obrigatório

O código real do Curtin em `curtin/commands/extract.py` confirma que as camadas são montadas como SquashFS somente de leitura. Para mais de uma imagem, ele monta OverlayFS sem camada gravável, com `lowerdir` na ordem inversa da cadeia descoberta: camada desktop primeiro, base depois. Em seguida, copia a visão unificada com rsync.

Referência de implementação: https://github.com/canonical/curtin/blob/master/curtin/commands/extract.py

O teste automatizado agora reproduz as duas rotas com os arquivos reais da ISO oficial:

1. Monta `minimal.squashfs` e `minimal.standard.squashfs` como SquashFS somente de leitura.
2. Monta uma visão OverlayFS somente com `lowerdir=minimal.standard:minimal`, como Curtin.
3. Copia a visão unificada para uma árvore de referência.
4. Copia a base e depois a camada desktop para uma segunda árvore, usando os argumentos de rsync do Calamares.
5. Compara a árvore resultante com rsync em modo dry-run, incluindo conteúdo, caminhos, links, hardlinks, permissões, proprietários, ACLs e xattrs.

O workflow baixa e verifica a ISO por SHA-256, extrai as duas imagens e executa o teste como root. Uma divergência falha o job; nenhuma configuração do instalador é aprovada automaticamente.

Se a extração sequencial não for equivalente, avaliar um módulo/hook próprio que copie a visão OverlayFS já composta ou uma imagem achatada produzida no build. A solução escolhida também deverá ser testada com os arquivos reais da ISO.

## Limite desta decisão

O teste automatizado foi adicionado ao workflow de inspeção, mas seu resultado ainda depende da execução no GitHub Actions. Até aprovação desse teste, nenhuma instalação Calamares Ubuntu foi habilitada. A comparação verifica a árvore visível e metadados suportados pelo rsync; não substitui um teste de instalação/boot.
