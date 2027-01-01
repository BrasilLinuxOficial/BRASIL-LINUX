#!/usr/bin/env python3
"""Static and AST regression checks for the native BRASIL start menu."""
from __future__ import annotations

import ast
import re
import unicodedata
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "scripts/brasil-start-menu.py"
DESKTOP = ROOT / "build/brasil-xfce-branding/brasil-start-menu.desktop"
CONTROL = ROOT / "build/brasil-xfce-branding/control"

source = SOURCE.read_text(encoding="utf-8")
tree = ast.parse(source, filename=str(SOURCE))
desktop = DESKTOP.read_text(encoding="utf-8")
control = CONTROL.read_text(encoding="utf-8")
depends_line = next(
    (line for line in control.splitlines() if line.startswith("Depends: ")),
    "",
)
if "xfce4-taskmanager" not in depends_line.split(", "):
    raise SystemExit("O pacote BRASIL precisa instalar o Gerenciador de Tarefas do XFCE.")


required_definitions = {
    "all_desktop_apps",
    "search_tokens",
    "search_term_matches",
    "app_matches_search",
    "on_gtk_theme_changed",
    "special_directory",
    "menu_size_for_resolution",
    "BrasilStartMenuWindow",
    "BrasilStartMenuApp",
    "main",
    "on_focus_in",
    "on_focus_out",
    "schedule_focus_close",
    "close_if_focus_left",
    "arm_focus_tracking",
    "has_visible_transient_window",
}
found = {
    node.name
    for node in ast.walk(tree)
    if isinstance(node, (ast.FunctionDef, ast.ClassDef))
}
missing = required_definitions - found
if missing:
    raise SystemExit(f"Menu BRASIL sem componentes obrigatórios: {sorted(missing)}")

required_features = (
    'gi.require_version("Gdk", "3.0")',
    "Gdk.WindowTypeHint.NORMAL",
    'settings.connect("notify::gtk-theme-name", self.on_gtk_theme_changed)',
    "css = LIGHT_CSS + DARK_CSS",
    'style.remove_class("dark")',
    "self.set_accept_focus(True)",
    "self.set_focus_on_map(True)",
    "Gio.DesktopAppInfo",
    "Gio.AppInfo.launch_default_for_uri",
    "computer:///",
    "trash:///",
    "Lixeira",
    "network:///",
    "get_user_special_dir",
    "xfce4-session-logout",
    "gtk-theme-name",
    "MENU_WIDTH = 600",
    "MENU_HEIGHT = 500",
    "FOCUS_OUT_CLOSE_DELAY_MS = 180",
    "OPEN_FOCUS_GRACE_MS = 400",
    'self.connect("focus-in-event", self.on_focus_in)',
    'self.connect("focus-out-event", self.on_focus_out)',
    "self.has_toplevel_focus()",
    "self.power_menu_open",
    "Todos os programas",
    "Programas mais usados",
    "Resultados da pesquisa",
    "Busque: internet, texto, Wi-Fi, tela...",
    "Ver todos os programas",
    "Tela e monitores",
    "Comece aqui",
    "/usr/share/brasil-linux/ajuda/comecar.html",
    "Atualizações",
    "--mode=updates",
    "gnome-software",
    "Rede e Wi-Fi",
    "Impressoras",
    "system-config-printer",
    "Bluetooth",
    "blueman-manager",
    "Acessibilidade",
    "xfce4-accessibility-settings",
    "xfce4-display-settings",
    "nm-connection-editor",
    'self.menu_layout["left_width"]',
    'self.menu_layout["right_width"]',
    'self.menu_layout["app_limit"]',
    "right.pack_start(header, False, False, 0)",
    'Gtk.Button(label="Desligar")',
    "footer.pack_end(power_button, False, False, 0)",
)
for feature in required_features:
    if feature not in source:
        raise SystemExit(f"Funcionalidade do menu BRASIL ausente: {feature}")

theme_handler = next(
    node for node in ast.walk(tree)
    if isinstance(node, ast.FunctionDef) and node.name == "on_gtk_theme_changed"
)
theme_handler_calls = {
    node.func.attr
    for node in ast.walk(theme_handler)
    if isinstance(node, ast.Call) and isinstance(node.func, ast.Attribute)
}
if not {"get_property", "add_class", "remove_class"}.issubset(theme_handler_calls):
    raise SystemExit("O Menu BRASIL precisa atualizar a classe visual quando o tema GTK3 muda.")
