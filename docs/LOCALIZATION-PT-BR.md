# Localização — português do Brasil

O BRASIL-LINUX 27 Xfce utiliza os mecanismos de idioma e teclado do Linux Mint 27. Durante a instalação, o Live Installer permite selecionar idioma, fuso horário e layout de teclado. A escolha feita no instalador é aplicada ao sistema instalado.

## Português do Brasil

Selecione **Português (Brasil)** no instalador para utilizar a interface e os formatos regionais em português quando houver tradução disponível. Aplicativos de terceiros, páginas web e conteúdo sem tradução publicada podem continuar aparecendo em outro idioma.

O sistema utiliza os componentes de localização disponibilizados pela base Linux Mint/Ubuntu. A ISO não usa mais a antiga configuração Debian Live/Calamares nem uma receita separada de localização para uma segunda distribuição.

## Teclado ABNT2 e ThinkPad

Para teclados brasileiros comuns, selecione **Português (Brasil)** com a variante ABNT2. Em teclados ThinkPad brasileiros, a variante **Português (Brasil, IBM/Lenovo ThinkPad)** pode ser escolhida quando disponibilizada pelo XKB instalado.

A variante ThinkPad não deve ser forçada globalmente: modelos T495 podem ter teclado ABNT2, ANSI ou layouts de outros países. Escolha a variante correspondente às teclas físicas do equipamento.

Para revisar ou alterar o layout após a instalação, abra as configurações de teclado do Xfce e confira o modelo, layout e variante selecionados. Não altere opções XKB avançadas sem necessidade; elas podem modificar atalhos e teclas de terceiro nível.

## Verificação

Depois da instalação, confira o idioma da sessão e o layout selecionado nas configurações do Xfce. Para diagnóstico, os comandos abaixo mostram a configuração de locale e a lista de layouts do XKB:

```bash
locale
localectl status
setxkbmap -query
```

A saída de `localectl` pode variar conforme o modo de sessão e os serviços ativos. A interface de configurações do Xfce é a referência para alterações do teclado na sessão gráfica.

## Referências

- Documentação do Linux Mint: https://linuxmint.com/documentation.php
- X Keyboard Extension (XKB): https://www.x.org/wiki/XKB/
