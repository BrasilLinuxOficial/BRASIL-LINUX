# Política de atualizações

## Objetivo

Manter o sistema instalado protegido sem transformar a distribuição em uma plataforma que altera todos os aplicativos e componentes sem decisão do usuário. A automação usa o pacote oficial Debian \`unattended-upgrades\` e fica restrita às atualizações de segurança dos repositórios Debian Trixie.

## O que é automático

Após a instalação pelo Calamares, o sistema configura os timers APT do Debian para atualizar as listas, baixar pacotes elegíveis e aplicar atualizações de segurança diariamente. A limpeza automática do cache APT ocorre a cada sete dias.

A lista de origens é explicitamente substituída para aceitar somente:

- \`Debian-Security\` com codename \`trixie\`;
- \`Debian-Security\` com codename \`trixie-security\`.

A política limpa as listas padrão \`Allowed-Origins\` e \`Origins-Pattern\` antes de declarar essas duas origens. Isso evita que uma configuração padrão mais ampla volte a incluir atualizações normais do Debian Stable.

O processo só instala atualizações quando o equipamento está conectado à alimentação elétrica. Em notebooks, atualizações automáticas são adiadas enquanto o computador funciona somente com bateria. Reinicialização automática fica desabilitada; o usuário decide quando reiniciar.

## O que permanece sob controle do usuário

Atualizações regulares do Debian Stable, pacotes do repositório assinado BRASIL Linux, aplicativos Flatpak/Flathub e firmware apresentado pelo plugin fwupd não são instalados por essa política automática. Eles continuam disponíveis pelos meios de atualização do sistema e pela loja GNOME Software, com decisão do usuário.

A política não altera a suite Debian, não migra o sistema para Testing/Unstable, não executa atualização de versão principal e não usa repositórios de terceiros para atualizações automáticas.

## Live e instalação

O pacote \`unattended-upgrades\` está disponível na imagem para que o Calamares possa instalá-lo offline junto com o restante do sistema. A configuração periódica não é ativada na sessão Live. O módulo Calamares aplica os arquivos de política somente na raiz do sistema instalado, depois de extrair o SquashFS. Assim, a sessão temporária do pendrive não inicia downloads automáticos de atualização.

## Verificação e diagnóstico

Consulte os timers:

\`\`\`bash
systemctl list-timers apt-daily.timer apt-daily-upgrade.timer
\`\`\`

Inspecione a política efetiva:

\`\`\`bash
apt-config dump | grep -E 'APT::Periodic|Unattended-Upgrade::'
\`\`\`

Simule uma rodada sem instalar pacotes:

\`\`\`bash
sudo unattended-upgrade --dry-run --debug
\`\`\`

Os registros ficam em \`/var/log/unattended-upgrades/\`. Para investigar o serviço:

\`\`\`bash
journalctl -u apt-daily-upgrade.service
\`\`\`

Para desativar a automação, edite \`/etc/apt/apt.conf.d/20auto-upgrades\` como administrador e altere os valores de \`Update-Package-Lists\`, \`Download-Upgradeable-Packages\` e \`Unattended-Upgrade\` para \`"0"\`. A instalação manual de atualizações permanece disponível pelo APT e pelo GNOME Software.

A política é uma configuração de atualização, não uma certificação completa de hardening. Firewall, AppArmor, serviços ativos e outros controles continuam sujeitos à validação própria do projeto.