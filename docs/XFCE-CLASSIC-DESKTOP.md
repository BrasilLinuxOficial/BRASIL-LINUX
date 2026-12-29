# BRASIL Linux Clássico — desktop XFCE

## Objetivo

O BRASIL Linux Clássico usa XFCE como ambiente leve e apresenta uma interface familiar de desktop tradicional: painel inferior, lançador de aplicativos à esquerda, tarefas abertas, área de notificação e relógio. A linguagem visual usa tons de azul, detalhes verdes e dourados, bordas suaves e sombras discretas.

A referência é a organização e a facilidade de uso de desktops clássicos. A implementação é original e independente.

## Direitos autorais e licenças

O pacote não inclui marcas, logotipos, símbolos, ícones, sons, papéis de parede, fontes ou arquivos proprietários da Microsoft ou do Windows. O botão do menu usa o emblema vetorial original do BRASIL Linux. A folha GTK e os arquivos de configuração desenvolvidos neste projeto são licenciados sob GPL-3.0-or-later, salvo indicação em contrário.

Os ícones gerais usam o tema Breeze, empacotado pelo Debian e redistribuído sob suas próprias licenças; o BRASIL Linux não reivindica autoria sobre esse conjunto.

## Componentes

- xfce4-panel: painel inferior e lista de janelas.
- xfce4-whiskermenu-plugin: menu de aplicativos com pesquisa.
- xfwm4: decoração e composição de janelas.
- Thunar: gerenciador de arquivos do XFCE.
- Tema GTK BRASIL-Classico: cores e controles originais.
- Emblema brasil-linux-menu.svg: ícone original do botão de menu.

## Configuração por usuário

As configurações padrão são instaladas em /etc/skel, para que novos usuários recebam o perfil na primeira criação. O pacote não substitui arquivos de configuração pertencentes aos pacotes Debian em /etc/xdg.

Alterações que o usuário fizer no próprio perfil permanecem sob controle dele; uma atualização do pacote não deve sobrescrever arquivos em seu diretório pessoal.

## Validação

O teste do pacote verifica o conteúdo do .deb, os caminhos das configurações, o ícone vetorial e a ausência de símbolos ou nomes de marcas Windows no material visual BRASIL. A inspeção visual e os testes de uso devem ser feitos também na sessão Live e numa instalação física.