if "DARK_CSS if self.dark_mode" in source:
    raise SystemExit("O CSS escuro deve permanecer carregado para permitir alternar o tema sem recriar a janela.")


# Validate adaptive profiles for common display resolutions.
layout_node = next(node for node in tree.body if isinstance(node, ast.FunctionDef) and node.name == "menu_size_for_resolution")
layout_namespace = {"PANEL_HEIGHT": 48}
layout_module = ast.fix_missing_locations(ast.Module(body=[layout_node], type_ignores=[]))
exec(compile(layout_module, str(SOURCE), "exec"), layout_namespace)
menu_size_for_resolution = layout_namespace["menu_size_for_resolution"]
for width, height, expected in (
    (800, 600, (480, 520, 5)),
    (1024, 600, (480, 520, 5)),
    (1280, 720, (520, 540, 6)),
    (1366, 768, (520, 540, 6)),
    (1600, 900, (560, 560, 7)),
    (1920, 1080, (600, 580, 8)),
    (2560, 1440, (640, 600, 8)),
    (800, 480, (480, 416, 5)),
):
    layout = menu_size_for_resolution(width, height)
    actual = (layout["width"], layout["height"], layout["app_limit"])
    if actual != expected:
        raise SystemExit(f"Perfil incorreto em {width}x{height}: {actual}, esperado {expected}.")
    if layout["width"] > width or layout["height"] > height - 48:
        raise SystemExit(f"Menu excede a área útil acima do painel em {width}x{height}.")
    if layout["height"] > height - 48 - 16:
        raise SystemExit(f"Menu não preserva a margem superior em {width}x{height}.")
    if layout["left_width"] + layout["right_width"] > layout["width"] - 24:
        raise SystemExit(f"Colunas excedem a largura útil em {width}x{height}.")

# Execute the pure search helpers without importing GTK/GObject, so these
# regression tests also run in the minimal Debian validation container.
search_nodes = [
    node for node in tree.body
    if (
        isinstance(node, ast.FunctionDef)
        and node.name in {"search_tokens", "search_term_matches", "app_matches_search", "is_recovery_search"}
    )
    or (
        isinstance(node, ast.Assign)
        and any(
            isinstance(target, ast.Name)
            and target.id in {"SEARCH_ALIASES", "SEARCH_PHRASE_ALIASES", "RECOVERY_TASK_MANAGER_ALIASES", "RECOVERY_CONTEXT_TERMS"}
            for target in node.targets
        )
    )
]
if len(search_nodes) != 8:
    raise SystemExit("Helpers e aliases da pesquisa do Menu BRASIL ausentes.")
search_namespace = {"re": re, "unicodedata": unicodedata}
search_module = ast.fix_missing_locations(ast.Module(body=search_nodes, type_ignores=[]))
exec(compile(search_module, str(SOURCE), "exec"), search_namespace)
app_matches_search = search_namespace["app_matches_search"]
is_recovery_search = search_namespace["is_recovery_search"]

recovery_cases = (
    ("aplicativo não responde", True),
    ("programa não responde processos", True),
    ("janela travada", True),
    ("fechar aplicativo", True),
    ("o aplicativo travou", True),
    ("meu programa congelou", True),
    ("a janela parou de responder", True),
    ("o firefox nao esta respondendo", True),
    ("parou de responder", True),
    ("meu app travou", True),
    ("app nao responde", True),
    ("app congelou", True),
    ("o aplicativo parou de funcionar", True),
    ("meu programa parou de funcionar", True),
    ("o aplicativo nao fecha", True),
    ("meu programa nao fecha", True),
    ("a janela nao fecha", True),
    ("navegador travou", True),
    ("Firefox travou", True),
    ("Chrome travou", True),
    ("LibreOffice travou", True),
    ("navegador congelou", True),
    ("Firefox congelou", True),
    ("Chrome congelou", True),
    ("LibreOffice congelou", True),
    ("Firefox travou tema", False),
    ("programa não responde bluetooth", False),
    ("Firefox travou programa", True),
    ("gerenciador de tarefas", False),
    ("travou", False),
    ("congelou", False),
    ("parou", False),
    ("programa travadox", False),
)
for query, expected in recovery_cases:
    actual = is_recovery_search(query)
    if actual is not expected:
        raise SystemExit(
            f"Detecção de orientação de recuperação incorreta para {query!r}: "
            f"esperado {expected}, recebido {actual}."
        )

