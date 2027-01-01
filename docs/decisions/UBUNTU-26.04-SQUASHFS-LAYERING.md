# Ubuntu 26.04: composição das camadas SquashFS no instalador

**Estado:** equivalência da extração sequencial aprovada para as duas camadas da ISO oficial Xubuntu 26.04.1; auditoria pós-build Snap-free validada com fixtures; integração no instalador BRASIL-LINUX ainda pendente.

## Evidência da imagem oficial Xubuntu 26.04.1

O descritor `/casper/install-sources.yaml` identifica `xubuntu-desktop` como fonte padrão, com `type: fsimage-layered` e `path: minimal.standard.squashfs`.

A resolução hierárquica do nome exige estas camadas, nesta ordem lógica:

1. `minimal.squashfs` — base.
2. `minimal.standard.squashfs` — camada desktop sobre a base.

A camada `minimal.standard.live.squashfs` é específica do ambiente Live e não integra a fonte padrão de instalação.

A inspeção automatizada da ISO valida o descritor, a cadeia e a presença dos manifestos. O workflow também monta as imagens reais e compara a extração sequencial do Calamares com a visão OverlayFS do Curtin.

## Diferença semântica entre Curtin e Calamares

A documentação do Curtin define `fsimage-layered` como imagens montadas e sobrepostas em um único diretório, respeitando a hierarquia indicada pelos segmentos separados por pontos no nome do arquivo.

Referência: https://curtin.readthedocs.io/en/stable/topics/config.html#sources

O módulo `unpackfs` do Calamares aceita múltiplas entradas SquashFS e as processa em ordem. Na implementação Python consultada, cada entrada é montada individualmente e seu conteúdo é copiado ao destino com `rsync -aHAXSr --filter=-x trusted.overlay.*`. Isso é uma sequência de cópias, não a visão unificada criada pelo Curtin.

Referências:
- https://github.com/calamares/calamares/blob/calamares/src/modules/unpackfs/unpackfs.conf
- https://github.com/calamares/calamares/blob/calamares/src/modules/unpackfs/main.py

A equivalência não deve ser presumida apenas pela documentação. Ela foi medida com os arquivos reais da ISO oficial, conforme o teste abaixo. O resultado permite usar a sequência base seguida da camada desktop para esta cadeia específica, sob os atributos efetivamente comparados; não é uma garantia universal para outras imagens ou outras cadeias.

## Decisão

- Não configurar ainda duas entradas SquashFS sequenciais no Calamares.
- Não usar `minimal.standard.live.squashfs` como camada do sistema instalado.
- Não gerar uma configuração final de instalação até haver comparação reproduzível da árvore resultante.
- Manter a validação estrutural da ISO como pré-requisito, sem tratá-la como prova de instalação.

## Teste de equivalência obrigatório

O código real do Curtin em `curtin/commands/extract.py` confirma que as camadas são montadas como SquashFS somente de leitura. Para mais de uma imagem, ele monta OverlayFS sem camada gravável, com `lowerdir` na ordem inversa da cadeia descoberta: camada desktop primeiro, base depois. Em seguida, copia a visão unificada com rsync.

Referência de implementação: https://github.com/canonical/curtin/blob/master/curtin/commands/extract.py

O teste automatizado reproduz as duas rotas com os arquivos reais da ISO oficial:

1. Monta `minimal.squashfs` e `minimal.standard.squashfs` como SquashFS somente de leitura.
2. Monta uma visão OverlayFS somente com `lowerdir=minimal.standard:minimal`, como Curtin.
3. Copia a visão unificada para uma árvore de referência.
4. Copia a base e depois a camada desktop para uma segunda árvore, usando os argumentos de rsync do Calamares.
5. Compara a árvore resultante com rsync em modo dry-run, incluindo conteúdo, caminhos, links, hardlinks, permissões, proprietários, ACLs e xattrs.

