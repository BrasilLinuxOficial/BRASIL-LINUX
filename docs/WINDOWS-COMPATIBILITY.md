# Compatibilidade com aplicativos Windows

O BRASIL-LINUX 27 Xfce é uma distribuição Linux Mint/Ubuntu. Alguns aplicativos desenvolvidos para Windows podem funcionar por meio do Wine, mas a compatibilidade não é garantida e varia conforme o programa, suas dependências e o hardware.

O Wine não faz parte do conjunto obrigatório da ISO. Quando a integração opcional estiver disponível, o usuário poderá solicitar a instalação por meio das ferramentas gráficas do sistema e dos repositórios APT configurados. Não baixe instaladores aleatórios nem execute scripts de origem desconhecida.

## Limitações

- Nem todo programa Windows funciona no Wine.
- Drivers Windows, serviços de kernel e componentes que exigem integração profunda com o Windows normalmente não são compatíveis.
- Jogos podem exigir bibliotecas adicionais, Vulkan e configuração específica.
- Aplicativos que armazenam dados importantes devem ser testados com cópias de segurança antes do uso.

## Segurança

Instale o Wine apenas a partir de fontes APT aprovadas e assinadas. Não adicione repositórios de terceiros sem avaliação. Arquivos executáveis recebidos por e-mail ou baixados da internet devem ser tratados como potencialmente perigosos mesmo quando executados pelo Wine.