search_cases = (
    (
        "Alternar tema BRASIL",
        "Alterna o tema claro e escuro do sistema",
        "brasil-theme-selector.desktop",
        "tema",
        True,
    ),
    (
        "Gerenciador de arquivos",
        "Navegue pelo sistema de arquivos",
        "org.xfce.Thunar.desktop",
        "tema",
        False,
    ),
    (
        "Gerenciador de arquivos Thunar",
        "Gerenciador do sistema de arquivos",
        "thunar.desktop",
        "tema",
        False,
    ),
    (
        "Alternar tema BRASIL",
        "Preferências visuais do sistema",
        "brasil-theme-selector.desktop",
        "alternar tema",
        True,
    ),
    (
        "Configurações de aparência",
        "Preferências do ambiente",
        "xfce-appearance-settings.desktop",
        "configuracoes",
        True,
    ),
    (
        "Gerenciador de arquivos Thunar",
        "Navegar pelo sistema de arquivos",
        "org.xfce.Thunar.desktop",
        "thun",
        True,
    ),
    (
        "Alternar tema BRASIL",
        "Preferências visuais",
        "brasil-theme-selector.desktop",
        "tema arquivo",
        False,
    ),
    ("Firefox", "Navegador da web", "firefox.desktop", "internet", True),
    ("Firefox", "Navegador da web", "firefox.desktop", "navegar", True),
    ("LibreOffice Writer", "Processador de texto", "writer.desktop", "documento", True),
    ("LibreOffice Calc", "Planilha eletrônica", "calc.desktop", "planilha", True),
    ("Gerenciador de arquivos", "Navegue pelas pastas", "thunar.desktop", "arquivos", True),
    ("Gerenciador de arquivos", "Navegue pelas pastas", "thunar.desktop", "lixeira", True),
    ("Gerenciador de arquivos", "Navegue pelas pastas", "thunar.desktop", "excluídos", True),
    ("GNOME Software", "Loja de aplicativos", "org.gnome.Software.desktop", "instalar", True),
    ("GNOME Software", "Loja de aplicativos", "org.gnome.Software.desktop", "atualizar", True),
    ("GNOME Software", "Loja de aplicativos", "org.gnome.Software.desktop", "atualizações", True),
    ("Thunderbird", "Cliente de e-mail", "thunderbird.desktop", "correio", True),
    ("LibreOffice Impress", "Apresentações", "impress.desktop", "slides", True),
    ("XFCE Screenshooter", "Captura de tela", "screenshooter.desktop", "captura", True),
    ("Gerenciador de arquivos Thunar", "Pastas e documentos", "thunar.desktop", "pastas", True),
    ("Task Manager", "View and manage processes", "xfce4-taskmanager.desktop", "tarefas", True),
    ("Task Manager", "View and manage processes", "xfce4-taskmanager.desktop", "processos", True),
    ("Task Manager", "View and manage processes", "xfce4-taskmanager.desktop", "travado", True),
    ("Gerenciador de tarefas", "Visualizar e encerrar processos", "xfce4-taskmanager.desktop", "tarefas", True),
    ("Gerenciador de tarefas", "Visualizar e encerrar processos", "xfce4-taskmanager.desktop", "processos", True),
    ("Gerenciador de tarefas", "Visualizar e encerrar processos", "xfce4-taskmanager.desktop", "travado", True),
    ("Gerenciador de tarefas", "Visualizar e encerrar processos", "xfce4-taskmanager.desktop", "travada", True),
    ("Gerenciador de tarefas", "Visualizar e encerrar processos", "xfce4-taskmanager.desktop", "congelado", True),
    ("Gerenciador de tarefas", "Visualizar e encerrar processos", "xfce4-taskmanager.desktop", "congelada", True),
    ("Gerenciador de tarefas", "Visualizar e encerrar processos", "xfce4-taskmanager.desktop", "não responde", True),
    ("Gerenciador de tarefas", "Visualizar e encerrar processos", "xfce4-taskmanager.desktop", "aplicativo não responde", True),
    ("Gerenciador de tarefas", "Visualizar e encerrar processos", "xfce4-taskmanager.desktop", "aplicativo não responde processos", True),
    ("Gerenciador de tarefas", "Visualizar e encerrar processos", "xfce4-taskmanager.desktop", "programa não responde", True),
    ("Gerenciador de tarefas", "Visualizar e encerrar processos", "xfce4-taskmanager.desktop", "Firefox não responde", True),
    ("Gerenciador de tarefas", "Visualizar e encerrar processos", "xfce4-taskmanager.desktop", "LibreOffice não responde", True),
    ("Gerenciador de tarefas", "Visualizar e encerrar processos", "xfce4-taskmanager.desktop", "janela travada", True),
    ("Gerenciador de tarefas", "Visualizar e encerrar processos", "xfce4-taskmanager.desktop", "janela congelada", True),
    ("Gerenciador de tarefas", "Visualizar e encerrar processos", "xfce4-taskmanager.desktop", "programa travado", True),
    ("Gerenciador de tarefas", "Visualizar e encerrar processos", "xfce4-taskmanager.desktop", "aplicativo congelado", True),
    ("Gerenciador de tarefas", "Visualizar e encerrar processos", "xfce4-taskmanager.desktop", "encerrar programa", True),
    ("Gerenciador de tarefas", "Visualizar e encerrar processos", "xfce4-taskmanager.desktop", "fechar aplicativo", True),
    ("Gerenciador de tarefas", "Visualizar e encerrar processos", "xfce4-taskmanager.desktop", "programa congelado", True),
    ("Gerenciador de tarefas", "Visualizar e encerrar processos", "xfce4-taskmanager.desktop", "aplicativo travado", True),
    ("Gerenciador de tarefas", "Visualizar e encerrar processos", "xfce4-taskmanager.desktop", "finalizar programa", True),
    ("Gerenciador de tarefas", "Visualizar e encerrar processos", "xfce4-taskmanager.desktop", "fechar programa", True),
    ("Gerenciador de tarefas", "Visualizar e encerrar processos", "xfce4-taskmanager.desktop", "aplicativo travou", True),
    ("Gerenciador de tarefas", "Visualizar e encerrar processos", "xfce4-taskmanager.desktop", "programa travou", True),
    ("Gerenciador de tarefas", "Visualizar e encerrar processos", "xfce4-taskmanager.desktop", "janela travou", True),
    ("Gerenciador de tarefas", "Visualizar e encerrar processos", "xfce4-taskmanager.desktop", "aplicativo congelou", True),
    ("Gerenciador de tarefas", "Visualizar e encerrar processos", "xfce4-taskmanager.desktop", "programa congelou", True),
    ("Gerenciador de tarefas", "Visualizar e encerrar processos", "xfce4-taskmanager.desktop", "parou de responder", True),
    ("Gerenciador de tarefas", "Visualizar e encerrar processos", "xfce4-taskmanager.desktop", "não está respondendo", True),
    ("Gerenciador de tarefas", "Visualizar e encerrar processos", "xfce4-taskmanager.desktop", "meu app travou", True),
    ("Gerenciador de tarefas", "Visualizar e encerrar processos", "xfce4-taskmanager.desktop", "app não responde", True),
    ("Gerenciador de tarefas", "Visualizar e encerrar processos", "xfce4-taskmanager.desktop", "app congelou", True),
    ("Gerenciador de tarefas", "Visualizar e encerrar processos", "xfce4-taskmanager.desktop", "aplicativo parou de funcionar", True),
    ("Gerenciador de tarefas", "Visualizar e encerrar processos", "xfce4-taskmanager.desktop", "programa parou de funcionar", True),
    ("Gerenciador de tarefas", "Visualizar e encerrar processos", "xfce4-taskmanager.desktop", "aplicativo não fecha", True),
    ("Gerenciador de tarefas", "Visualizar e encerrar processos", "xfce4-taskmanager.desktop", "programa não fecha", True),
    ("Gerenciador de tarefas", "Visualizar e encerrar processos", "xfce4-taskmanager.desktop", "janela não fecha", True),
    ("Gerenciador de tarefas", "Visualizar e encerrar processos", "xfce4-taskmanager.desktop", "Firefox travou", True),
    ("Gerenciador de tarefas", "Visualizar e encerrar processos", "xfce4-taskmanager.desktop", "Chrome travou", True),
    ("Gerenciador de tarefas", "Visualizar e encerrar processos", "xfce4-taskmanager.desktop", "LibreOffice travou", True),
    ("Gerenciador de tarefas", "Visualizar e encerrar processos", "xfce4-taskmanager.desktop", "navegador travou", True),
    ("Gerenciador de tarefas", "Visualizar e encerrar processos", "xfce4-taskmanager.desktop", "navegador congelou", True),
    ("Gerenciador de tarefas", "Visualizar e encerrar processos", "xfce4-taskmanager.desktop", "Firefox congelou", True),
    ("Gerenciador de tarefas", "Visualizar e encerrar processos", "xfce4-taskmanager.desktop", "Chrome congelou", True),
    ("Gerenciador de tarefas", "Visualizar e encerrar processos", "xfce4-taskmanager.desktop", "LibreOffice congelou", True),
    ("Gerenciador de tarefas", "Visualizar e encerrar processos", "xfce4-taskmanager.desktop", "programa", False),
    ("Gerenciador de tarefas", "Visualizar e encerrar processos", "xfce4-taskmanager.desktop", "aplicativo", False),
    ("Gerenciador de tarefas", "Visualizar e encerrar processos", "xfce4-taskmanager.desktop", "não", False),
    ("Gerenciador de tarefas", "Visualizar e encerrar processos", "xfce4-taskmanager.desktop", "fechar", False),
    ("Gerenciador de tarefas", "Visualizar e encerrar processos", "xfce4-taskmanager.desktop", "programa travadox", False),
    ("Gerenciador de tarefas", "Visualizar e encerrar processos", "xfce4-taskmanager.desktop", "aplicativo congelador", False),
    ("Gerenciador de tarefas", "Visualizar e encerrar processos", "xfce4-taskmanager.desktop", "encerrar", True),
    ("Network Connections", "Manage network connections", "nm-connection-editor.desktop", "Wi-Fi", True),
    ("Network Connections", "Manage network connections", "nm-connection-editor.desktop", "rede", True),
    ("Display Settings", "Configure display settings", "xfce4-settings-manager.desktop", "tela", True),
    ("Display Settings", "Configure display settings", "xfce4-settings-manager.desktop", "resolução", True),
    ("PulseAudio Volume Control", "Adjust output and input audio devices", "pavucontrol.desktop", "som", True),
    ("PulseAudio Volume Control", "Adjust output and input audio devices", "pavucontrol.desktop", "volume", True),
    ("PulseAudio Volume Control", "Adjust output and input audio devices", "pavucontrol.desktop", "microfone", True),
    ("PulseAudio Volume Control", "Adjust output and input audio devices", "pavucontrol.desktop", "fone", True),
    ("PulseAudio Volume Control", "Adjust output and input audio devices", "pavucontrol.desktop", "alto", True),
    ("PulseAudio Volume Control", "Adjust output and input audio devices", "pavucontrol.desktop", "falante", True),
    ("Settings Manager", "Configure accessibility settings", "xfce4-settings-manager.desktop", "acessibilidade", True),
    ("Settings Manager", "Configure accessibility settings", "xfce4-settings-manager.desktop", "acessível", True),
    ("Settings Manager", "Configure keyboard and mouse", "xfce4-settings-manager.desktop", "teclado", True),
    ("Settings Manager", "Power management settings", "xfce4-settings-manager.desktop", "bateria", True),
    ("Comece aqui", "Ajuda para iniciantes", "brasil-comecar.desktop", "ajuda", True),
    ("Print Settings", "Configure printers", "system-config-printer.desktop", "impressora", True),
    ("Print Settings", "Configure printers", "system-config-printer.desktop", "imprimir", True),
    ("Bluetooth Manager", "Configure Bluetooth devices", "blueman-manager.desktop", "bluetooth", True),
    ("Bluetooth Manager", "Configure Bluetooth devices", "blueman-manager.desktop", "fone", True),
    ("LibreOffice Calc", "Planilha eletrônica", "calc.desktop", "tarefas", False),
    ("LibreOffice Calc", "Planilha eletrônica", "calc.desktop", "internet", False),
    ("Firefox", "Navegador da web", "firefox.desktop", "Firefox não responde", False),
    ("LibreOffice Calc", "Planilha eletrônica", "calc.desktop", "Firefox não responde", False),
    ("Firefox", "Navegador da web", "firefox.desktop", "app travou", False),
    ("LibreOffice Calc", "Planilha eletrônica", "calc.desktop", "aplicativo parou de funcionar", False),
    ("Firefox", "Navegador da web", "firefox.desktop", "Firefox travou", False),
    ("LibreOffice Calc", "Planilha eletrônica", "calc.desktop", "LibreOffice travou", False),
)
for name, description, desktop_id, query, expected in search_cases:
    actual = app_matches_search(name, description, desktop_id, query)
    if actual is not expected:
        raise SystemExit(
            f"Busca do Menu BRASIL incorreta para {query!r} em {name!r}: "
            f"esperado {expected}, recebido {actual}."
        )