O workflow baixa e verifica a ISO por SHA-256, extrai as duas imagens e executa o teste como root. **Resultado real:** execução [#6](https://github.com/BrasilLinuxOficial/BRASIL-LINUX/actions/runs/53168665076), commit `28ba9f2c0f0bc43cd2e28d7dd18e3e510f13867e`, concluída com sucesso em 1º de janeiro de 2027. O log terminou com `OK: extração sequencial equivalente à visão em camadas nos atributos verificados.` Assim, para esta ISO e esta cadeia, a sequência de cópias base → desktop passou na comparação.

Se a extração sequencial não for equivalente, avaliar um módulo/hook próprio que copie a visão OverlayFS já composta ou uma imagem achatada produzida no build. A solução escolhida também deverá ser testada com os arquivos reais da ISO.

## Limite desta decisão

O teste automatizado foi adicionado ao workflow de inspeção, mas seu resultado ainda depende da execução no GitHub Actions. A aprovação do teste não habilita automaticamente o instalador BRASIL-LINUX: o teste usa as imagens upstream Xubuntu, não a imagem final produzida pela receita BRASIL-LINUX. Também não valida o caminho de origem, a configuração `unpackfs` efetivamente instalada, a instalação em disco, o boot ou a política Snap-free. A ISO upstream inspecionada contém referências a pacotes como `firefox` e `gir1.2-snapd-2` no manifesto desktop; portanto, suas SquashFS não podem ser reutilizadas como rootfs final da distro. A integração deve consumir a imagem BRASIL-LINUX produzida pelo nosso build e manter a auditoria Snap-free. A comparação verifica a árvore visível e metadados suportados pelo rsync; não substitui um teste de instalação/boot.


## Próximo bloqueio de integração

A configuração atual em `build/installer/unpackfs-profiles.conf` aponta para `/run/calamares/selected-rootfs.squashfs`, enquanto `scripts/prepare-calamares-target.sh` procura `live/filesystem.squashfs` em caminhos próprios de outro fluxo Live. A imagem Ubuntu gerada por `livecd-rootfs` usa a estrutura Casper (`/casper`), com descritor `install-sources.yaml` e camadas nomeadas; portanto, esses caminhos não devem ser reutilizados sem adaptação. Antes de habilitar Calamares na branch Ubuntu, é necessário confirmar a estrutura exata do rootfs BRASIL gerado, selecionar a fonte instalável correta e garantir que o módulo `unpackfs` receba as camadas corretas em ordem base → desktop, sem incluir camada exclusiva do Live. O teste com a ISO oficial é um teste de semântica de cópia, não substitui essa integração.


## Auditoria pós-build das camadas Casper (Snap-free)

Foi adicionado `build/ubuntu-26.04/scripts/audit-casper-layers.py` para inspecionar cada SquashFS que será distribuído. O utilitário extrai cada camada com `unsquashfs` para diretório temporário e reutiliza a auditoria de rootfs Snap-free, verificando pacotes instalados, caminhos de runtime, serviços/configurações e listas geradas. Cada camada deve ser passada explicitamente como `--layer NOME=ARQUIVO`; uma imagem ausente, inválida ou com resíduos Snap bloqueia a execução.

O workflow de validação recebeu um teste com um extrator simulado: duas camadas limpas devem passar, e uma camada contendo o pacote `snapd` deve falhar. A validação foi concluída com sucesso no workflow [#64](https://github.com/BrasilLinuxOficial/BRASIL-LINUX/actions/runs/53171913115), commit `b16ebc00728a4bdd1d7feca6ce2baf4c267f3904`, em 1º de janeiro de 2027. O job passou pelos testes de auditoria Snap-free de rootfs e de cada camada Casper, disponibilidade dos pacotes, configuração APT do Chrome oficial, multiverse, inspeção estrutural, comandos xorriso, entrypoints do livecd-rootfs e receita nativa `--configure-only`. O teste das camadas usa imagens fixture e extrator simulado; valida a lógica da barreira, não uma imagem BRASIL real. Esta ferramenta ainda não foi conectada a uma ISO BRASIL-LINUX porque a receita ainda não produziu as imagens Casper finais. Ela é uma barreira pós-build, não uma evidência de que as camadas atuais estejam limpas.


## Auditoria da ISO Casper após a geração

A receita nativa agora executa `build/ubuntu-26.04/scripts/audit-casper-iso.py` para cada arquivo `livecd.xubuntu.iso*` produzido pelo `livecd-rootfs`. O auditor lista todos os arquivos `.squashfs` em `/casper` com xorriso, extrai cada imagem para diretório temporário e aplica a mesma auditoria Snap-free usada no teste isolado de camadas. Falha de listagem, extração, ausência de camadas ou resíduo Snap bloqueia o build.

O workflow `validate-ubuntu-26.04.yml` também testa a integração com ferramentas simuladas: uma ISO fixture com duas camadas limpas deve passar; se o extrator reportar `snapd` instalado em uma camada, a auditoria da ISO deve falhar. Esse teste valida a lógica do gate, não uma ISO BRASIL-LINUX real.

**Estado da integração:** a barreira foi conectada ao caminho de build, mas ainda não foi exercitada contra uma ISO produzida pelo builder Ubuntu 26.04. A próxima validação necessária é executar o build completo em ambiente Ubuntu compatível, inspecionar o layout Casper efetivo e confirmar que todas as camadas distribuíveis são reconhecidas e aprovadas.


## Adaptação inicial do helper Calamares para Casper (2027-01-01)

O helper `scripts/prepare-calamares-target.sh` deixou de procurar somente o caminho Debian Live `live/filesystem.squashfs`. Na branch Ubuntu ele agora procura `/casper/install-sources.yaml`, exige a fonte `fsimage-layered` com `path: minimal.standard.squashfs`, valida as duas imagens e cria links temporários para `minimal.squashfs` e `minimal.standard.squashfs`. O helper não seleciona `minimal.standard.live.squashfs`.

A configuração `build/installer/unpackfs-profiles.conf` agora declara duas entradas SquashFS em ordem base → desktop. O helper de limpeza remove apenas os dois links temporários e confirma que apontam para as camadas esperadas na mídia Casper.

**Limite importante:** isto corrige a resolução de origem e a configuração do módulo, mas ainda não habilita nem comprova a instalação Ubuntu. A receita `build/ubuntu-26.04/build-xubuntu.sh` ainda não injeta/ativa as configurações Calamares no rootfs final; a integração dos módulos, da sequência de execução e das configurações específicas Ubuntu continua pendente. O workflow atual não produziu uma ISO BRASIL-LINUX validada para instalação. Não declarar Calamares funcional até integrar essas configurações ao rootfs Casper, executar a auditoria Snap-free e testar instalação/boot em VM.
