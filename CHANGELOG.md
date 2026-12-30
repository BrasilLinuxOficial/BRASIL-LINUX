# Changelog

## Unreleased
- Substitui os arcos do indicador Wi-Fi por quatro barras verticais progressivas: os cinco níveis acendem de zero a quatro barras e mantêm as barras inativas em cinza, com arte idêntica nos nomes regulares e simbólicos; pacote XFCE 1.0.39.
- Elimina ícones Wi-Fi duplicados após a migração para StatusNotifier: remove de `known-legacy-items` também o registro legado genérico `network`, move os demais registros NetworkManager para `hidden-legacy-items` e preserva os outros ícones; pacote XFCE 1.0.38.
- Corrige o ícone Wi-Fi espremido e desalinhado: fornece SVG fixo 24×24 com margens, remove a transformação CSS que cortava o glifo e usa `icon-size=0`, `size-max=24` e ícones regulares no Status Tray; migração preserva preferências explícitas; pacote XFCE 1.0.37.
- Move o nm-applet do ícone legado GtkStatusIcon para StatusNotifier via sobreposição XDG por usuário, com glifo ampliado e alinhado verticalmente na bandeja; mantém intacto o autostart pertencente ao Debian; pacote XFCE 1.0.36.
- Uniformiza o grupo de indicadores à direita: bandeja XFCE com células quadradas, uma linha e ícones de 24 px; ajusta os glifos de áudio e bateria para a mesma escala visual; pacote XFCE 1.0.35.
- Corrige o contraste do ícone Wi-Fi do NetworkManager na bandeja XFCE, fornecendo os nomes regulares e simbólicos `nm-signal-*` para os cinco níveis de sinal; pacote XFCE 1.0.34.
- Faz o Menu BRASIL acompanhar em tempo real a troca do tema GTK3 claro/escuro, mesmo quando sua janela é reutilizada pelo processo da aplicação; pacote XFCE 1.0.33.
- Corrige a pesquisa do Menu BRASIL com correspondência por palavras completas e sem distinção de acentos, evitando falsos resultados como “tema” encontrando “sistema”; pacote XFCE 1.0.32.
- Melhora o contraste dos nomes dos ícones na área de trabalho, com texto branco sombreado e realce azul na seleção; remove propriedades GTK obsoletas que geravam avisos no daemon de notificações; pacote XFCE 1.0.31.
- Personaliza as notificações do XFCE para os temas claro e escuro, mantendo o xfce4-notifyd padrão com balões, ações e barras de progresso coordenados; pacote XFCE 1.0.30.
- Uniformiza menus de contexto e caixas de mensagem GTK, com estados de navegação, separadores e botões distintos para confirmar ou executar ações destrutivas; pacote XFCE 1.0.29.
- Refina a barra de tarefas do XFCE com estados próprios para janelas normais, em foco, sob o cursor e pressionadas; preserva a luminosidade dos ícones minimizados e amplia os títulos no menu de janelas agrupadas; pacote XFCE 1.0.28.
- Reorganiza o Menu BRASIL em duas colunas no padrão clássico: programas à esquerda, perfil e atalhos à direita, pesquisa e desligamento na base; pacote XFCE 1.0.27.
- Exibe as contas disponíveis no LightDM para evitar confusão entre nome completo e nome de login; pacote XFCE 1.0.26.
- Configura o Thunar com trilha de pastas, painel lateral, lista detalhada, barra de status e confirmação da lixeira; pacote XFCE 1.0.25.
- Introduz o tema de ícones BRASIL para pastas, locais e dispositivos, com fallback Breeze e migração que preserva temas personalizados; pacote XFCE 1.0.24.
- Refina botões de controle das titlebars GTK e unifica visualmente a bandeja do painel; pacote XFCE 1.0.23.
- Faz o Menu BRASIL fechar após perder o foco, com atraso e proteção contra a transição inicial do painel e submenus; pacote XFCE 1.0.22.
- Corrige a abertura do Menu BRASIL ao ignorar entradas .desktop inválidas durante a enumeração de aplicativos; pacote XFCE 1.0.21.
- Rebatiza a distribuição como BRASIL Linux; adiciona identidade `brasil-release` preservando a base Debian.
- Atualiza os rótulos da ISO, nomes dos aplicativos e textos de diagnóstico para BRASIL.
- Restringe o build privilegiado da ISO a main; checkout do CI não persiste credenciais Git.
- Aplica política APT estrita às chamadas internas do live-build.
- Inclui microcódigo AMD e firmware Intel/Realtek de rede na imagem live.
- Inclui auditoria geral de hardware na ISO e fortalece criação privada de relatórios.
- Criado planejamento mestre e documentação técnica.
- Adicionado scaffold inicial para Debian Live Build e GitHub Actions.
