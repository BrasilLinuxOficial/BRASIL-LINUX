# Política de atualizações

## Objetivo

Manter o BRASIL-LINUX 27 Xfce protegido sem instalar automaticamente todos os aplicativos e componentes. O sistema utiliza os mecanismos APT e unattended-upgrades da base Linux Mint 27 / Ubuntu 26.04 LTS.

## Atualizações automáticas

O pacote `brasil-security-updates` limita as atualizações automáticas às origens de segurança Ubuntu configuradas para Resolute:

- `origin=Ubuntu,codename=resolute-security`;
- `origin=UbuntuESMApps,codename=resolute-apps-security`;
- `origin=UbuntuESM,codename=resolute-infra-security`.

A política não autoriza atualizações gerais de `resolute`, `resolute-updates`, Mint, BRASIL ou repositórios de terceiros. A reinicialização automática permanece desabilitada. A execução é condicionada à detecção de alimentação AC por `powermgmt-base`.

A configuração local do administrador, inclusive a opção explícita de desativar atualizações automáticas, deve ser preservada. Se a configuração efetiva permitir origens além das três origens de segurança, o helper não deve ampliar silenciosamente a política.

## Controle do usuário

Atualizações normais de aplicativos, pacotes Mint/Ubuntu não classificados como segurança, pacotes BRASIL, Flatpak/Flathub e firmware apresentado pelo fwupd permanecem sob controle do usuário, pelo Gerenciador de Atualizações do Mint, APT ou ferramentas gráficas disponíveis.

A política não altera a versão principal do sistema nem substitui o Gerenciador de Atualizações do Mint.

## Sessão Live e sistema instalado

A sessão Live não deve executar atualizações periódicas em segundo plano. A política de segurança é aplicada ao sistema instalado e não deve interferir no instalador ou nos arquivos locais administrados pelo usuário.

## Diagnóstico

Confira os timers:

```bash
systemctl list-timers apt-daily.timer apt-daily-upgrade.timer
```

Inspecione a configuração efetiva:

```bash
apt-config dump | grep -E 'APT::Periodic|Unattended-Upgrade::'
```

Confira a alimentação AC:

```bash
on_ac_power
```

Simule uma rodada sem instalar pacotes:

```bash
sudo unattended-upgrade --dry-run --debug
```

Os registros ficam em `/var/log/unattended-upgrades/`. Não desative a verificação de assinaturas APT para contornar falhas de atualização.
