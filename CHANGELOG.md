# Changelog

Este arquivo registra mudanças do BRASIL-LINUX. As entradas são organizadas por versão e descrevem recursos e alterações perceptíveis para quem utiliza o sistema. Ajustes exclusivos de desenvolvimento e compilação não são apresentados como novidades do sistema instalado.

## BRASIL-LINUX 27 — em preparação

> Esta seção acompanha a migração para a base Linux Mint 27 Xfce. Ela não representa uma versão Beta publicada; os itens devem ser conferidos na ISO final antes de serem movidos para as notas de lançamento definitivas.

### Novidades
- A edição em desenvolvimento passa a utilizar o Linux Mint 27 com ambiente Xfce, mantendo a experiência de área de trabalho do BRASIL-LINUX. A instalação utiliza o instalador fornecido pelo Linux Mint.
- A nova base é o Ubuntu 26.04 LTS, com os repositórios correspondentes do Ubuntu e do Linux Mint.

### Programas e instalação
- A instalação padrão não inclui Snap nem snapd. Os aplicativos continuam podendo ser instalados por pacotes DEB/APT e, quando disponíveis, por Flatpak.
- O repositório APT oficial do Google Chrome é configurado para permitir a instalação do navegador; o Chrome não é obrigatório.
- A edição Xfce preserva os componentes do Linux Mint necessários ao ambiente de trabalho e às ferramentas de atualização.

### Segurança e atualizações
- A configuração de atualizações automáticas de segurança é limitada às origens Ubuntu Security/ESM previstas para esta base. Não configura reinicialização automática.
- A configuração local existente de atualizações automáticas e a opção explícita de desativá-las são preservadas durante a preparação da imagem.

### Estado da versão
- A ISO e o processo de instalação desta migração ainda precisam concluir a validação antes da publicação. Consulte as notas da versão e os resultados de testes antes de utilizar esta seção como descrição de uma versão final.

---

## Histórico — linha Debian 13 Trixie (não representa o produto atual)

> As entradas abaixo documentam versões e componentes da antiga linha Debian. São mantidas apenas para consulta histórica e não descrevem a base, os pacotes ou o estado atual do BRASIL-LINUX 27 Xfce.

