# Política de atualizações

## Objetivo

Manter o sistema instalado protegido sem transformar o BRASIL Linux em uma plataforma que altera todos os aplicativos e componentes sem decisão do usuário. A automação usa o mecanismo oficial Debian `unattended-upgrades` e se limita às origens de segurança do Debian 13 Trixie.

## O que é automático

O pacote `brasil-security-updates` configura o APT para atualizar as listas de pacotes e instalar correções de segurança elegíveis diariamente. O cache é limpo a cada sete dias. Não há pré-download de todos os pacotes atualizáveis.

A política efetiva aceita somente estas duas origens assinadas:

- `origin=Debian,codename=trixie,label=Debian-Security`;
- `origin=Debian,codename=trixie-security,label=Debian-Security`.

Os padrões mais amplos do Debian são limpos antes de declarar as origens permitidas. A validação considera todos os fragmentos APT existentes, inclusive arquivos locais carregados depois da política BRASIL. Se outra configuração ampliar as origens permitidas, o helper não ativa atualizações periódicas.

O pacote depende de `powermgmt-base`, que fornece `on_ac_power` para a opção `OnlyOnACPower`. Atualizações automáticas ficam limitadas a equipamentos em que a alimentação AC é detectada. A reinicialização automática está desabilitada.

## O que permanece sob controle do usuário

Atualizações normais do Debian Stable, pacotes do repositório assinado BRASIL Linux, aplicativos Flatpak/Flathub e firmware apresentado pelo plugin fwupd não são instalados por essa política automática. Permanecem disponíveis pelo APT e pela loja GNOME Software, com decisão do usuário.

A política não altera a suite Debian, não migra o sistema para Testing/Unstable, não realiza atualização de versão principal e não usa repositórios de terceiros para atualizações automáticas.

## Live, novas instalações e instalações existentes

A mídia Live contém `unattended-upgrades`, `powermgmt-base` e um fragmento APT temporário que desativa atualização de listas, downloads, instalação periódica e limpeza de cache. Esse fragmento é excluído pelo Calamares antes de instalar o sistema no disco. Portanto, a sessão do pendrive não executa atualizações em segundo plano.

Na instalação Calamares, o helper fornecido pelo pacote `brasil-security-updates` configura a política apenas na raiz do sistema de destino, depois de extrair o SquashFS.

Instalações existentes podem receber a política pelo repositório APT assinado, sem reinstalação:

```bash
sudo apt update
sudo apt install brasil-release
```

O pacote `brasil-release 1.0.4` depende de `brasil-security-updates`. O APT instala o pacote de política e suas dependências Debian. O pós-instalação reconhece o BRASIL Linux baseado no Trixie, ignora chroots e sessões Live, e preserva a desativação explícita de atualizações automáticas e arquivos APT locais divergentes. A política antiga da instalação Calamares é migrada apenas quando os dois arquivos legados correspondem exatamente aos conteúdos criados pelo BRASIL Linux.

Se o pacote `brasil-security-updates` for removido, o pós-remoção retira somente os arquivos de configuração BRASIL que ainda correspondem exatamente aos padrões do pacote ou da migração anterior. Arquivos modificados pelo administrador são preservados.

## Verificação e diagnóstico

Consulte os timers Debian:

```bash
systemctl list-timers apt-daily.timer apt-daily-upgrade.timer
```

Inspecione a política APT efetiva:

```bash
apt-config dump | grep -E 'APT::Periodic|Unattended-Upgrade::'
```

Confira se o sistema detecta alimentação AC:

```bash
on_ac_power
```

Simule uma rodada sem instalar pacotes:

```bash
sudo unattended-upgrade --dry-run --debug
```

Os registros ficam em `/var/log/unattended-upgrades/`. Para investigar o serviço:

```bash
journalctl -u apt-daily-upgrade.service
```

Para desativar atualizações automáticas, configure como administrador:

```bash
sudo apt install unattended-upgrades
sudo tee /etc/apt/apt.conf.d/99local-disable-unattended-upgrades >/dev/null <<'EOF'
APT::Periodic::Unattended-Upgrade "0";
EOF
```

O helper de migração respeita essa opção em execuções futuras. A instalação manual de atualizações permanece disponível pelo APT e pelo GNOME Software.

Esta política é uma configuração específica de atualizações, não uma certificação completa de hardening. Firewall, AppArmor, serviços ativos, permissões, Secure Boot e firmware continuam sujeitos a avaliação e testes próprios.
