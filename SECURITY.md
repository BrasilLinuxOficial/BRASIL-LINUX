# Política de segurança do BRASIL Linux

**Estado do produto:** desenvolvimento ativo; a ISO atual é experimental. Ainda não há uma versão estável com suporte formal.

## Versões e escopo

O projeto recebe relatos de segurança relativos à branch `main`, aos pacotes mantidos pelo BRASIL Linux, aos workflows de build/publicação, ao repositório APT próprio, à ISO experimental atual e à integração do instalador.

A ISO experimental identificada em `docs/VALIDATION-MATRIX.md` é a candidata corrente, não uma release estável. Imagens antigas podem conter código já substituído. Informe o commit, a versão do pacote ou o SHA-256 da ISO afetada, quando disponível.

Não há atualmente prazo de resposta garantido, programa de recompensa (`bug bounty`) ou compromisso de manutenção de versões antigas. Isso não impede o envio responsável de um relato.

## Como comunicar uma vulnerabilidade

**Não publique detalhes técnicos, passos de exploração, provas de conceito, logs, capturas de tela ou arquivos de diagnóstico em issues, pull requests, Discussions ou no aplicativo público “BRASIL — Relatar um problema”.**

1. Na página do repositório, abra **Security and quality** e acesse **Advisories**. Se o botão **Report a vulnerability** estiver disponível, use-o para enviar o relato privado aos mantenedores. O formulário privado personalizado deste repositório está em `.github/VULNERABILITY_REPORT.yml`.
2. A submissão privada depende de **Private vulnerability reporting** estar habilitado nas configurações do repositório. A presença deste arquivo de política ou do formulário personalizado, por si só, não ativa esse recurso.
3. **Se o botão privado não estiver disponível**, não envie detalhes da vulnerabilidade. Abra uma issue pública contendo somente uma solicitação neutra de contato privado, por exemplo: “Quero comunicar privadamente uma possível vulnerabilidade de segurança. Por favor, indiquem um canal privado para o relato.” Aguarde a orientação dos mantenedores e só então compartilhe detalhes pelo canal privado indicado.
4. Não envie segredos reais, credenciais, dados pessoais ou informações de terceiros. Use exemplos sintéticos e uma reprodução mínima sempre que possível.

A funcionalidade privada do GitHub deve ser habilitada pelo administrador em **Settings → Security and quality → Advanced Security → Private vulnerability reporting**. Até que o botão **Report a vulnerability** seja efetivamente visível e um fluxo privado seja confirmado, use somente o procedimento neutro do item 3. Não presuma que o canal privado está ativo.

## Informações úteis para o relato privado

Inclua, quando possível:

- resumo do problema e componente afetado;
- versão do pacote, commit, workflow ou SHA-256 da ISO;
- pré-condições, impacto observado e passos mínimos para reproduzir;
- prova de conceito limitada a ambiente próprio ou explicitamente autorizado;
- mitigação conhecida, se houver.

Evite anexar dumps completos, dados de usuários, chaves privadas, tokens, senhas ou arquivos que não sejam necessários para reproduzir o problema. Revise e sanitize os registros antes de anexá-los.

## Testes e divulgação coordenada

Não teste vulnerabilidades contra sistemas, contas, serviços ou dispositivos de terceiros sem autorização. Não provoque indisponibilidade, destruição de dados, persistência, exfiltração ou acesso a informações alheias para validar um relato.

Os mantenedores avaliarão o impacto e a possibilidade de reprodução, poderão solicitar informações adicionais pelo canal privado e buscarão preparar uma correção antes da divulgação pública. A publicação de um aviso, correção ou crédito ao pesquisador será coordenada com o relator quando possível. Não existe SLA de resposta ou prazo fixo de correção.

A política não substitui os procedimentos de segurança dos projetos upstream. Quando a causa estiver em Debian, Linux, XFCE, Calamares ou outro componente de terceiros, o relato também poderá precisar ser encaminhado ao respectivo projeto, preservando a confidencialidade até a divulgação coordenada.