# GIO returns NULL for some invalid/unsupported .desktop files. PyGObject
# surfaces that NULL pointer as TypeError; the menu must skip only that entry.
loader = next(
    node for node in tree.body
    if isinstance(node, ast.FunctionDef) and node.name == "all_desktop_apps"
)
constructor_error_is_handled = any(
    isinstance(node, ast.Try)
    and any(
        isinstance(child, ast.Call)
        and isinstance(child.func, ast.Attribute)
        and child.func.attr == "new_from_filename"
        for statement in node.body
        for child in ast.walk(statement)
    )
    and any(
        isinstance(handler.type, ast.Name) and handler.type.id == "TypeError"
        for handler in node.handlers
    )
    for node in ast.walk(loader)
)
if not constructor_error_is_handled:
    raise SystemExit("O menu precisa ignorar entradas .desktop inválidas sem encerrar.")

# Closing is delayed and rechecked after focus transitions, never performed
# immediately by focus-out; this protects the panel-to-window activation path.
focus_out_handler = next(
    node for node in ast.walk(tree)
    if isinstance(node, ast.FunctionDef) and node.name == "on_focus_out"
)
if any(
    isinstance(node, ast.Call)
    and isinstance(node.func, ast.Attribute)
    and node.func.attr == "hide"
    for node in ast.walk(focus_out_handler)
):
    raise SystemExit("O handler focus-out não pode ocultar o menu imediatamente.")

