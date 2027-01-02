# Changelog

Este arquivo registra mudanças do BRASIL-LINUX. As entradas são organizadas por versão e descrevem recursos e alterações perceptíveis para quem utiliza o sistema. Ajustes exclusivos de desenvolvimento e compilação não são apresentados como novidades do sistema instalado.

## BRASIL-LINUX 27 — em preparação

> Esta seção acompanha a migração para a base Linux Mint 27 Xfce. Ela não representa uma versão Beta publicada; os itens devem ser conferidos na ISO final antes de serem movidos para as notas de lançamento definitivas.

### Novidades
- A edição em desenvolvimento passa a utilizar o Linux Mint 27 com ambiente Xfce, mantendo a experiência de área de trabalho do BRASIL-LINUX. A instalação utiliza o instalador fornecido pelo Linux Mint.
- A nova base é o Ubuntu 26.04 LTS, com os repositórios correspondentes do Ubuntu e do Linux Mint.

### Programas e instalação
- A instalação padrão não inclui Snap nem snapd. Os aplicativos continuam podendo ser instalados por pacotes DEB/APT e, quando disponíveis, por Flatpak.
- O repositório APT oficial do Google Chrome é configurado para permitir a instalação do navegador; o Chrome não é obrigatório.
- A edição Xfce preserva os componentes do Linux Mint necessários ao ambiente de trabalho e às ferramentas de atualização.

### Segurança e atualizações
- A configuração de atualizações automáticas de segurança é limitada às origens Ubuntu Security/ESM previstas para esta base. Não configura reinicialização automática.
- A configuração local existente de atualizações automáticas e a opção explícita de desativá-las são preservadas durante a preparação da imagem.

### Estado da versão
- A ISO e o processo de instalação desta migração ainda precisam concluir a validação antes da publicação. Consulte as notas da versão e os resultados de testes antes de utilizar esta seção como descrição de uma versão final.

---
