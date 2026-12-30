#!/usr/bin/env python3
"""Static and AST regression checks for the native BRASIL start menu."""
from __future__ import annotations

import ast
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "scripts/brasil-start-menu.py"
DESKTOP = ROOT / "build/brasil-xfce-branding/brasil-start-menu.desktop"

source = SOURCE.read_text(encoding="utf-8")
tree = ast.parse(source, filename=str(SOURCE))
desktop = DESKTOP.read_text(encoding="utf-8")

required_definitions = {
    "all_desktop_apps",
    "special_directory",
    "BrasilStartMenuWindow",
    "BrasilStartMenuApp",
    "main",
}
found = {
    node.name
    for node in tree.body
    if isinstance(node, (ast.FunctionDef, ast.ClassDef))
}
missing = required_definitions - found
if missing:
    raise SystemExit(f"Menu BRASIL sem componentes obrigatórios: {sorted(missing)}")

required_features = (
    'gi.require_version("Gdk", "3.0")',
    "Gdk.WindowTypeHint.NORMAL",
    "self.set_accept_focus(True)",
    "self.set_focus_on_map(True)",
    "Gio.DesktopAppInfo",
    "Gio.AppInfo.launch_default_for_uri",
    "computer:///",
    "network:///",
    "get_user_special_dir",
    "xfce4-session-logout",
    "gtk-theme-name",
    "MENU_WIDTH = 620",
    "MENU_HEIGHT = 520",
    "Todos os programas",
    "Pesquisar programas",
)
for feature in required_features:
    if feature not in source:
        raise SystemExit(f"Funcionalidade do menu BRASIL ausente: {feature}")

if "Gdk.WindowTypeHint.POPUP_MENU" in source:
    raise SystemExit("O menu BRASIL não deve usar hint de popup não focalizável no Xfwm4.")

if 'self.connect("focus-out-event"' in source or "def on_focus_out(" in source or "def hide_if_inactive(" in source:
    raise SystemExit("O menu BRASIL não pode se ocultar automaticamente em uma perda transitória de foco do Xfwm4.")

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
