# Machinist MR9A PRO V1.2 — compatibilidade e auditoria

## Produto-alvo

Esta documentação refere-se ao **BRASIL-LINUX 27 Xfce**, baseado em Linux Mint 27 Xfce / Ubuntu 26.04 LTS (Resolute), amd64. Relatos anteriores de boot em outras imagens ou bases não certificam compatibilidade com a ISO Mint atual.

**Evidência física parcial:** em 24/12/2026, o usuário confirmou que uma ISO iniciou em um computador Machinist. O relato não identifica a revisão exata da placa, o artefato/commit/SHA-256 nem o modo de firmware. Registra apenas o boot informado; não valida todos os dispositivos nem permite declarar compatibilidade completa da MR9A PRO V1.2.

## Coleta disponível

O comando `blackstar-mr9a-audit` registra, quando expostos pelo firmware e kernel:

- Identificação DMI de BIOS, sistema e placa-mãe (sem números de série).
- CPU, topologia de memória e inventário PCI com drivers vinculados.
- Estado PCIe negociado (velocidade/largura), quando o sysfs fornece os atributos.
- Presença de grupos IOMMU e indicadores de AER, EDAC, MCE e erros do kernel.
- Interfaces EDAC e sensores hwmon já existentes.
- Tabelas/interfaces ACPI, estados de energia e controladores de armazenamento.

A coleta não interpreta a ausência de uma interface como defeito: pode significar que o firmware/kernel não a expõe ou que o driver correspondente não está carregado.

## Instalação e uso

Se o comando estiver presente na instalação, execute:

```sh
sudo blackstar-mr9a-audit
sudo blackstar-mr9a-audit /caminho/para/mr9a-audit.txt
```

O primeiro comando envia o relatório ao terminal. O segundo grava uma cópia no caminho indicado e também exibe a coleta.

## Limites e segurança

- Auditoria somente leitura; não carrega módulos, não executa `sensors-detect`, não escreve registradores e não altera ACPI, IOMMU, PCIe, CPU ou memória.
- Não altera curvas de ventoinha, tensões, clocks, timings, MSRs, CMOS ou firmware.
- Não força drivers hwmon de Super I/O. O suporte depende da identificação exata do chip e de um driver suportado pelo kernel Mint/Ubuntu.
- Não aplica parâmetros de kernel específicos da placa automaticamente.
- Valores de sensores dependem de calibração e da implementação do firmware; não são certificados de temperatura.
- O relatório omite deliberadamente números de série DMI, mas pode conter topologia e identificadores PCI do equipamento. Revise antes de compartilhar publicamente.

## Critérios para declarar compatibilidade

| Área | Evidência necessária | Estado inicial |
|---|---|---|
| Boot da ISO Mint | Modelo/revisão, artefato, SHA-256 e modo de firmware | Boot histórico reportado; ISO Mint atual ainda precisa de teste identificado |
| CPU e microcode | Identificação, microcode carregado e estabilidade | Parcial / validar |
| Chipset e PCI | IDs PCI, drivers e ausência de erros relevantes | Pendente |
| Super I/O e sensores | ID exato do chip, driver upstream e leituras plausíveis | Pendente |
| Memória/EDAC | DIMMs identificados e telemetria disponível | Pendente |
| PCIe | Link negociado e estabilidade sob carga | Pendente |
| ACPI/IOMMU | Interfaces expostas e testes de dispositivos | Pendente |
| SATA/NVMe/USB/rede/áudio | Teste funcional por controlador/dispositivo | Pendente |
| Suspensão e retomada | Ciclos repetidos sem regressões | Pendente |

Um resultado de auditoria bem-sucedido comprova apenas que a coleta foi executada. Compatibilidade funcional exige testes no hardware físico, com modelo/revisão da placa, BIOS, kernel e evidências anexadas.
