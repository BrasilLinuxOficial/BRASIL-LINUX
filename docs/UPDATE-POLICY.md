# Política de atualizações

## Objetivo

Manter o sistema instalado protegido sem transformar a distribuição em uma plataforma que altera todos os aplicativos e componentes sem decisão do usuário. A automação usa o pacote oficial Debian \`unattended-upgrades\` e fica restrita às atualizações de segurança dos repositórios Debian Trixie.

## O que é automático

Após a instalação pelo Calamares, o pacote brasil-security-updates configura os timers APT do Debian para atualizar as listas e aplicar atualizações de segurança diariamente. O pacote depende de powermgmt-base, que fornece a detecção de alimentação AC usada por OnlyOnACPower. A limpeza automática do cache APT ocorre a cada sete dias.

A lista de origens é explicitamente substituída para aceitar somente:

- \`Debian-Security\` com codename \`trixie\`;
- \`Debian-Security\` com codename \`trixie-security\`.

A política limpa as listas padrão \`Allowed-Origins\` e \`Origins-Pattern\` antes de declarar essas duas origens. Isso evita que uma configuração padrão mais ampla volte a incluir atualizações normais do Debian Stable.

O processo só instala atualizações quando o equipamento está conectado à alimentação elétrica. Em notebooks, atualizações automáticas são adiadas enquanto o computador funciona somente com bateria. Reinicialização automática fica desabilitada; o usuário decide quando reiniciar.

## O que permanece sob controle do usuário

Atualizações regulares do Debian Stable, pacotes do repositório assinado BRASIL Linux, aplicativos Flatpak/Flathub e firmware apresentado pelo plugin fwupd não são instalados por essa política automática. Eles continuam disponíveis pelos meios de atualização do sistema e pela loja GNOME Software, com decisão do usuário.

A política não altera a suite Debian, não migra o sistema para Testing/Unstable, não executa atualização de versão principal e não usa repositórios de terceiros para atualizações automáticas.

## Live, novas instalações e instalações existentes

O pacote unattended-upgrades e powermgmt-base estão disponíveis na imagem para que o Calamares instale as dependências offline. O módulo Calamares executa o helper fornecido pelo pacote brasil-security-updates somente na raiz do sistema instalado, depois de extrair o SquashFS. A sessão Live não recebe os arquivos periódicos.

Instalações anteriores podem receber a mesma política pelo repositório APT assinado, sem reinstalar:

```bash
sudo apt update
sudo apt install brasil-release
```

O pacote brasil-release 1.0.4 depende de brasil-security-updates. O APT instala o pacote de política e suas dependências Debian. O pós-instalação reconhece o BRASIL Linux baseado no Trixie, ignora chroots e sessões Live, e preserva uma desativação explícita de atualizações automáticas. Configurações locais divergentes são mantidas e sinalizadas em vez de sobrescritas silenciosamente.

A remoção do pacote brasil-security-updates retira somente os dois arquivos de configuração que ainda correspondam exatamente aos padrões BRASIL; arquivos que o administrador alterou são preservados.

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

Para desativar a automação, configure `APT::Periodic::Unattended-Upgrade "0";` em `/etc/apt/apt.conf.d/20auto-upgrades` como administrador. O instalador de política não substitui essa escolha explícita em atualizações posteriores. A instalação manual de atualizações permanece disponível pelo APT e pelo GNOME Software.

A política é uma configuração de atualização, não uma certificação completa de hardening. Firewall, AppArmor, serviços ativos e outros controles continuam sujeitos à validação própria do projeto.