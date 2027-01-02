# Testes do BRASIL-LINUX 27 Xfce

## Base e escopo

Todos os testes desta branch referem-se exclusivamente ao BRASIL-LINUX 27 Xfce, derivado do Linux Mint 27 Xfce sobre Ubuntu 26.04 LTS. O instalador é o Live Installer do Mint. Não executar testes de Calamares, live-build ou imagens Debian/Xubuntu.

A ISO candidata do Mint foi construída e o usuário confirmou instalação e funcionamento em equipamento real, sem problemas relatados. Os cinco pontos pós-instalação acordados também foram confirmados. Isso valida a candidata testada, não todos os equipamentos nem futuras compilações.

## Workflows

- `verify-mint-27-base.yml`: autentica e inventaria a ISO upstream.
- `validate-mint-27.yml`: verifica sintaxe, política APT e estrutura dos pacotes BRASIL.
- `test-mint-rootfs.yml`: instala/testa os pacotes no rootfs oficial Mint.
- `build-mint-27-iso.yml`: gera a ISO derivada e seus artefatos.

## Testes pós-instalação já confirmados

- [x] Pacotes BRASIL instalados.
- [x] APT e atualizações Mint funcionais.
- [x] Snap/snapd ausentes; Flatpak funcional.
- [x] Repositório APT oficial do Chrome configurado.
- [x] Verificações básicas de serviços, kernel e drivers.

## Matriz adicional

- [ ] Boot e instalação em mais de um equipamento amd64.
- [ ] Wi-Fi, Ethernet, Bluetooth e dispositivos USB.
- [ ] Vídeo, aceleração gráfica e reprodução multimídia.
- [ ] Suspensão, retomada, brilho e consumo de energia.
- [ ] Impressoras, áudio e microfones — sem alterar presets de áudio nesta migração.
- [ ] Idioma pt_BR, teclado ABNT2 e acessibilidade.
- [ ] Atualizações APT/Mint após instalação limpa e após atualização de pacotes.
- [ ] Recuperação de boot e comportamento do Gerenciador de Kernels Mint.

Registre modelo do equipamento, identificador exato da ISO, resultado observado e evidências sanitizadas. Não atribua à ISO atual resultados de protótipos antigos.
