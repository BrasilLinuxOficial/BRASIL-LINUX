#!/usr/bin/env bash
set -Eeuo pipefail
umask 077

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BASE_DIR="${HOME:?HOME não definido}/.local/share/brasil-linux-apt-signing"
GNUPG_HOME="$BASE_DIR/gnupg"
PRIVATE_EXPORT="$BASE_DIR/apt-signing-private.asc"
PUBLIC_DIR="$ROOT/build/apt"
PUBLIC_KEY="$PUBLIC_DIR/brasil-linux-archive-keyring.gpg"
PUBLIC_FINGERPRINT_FILE="$PUBLIC_DIR/brasil-linux-archive-keyring.fingerprint"

for command in gpg install awk tr; do
    command -v "$command" >/dev/null || {
        echo "Dependência ausente: $command" >&2
        exit 1
    }
done

case "$BASE_DIR/" in
"$ROOT/"*)
    echo "ERRO: o armazenamento da chave privada precisa ficar fora do repositório Git." >&2
    exit 1
    ;;
esac

if [[ -e "$GNUPG_HOME" || -e "$PRIVATE_EXPORT" || -e "$PUBLIC_KEY" || -e "$PUBLIC_FINGERPRINT_FILE" ]]; then
    echo "ERRO: já existe material de assinatura no caminho padrão; nada foi sobrescrito." >&2
    echo "Verifique manualmente antes de criar ou substituir uma chave." >&2
    exit 1
fi

install -d -m 0700 "$GNUPG_HOME"
install -d -m 0755 "$PUBLIC_DIR"

echo "Será criada uma chave exclusiva para assinar o repositório APT do BRASIL Linux."
echo "Use uma senha forte e não vazia quando o GnuPG solicitar."
echo "A chave privada será guardada fora do Git, em: $GNUPG_HOME"
echo

gpg --homedir "$GNUPG_HOME" \
    --quick-generate-key "BRASIL Linux APT Repository" rsa3072 sign 3y

FINGERPRINT="$(
    gpg --batch --homedir "$GNUPG_HOME" --with-colons --list-secret-keys |
        awk -F: '$1 == "fpr" { print toupper($10); exit }'
)"
[[ "$FINGERPRINT" =~ ^[A-F0-9]{40}$ ]] || {
    echo "ERRO: não foi possível obter uma fingerprint RSA de 40 caracteres." >&2
    exit 1
}

echo "Exportando somente a chave pública para dentro do repositório..."
gpg --batch --homedir "$GNUPG_HOME" \
    --output "$PUBLIC_KEY" --export "$FINGERPRINT"
chmod 0644 "$PUBLIC_KEY"
printf '%s\n' "$FINGERPRINT" >"$PUBLIC_FINGERPRINT_FILE"
chmod 0644 "$PUBLIC_FINGERPRINT_FILE"

echo "Exportando a chave privada criptografada para um arquivo local protegido..."
gpg --homedir "$GNUPG_HOME" \
    --output "$PRIVATE_EXPORT" --armor --export-secret-keys "$FINGERPRINT"
chmod 0600 "$PRIVATE_EXPORT"

PUBLIC_FINGERPRINT="$(
    gpg --batch --show-keys --with-colons "$PUBLIC_KEY" |
        awk -F: '$1 == "fpr" { print toupper($10); exit }'
)"
PINNED_FINGERPRINT="$(tr -d '[:space:]' <"$PUBLIC_FINGERPRINT_FILE")"
[[ "$PUBLIC_FINGERPRINT" == "$FINGERPRINT" &&
    "$PINNED_FINGERPRINT" == "$FINGERPRINT" &&
    -s "$PRIVATE_EXPORT" ]] || {
    echo "ERRO: a exportação pública/privada não passou na verificação." >&2
    exit 1
}

cat <<EOF

Chave APT criada e conferida.

Fingerprint pública:
$FINGERPRINT

Chaveiro público para versionar em uma branch/PR:
$PUBLIC_KEY

Fingerprint pública para versionar junto do chaveiro:
$PUBLIC_FINGERPRINT_FILE

Exportação privada criptografada (NÃO versionar, NÃO enviar por chat):
$PRIVATE_EXPORT

Próximas ações:
1. Guarde a senha da chave em um gerenciador de senhas.
2. Cadastre o conteúdo de $PRIVATE_EXPORT como segredo APT_REPO_SIGNING_PRIVATE_KEY no GitHub.
3. Cadastre a senha como segredo APT_REPO_SIGNING_PASSPHRASE.
4. Cadastre a fingerprint acima como variável APT_REPO_SIGNING_FINGERPRINT.
5. Versione somente o arquivo público $PUBLIC_KEY, por uma branch e pull request.

A chave privada e a senha nunca devem ser adicionadas ao Git ou compartilhadas em mensagens.
EOF