### Entradas anteriores
- Inclui o descriptor oficial assinado do Flathub no pacote `brasil-xfce-branding`, para que instalações existentes recebam o catálogo Flatpak ao atualizar pelo APT, sem baixar arquivos durante o postinst; pacote XFCE 1.0.70.
- Completa a Loja de aplicativos também em instalações XFCE já existentes: o pacote de branding passa a instalar explicitamente Flatpak e fwupd (incluindo firmware assinado AMD64), além dos plugins GNOME Software; pacote XFCE 1.0.69.
- Garante nos sistemas novos e existentes a integração completa de armazenamento do Thunar: inclui `thunar-volman`, `gvfs` e `gvfs-backends` como dependências do perfil XFCE, para montagem de mídias, lixeira e acesso a locais/rede; pacote XFCE 1.0.68.
- Garante nas instalações novas e existentes a integração do Thunar com arquivos compactados, incluindo menu de contexto para extrair e criar arquivos compactados; adiciona `thunar-archive-plugin` e `file-roller` às dependências do pacote; versão 1.0.67.
- Adiciona ao Menu BRASIL um acesso direto à **Lixeira** e permite encontrá-la pesquisando por lixeira ou excluídos; pacote XFCE 1.0.66.
- Adiciona ao Menu BRASIL o atalho permanente **Comece aqui**, que reabre o guia inicial a qualquer momento sem depender da primeira sessão; pacote XFCE 1.0.65.
- Adiciona ao Menu BRASIL um atalho **Atualizações** que abre diretamente a área de atualizações da Loja de aplicativos; a busca também reconhece atualizar, atualização e atualizações; pacote XFCE 1.0.64.
- Abre automaticamente o guia “Comece aqui” apenas na primeira sessão de contas novas, sem alterar o início de sessão de utilizadores existentes; permite tentar novamente se o navegador não abrir; pacote XFCE 1.0.63.
- Adiciona acesso direto às configurações de acessibilidade pelo Menu BRASIL e permite encontrá-las pesquisando por “acessibilidade” ou “acessível”; pacote XFCE 1.0.62.
- Facilita a escolha de alto-falantes, fones e microfones: inclui o PulseAudio Volume Control, adiciona o atalho **Som e microfone** e direciona buscas por som, volume, áudio, microfone e dispositivos de saída/entrada; pacote XFCE 1.0.61.
- Facilita o uso de acessórios Bluetooth: inclui o Blueman, adiciona o atalho **Bluetooth** às configurações do Menu BRASIL e reconhece buscas por `bluetooth` e `fone`; pacote XFCE 1.0.60.
- Facilita a configuração de impressoras pelo Menu BRASIL: inclui a ferramenta gráfica do CUPS, adiciona o atalho `Impressoras` e reconhece buscas por `impressora` e `imprimir`; pacote XFCE 1.0.59.
- Torna a ajuda inicial acessível por um ícone permanente no painel; amplia a busca do Menu BRASIL para entender tarefas comuns como Wi-Fi, tela, som, teclado e bateria; adiciona atalhos diretos para configurações de tela e rede; pacote XFCE 1.0.57.
- Configura o Thunar para montar automaticamente unidades USB e mídias removíveis e abrir seu conteúdo, sem executar programas automaticamente; adiciona validação do perfil seguro; pacote XFCE 1.0.58.
- Amplia e adapta a altura do Menu BRASIL às resoluções de 480p a 1440p, aproveitando melhor a área acima do painel sem cobri-lo; acrescenta regressões para telas compactas e comuns; pacote XFCE 1.0.56.
- Distribui o relator gráfico de problemas e seu redator de privacidade pelo pacote APT assinado `brasil-xfce-branding` 1.0.48; instalações XFCE existentes recebem as correções sem reinstalar a ISO. Move os executáveis para `/usr/libexec/brasil-linux` e fornece o comando `/usr/bin/brasil-bug-report`, removendo a cópia direta do relator em `/usr/local` na construção da ISO.
- Distribui a política de atualizações Debian Security pelo novo pacote APT assinado `brasil-security-updates`; `brasil-release 1.0.4` passa a depender dele para migrar instalações existentes sem reinstalação. Requer `powermgmt-base` para detectar alimentação AC, preserva a desativação explícita do administrador e nunca reinicia automaticamente.
- Adiciona unattended-upgrades ao sistema instalado pelo Calamares e aplica atualizações automáticas somente dos repositórios Debian Security; não atualiza automaticamente pacotes Stable gerais, BRASIL/Flathub/fwupd e não reinicia o sistema; a sessão Live permanece sem política periódica ativada.
- Seleciona GNOME Software como loja unificada para usuários iniciantes, com plugins Debian para APT, Flatpak e fwupd; mantém XFCE como único desktop, não instala uma sessão GNOME completa e inclui as dependências no pacote de branding para atualizar instalações existentes; pacote XFCE 1.0.47.
- Restaura a visibilidade dos controles deslizantes de saída e microfone no menu do xfce4-pulseaudio-plugin: define largura mínima e estilos de trilho, preenchimento e alça nos temas BRASIL claro e escuro; pacote XFCE 1.0.46.
- Corrige a permanência do ícone Wi-Fi legado quando o NetworkManager já foi iniciado antes da migração de sessão: encerra somente instâncias `nm-applet` sem `--indicator` e inicia a instância moderna quando necessário, sem duplicar uma instância moderna ativa; pacote XFCE 1.0.45.
- Torna AppIndicator/StatusNotifier o único modo de rede suportado: força `nm-applet --indicator` em perfis existentes, substitui autostarts personalizados/legados, remove backups do applet antigo e apaga entradas do NetworkManager nas listas conhecidas e ocultas da bandeja; pacote XFCE 1.0.44.
- Corrige a remoção de entradas antigas do NetworkManager no XFCE em sessões pt_BR: lê matrizes Xfconf com locale estável, reconhece os rótulos `rede` e `miniaplicativo gerenciador de redes` e oculta apenas os registros legados, preservando o indicador StatusNotifier moderno; pacote XFCE 1.0.42.
- Atualiza `brasil-release` para 1.0.3 e adiciona migração segura das instalações antigas: instala/seleciona o kernel Debian, mantém o kernel BRASIL até o primeiro boot Debian confirmado e só então expurga os pacotes antigos; a remoção da chave MOK no firmware fica sob confirmação explícita do usuário.
- Reforça o contraste WCAG AA nas barras de título GTK e nas decorações Xfwm4 ativas/inativas, melhora a legibilidade dos botões de controle e amplia o foco de teclado dos controles GTK; testes calculam o contraste mínimo de 4,5:1; pacote XFCE 1.0.41.
- Melhora a acessibilidade dos temas claro/escuro: corrige o contraste do título de janelas inativas no modo claro e adiciona realce de foco de teclado nos controles GTK dos dois modos; pacote XFCE 1.0.40.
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