close_handler = next(
    node for node in ast.walk(tree)
    if isinstance(node, ast.FunctionDef) and node.name == "close_if_focus_left"
)
if not any(
    isinstance(node, ast.Call)
    and isinstance(node.func, ast.Attribute)
    and node.func.attr == "has_toplevel_focus"
    for node in ast.walk(close_handler)
):
    raise SystemExit("O fechamento precisa confirmar que o menu realmente perdeu o foco.")

if "Gdk.WindowTypeHint.POPUP_MENU" in source:
    raise SystemExit("O menu BRASIL não deve usar hint de popup não focalizável no Xfwm4.")

if "def hide_if_inactive(" in source:
    raise SystemExit("O menu BRASIL não pode usar um callback de ocultação sem verificar o estado de foco.")

if "Gdk.KEY_Escape" not in source or "self.window.hide()" not in source:
    raise SystemExit("O menu BRASIL precisa manter um mecanismo explícito de alternância/fechamento.")

if "LIGHT_CSS" not in source or "DARK_CSS" not in source or ".dark" not in source:
    raise SystemExit("O menu BRASIL deve ter aparência clara e escura.")

for node in ast.walk(tree):
    if isinstance(node, ast.Call) and isinstance(node.func, ast.Attribute):
        if isinstance(node.func.value, ast.Name) and node.func.value.id == "os" and node.func.attr == "system":
            raise SystemExit("O menu não pode executar comandos via os.system().")
    if isinstance(node, ast.Call) and isinstance(node.func, ast.Attribute):
        if isinstance(node.func.value, ast.Name) and node.func.value.id == "subprocess":
            for keyword in node.keywords:
                if keyword.arg == "shell" and isinstance(keyword.value, ast.Constant) and keyword.value.value is True:
                    raise SystemExit("O menu não pode iniciar comandos com shell=True.")

for required in (
    "Type=Application",
    "Name=Menu BRASIL",
    "Exec=/usr/libexec/brasil-linux/brasil-start-menu",
    "Icon=brasil-linux-menu",
    "NoDisplay=true",
    "Terminal=false",
):
    if required not in desktop:
        raise SystemExit(f"Desktop entry do menu BRASIL inválido: {required}")

print("Menu BRASIL: GTK3, visibilidade após ativação, fechamento explícito, programas .desktop, locais XDG, energia e temas claro/escuro aprovados.")
