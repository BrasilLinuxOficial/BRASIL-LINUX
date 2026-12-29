# Aceleração e decodificação de vídeo por hardware

## Objetivo

Oferecer uma base de aceleração de vídeo coerente nos dois perfis instaláveis — BRASIL Linux KDE e BRASIL Linux Xfce — usando os drivers e bibliotecas disponíveis nos repositórios assinados do Debian 13 (Trixie).

A meta é ampliar a compatibilidade, não prometer decodificação por hardware em toda GPU ou para todo codec. A capacidade depende do modelo exato, geração, driver de kernel, firmware, driver VA-API/VDPAU e formato do vídeo.

## Pacotes padrão compartilhados

| Pacote | Função |
|---|---|
| `mesa-va-drivers` | VA-API para GPUs AMD e outros drivers Gallium/Mesa compatíveis. |
| `intel-media-va-driver` | VA-API para gerações Intel modernas suportadas (Gen8+ conforme a matriz do pacote). |
| `i965-va-driver` | VA-API para Intel legado suportado pelo driver i965. |
| `vdpau-driver-all` | Metapacote de compatibilidade VDPAU; instala implementações Mesa/VA-GL, não um driver proprietário NVIDIA. |
| `gstreamer1.0-vaapi` | Plugins VA-API para pipelines GStreamer que os utilizem. |
| `vainfo` | Consulta perfis e entrypoints anunciados pelo VA-API. |
| `vdpauinfo` | Consulta capacidades expostas pelo VDPAU. |

Os firmwares `firmware-amd-graphics`, `firmware-intel-graphics` e `firmware-nvidia-graphics`, além dos firmwares de outras famílias de hardware, já pertencem à base multi-vendor. Firmware não substitui o driver de espaço de usuário nem garante suporte a cada geração.

## Paridade entre os ambientes

- **KDE Live e destino KDE:** recebem os pacotes do manifesto da base Live.
- **Destino Xfce:** recebe a mesma seleção a partir de `build/packages/target-common.list` durante a instalação Debian/APT.
- O instalador continua usando APT assinado e não instala KDE no sistema Xfce.

O teste `scripts/tests/test-video-acceleration-manifest.sh` exige a presença dos mesmos pacotes nos dois manifestos e simula sua resolução usando os repositórios oficiais do Debian Trixie.

## Por que algumas variantes não são instaladas automaticamente

- `intel-media-va-driver-non-free` é uma variante alternativa do driver Intel Media. O perfil padrão usa `intel-media-va-driver`, livre, para decodificação suportada.
- `i965-va-driver-shaders` fornece shaders non-free de **codificação** adicionais para hardware compatível; não é requisito geral para decodificação e não faz parte do conjunto padrão.
- Não instalamos simultaneamente alternativas Intel non-free sem uma decisão específica de compatibilidade e teste.
- `nvidia-vdpau-driver` depende do driver proprietário NVIDIA e de seu módulo de kernel.
- `nvidia-vaapi-driver` usa NVDEC por meio de VA-API e é direcionado principalmente à decodificação de conteúdo web no Firefox. Ele não substitui o driver NVIDIA nem é um backend universal para todos os reprodutores.

O driver NVIDIA proprietário, seus componentes VDPAU/NVDEC e a interface VA-API correspondente são opções assistidas, não dependências da instalação padrão. Isso evita trocar o Nouveau ou alterar módulos/Secure Boot sem identificar a GPU e validar o ramo correto.

## Limites e diagnóstico

A instalação dos pacotes não cria unidades de decodificação que não existam no hardware. GPUs antigas podem não oferecer HEVC, VP9 ou AV1 por hardware; o suporte também varia por perfil, resolução e bit depth. Quando um codec não for suportado, a aplicação poderá decodificar pela CPU.

Para diagnóstico, execute `vainfo` e `vdpauinfo` em uma sessão gráfica e verifique os perfis realmente anunciados. A presença do pacote, isoladamente, não comprova que um vídeo específico esteja usando a GPU. O reprodutor, navegador, sessão gráfica, permissões do dispositivo DRM e codec também precisam estar configurados e ser compatíveis.

## Referências Debian

- [VA-API — drivers disponíveis no Trixie](https://packages.debian.org/trixie/va-driver)
- [Mesa VA-API](https://packages.debian.org/trixie/mesa-va-drivers)
- [Intel Media VA-API](https://packages.debian.org/trixie/intel-media-va-driver)
- [Intel i965 VA-API](https://packages.debian.org/trixie/i965-va-driver)
- [VDPAU driver metapackage](https://packages.debian.org/trixie/vdpau-driver-all)
- [GStreamer VA-API](https://packages.debian.org/trixie/gstreamer1.0-vaapi)
- [NVIDIA VA-API via NVDEC](https://packages.debian.org/trixie/nvidia-vaapi-driver)
