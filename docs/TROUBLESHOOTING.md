# Solução de problemas

## Build falhou
- Abrir logs completos do workflow.
- Identificar etapa e código de saída.
- Conferir espaço em disco e dependências.
- Reproduzir em Debian compatível.

## Aviso do LightDM sobre utmpx

No Debian 13 Trixie, o systemd não cria mais `/run/utmp`: o formato tradicional de utmp/wtmp não é seguro para o problema do ano 2038, e o registro das sessões ativas deve ser consultado pelo systemd/logind. A documentação Debian orienta que pacotes que ainda escrevem em `/run/utmp` desativem esse caminho ou, no mínimo, silenciem a mensagem quando o arquivo não existir ([Debian Wiki: pam_lastlog2 e wtmpdb](https://wiki.debian.org/pam_lastlog2%20and%20wtmpdb)).

O LightDM pode registrar:

```text
Failed to write utmpx: No such file or directory
```

Esse aviso isolado não significa que o login falhou. Na candidata XFCE #456, o mesmo log registra a sessão PAM aberta, a criação de uma sessão pelo `systemd-logind`, a inicialização da sessão XFCE e nenhuma unidade systemd falhada. O mantenedor Debian do LightDM reconheceu o aviso como o mesmo problema e indicou que o suporte a UTMP deve ser desativado no próprio LightDM ([Debian bug #1125514](https://bugs.debian.org/1125514)).

**Não** recriar `/run/utmp` com uma regra tmpfiles, instalar um serviço para gerar esse arquivo ou reativar o suporte UTMP do systemd como solução: isso reintroduziria o mecanismo legado que o Debian removeu. Para listar sessões ativas, use:

```bash
loginctl list-sessions
```

Se o usuário realmente não conseguir entrar, investigue o resultado completo de `journalctl -b -u lightdm -u systemd-logind`, o estado de `systemctl --failed` e os processos da sessão. Não classifique a falha com base somente na mensagem utmpx.

## ISO não inicializa
- Conferir checksum.
- Testar outra VM e firmware UEFI/BIOS.
- Anexar logs e configuração da VM.

## Sem aceleração AMD
- Conferir firmware carregado.
- Verificar módulo amdgpu e mensagens do kernel.
- Conferir versões Mesa e Vulkan.
- Coletar lspci -k, glxinfo -B e vulkaninfo --summary, quando disponíveis.
