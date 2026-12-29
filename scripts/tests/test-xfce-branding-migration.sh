#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

STUBS="$TMP/bin"
mkdir -p "$STUBS"
cat >"$STUBS/xfconf-query" <<'STUB'
#!/usr/bin/env bash
set -Eeuo pipefail
channel=""
property=""
value=""
while (($#)); do
    case "$1" in
        -c|--channel) channel="$2"; shift 2 ;;
        -p|--property) property="$2"; shift 2 ;;
        -s|--set) value="$2"; shift 2 ;;
        *) shift ;;
    esac
done
[[ "$channel" == "xfce4-panel" && "$property" == "/plugins/plugin-2/show-labels" ]] || exit 2
state="${BRASIL_TEST_XFCONF_STATE:?}"
if [[ -n "$value" ]]; then
    printf '%s\n' "$value" >"$state"
else
    cat "$state"
fi
STUB
cat >"$STUBS/xfce4-panel" <<'STUB'
#!/usr/bin/env bash
set -Eeuo pipefail
[[ "${1:-}" == "-r" ]]
: >"${BRASIL_TEST_PANEL_RESTART:?}"
STUB
chmod 0755 "$STUBS/xfconf-query" "$STUBS/xfce4-panel"

# An untouched 1.0.8 profile receives the new task labels and menu proportions.
HOME_DIR="$TMP/home-default"
mkdir -p "$HOME_DIR/.config/xfce4/panel"
cat >"$HOME_DIR/.config/xfce4/panel/whiskermenu-1.rc" <<'RC'
menu-width=640
menu-height=620
recent-items-max=10
RC
printf 'false\n' >"$TMP/xfconf-default"
PATH="$STUBS:$PATH" HOME="$HOME_DIR" \
    XDG_CONFIG_HOME="$HOME_DIR/.config" XDG_STATE_HOME="$HOME_DIR/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$TMP/xfconf-default" \
    BRASIL_TEST_PANEL_RESTART="$TMP/panel-restarted" \
    bash "$ROOT/scripts/brasil-xfce-branding-migrate.sh"

grep -Fqx 'true' "$TMP/xfconf-default"
grep -Fqx 'menu-width=700' "$HOME_DIR/.config/xfce4/panel/whiskermenu-1.rc"
grep -Fqx 'menu-height=560' "$HOME_DIR/.config/xfce4/panel/whiskermenu-1.rc"
grep -Fqx 'recent-items-max=10' "$HOME_DIR/.config/xfce4/panel/whiskermenu-1.rc"
[[ -e "$TMP/panel-restarted" ]]
grep -Fqx '1.0.9' "$HOME_DIR/.local/state/brasil-linux/xfce-branding-1.0.9"

# User-customized values are not replaced by the package migration.
HOME_CUSTOM="$TMP/home-custom"
mkdir -p "$HOME_CUSTOM/.config/xfce4/panel"
cat >"$HOME_CUSTOM/.config/xfce4/panel/whiskermenu-1.rc" <<'RC'
menu-width=620
menu-height=600
recent-items-max=25
RC
printf 'true\n' >"$TMP/xfconf-custom"
PATH="$STUBS:$PATH" HOME="$HOME_CUSTOM" \
    XDG_CONFIG_HOME="$HOME_CUSTOM/.config" XDG_STATE_HOME="$HOME_CUSTOM/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$TMP/xfconf-custom" \
    BRASIL_TEST_PANEL_RESTART="$TMP/panel-custom-restarted" \
    bash "$ROOT/scripts/brasil-xfce-branding-migrate.sh"

grep -Fqx 'true' "$TMP/xfconf-custom"
grep -Fqx 'menu-width=620' "$HOME_CUSTOM/.config/xfce4/panel/whiskermenu-1.rc"
grep -Fqx 'menu-height=600' "$HOME_CUSTOM/.config/xfce4/panel/whiskermenu-1.rc"
grep -Fqx 'recent-items-max=25' "$HOME_CUSTOM/.config/xfce4/panel/whiskermenu-1.rc"
[[ ! -e "$TMP/panel-custom-restarted" ]]

# The one-time marker prevents repeating the migration on later logins.
printf 'false\n' >"$TMP/xfconf-default"
PATH="$STUBS:$PATH" HOME="$HOME_DIR" \
    XDG_CONFIG_HOME="$HOME_DIR/.config" XDG_STATE_HOME="$HOME_DIR/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$TMP/xfconf-default" \
    BRASIL_TEST_PANEL_RESTART="$TMP/panel-restarted-again" \
    bash "$ROOT/scripts/brasil-xfce-branding-migrate.sh"
grep -Fqx 'false' "$TMP/xfconf-default"
[[ ! -e "$TMP/panel-restarted-again" ]]

echo "Migração BRASIL Clássico: aplica padrões antigos uma vez e preserva valores personalizados."
