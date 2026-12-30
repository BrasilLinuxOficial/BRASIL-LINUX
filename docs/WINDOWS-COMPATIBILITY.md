# Compatibilidade com aplicativos do Windows

O BRASIL Linux integra o Wine fornecido pelo Debian Trixie para tentar executar aplicativos Windows compatíveis, sem exigir que a pessoa abra um terminal.

## Como usar

1. Baixe o instalador ou aplicativo Windows de uma fonte confiável.
2. No Thunar, dê duplo clique no arquivo `.exe` ou `.msi`.
3. Leia o aviso e selecione **Executar** ou **Cancelar**.
4. Se o aplicativo não iniciar, a interface apresenta uma mensagem e os detalhes técnicos retornados pelo Wine.

Arquivos `.msi` são encaminhados ao instalador do Wine (`msiexec`). O sistema não altera permissões do arquivo baixado nem o executa como programa Linux nativo.

## Limites importantes

Wine é uma camada de compatibilidade, não uma instalação completa do Windows nem uma máquina virtual. Compatibilidade varia por aplicativo e versão. Não há garantia de funcionamento para todos os instaladores, jogos ou programas.

A integração inicial prioriza programas Windows de 64 bits em sistemas amd64. Aplicativos de 32 bits podem exigir bibliotecas e configuração multiarch adicionais; esse suporte não deve ser presumido. Programas que dependem de drivers de kernel do Windows, serviços específicos, anti-cheat, componentes DRM, hardware proprietário ou funções não implementadas podem não funcionar.

## Segurança

A caixa de confirmação é intencional. Não execute arquivos recebidos por e-mail, mensagens ou sites desconhecidos. O Wine não é um sandbox: um aplicativo Windows iniciado com a conta do usuário pode acessar os arquivos e recursos dessa conta. Para programas não confiáveis, prefira não executá-los; quando isolamento for essencial, use uma máquina virtual apropriada.

## Origem e manutenção

O pacote `brasil-xfce-branding` recomenda `wine`, e a ISO padrão ativa a instalação de recomendações do APT; assim, o Wine já vem disponível na instalação comum. O Wine não é uma dependência obrigatória do desktop, para que instalações enxutas que desativem recomendações não recebam centenas de megabytes adicionais. No Debian Trixie, somente o pacote `libwine` amd64 ocupa aproximadamente 743 MB instalados e tem cerca de 106 MB para download; o conjunto completo também inclui outras dependências.

O pacote `wine` e suas dependências vêm dos repositórios assinados oficiais do Debian Trixie. O projeto não adiciona repositórios WineHQ de terceiros nem baixa executáveis adicionais durante a primeira execução. O Wine é atualizado pelo APT junto com o sistema.

A associação de arquivos usa os mecanismos XDG de tipos MIME e aplicativos do desktop. A escolha pessoal de aplicativo padrão feita pelo usuário pode prevalecer sobre o padrão do sistema.
