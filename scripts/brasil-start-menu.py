#!/usr/bin/python3
"""Native BRASIL start menu for the XFCE panel.

The menu uses installed desktop entries and standard XDG locations. It does not
replace Thunar, the XFCE settings manager, or Debian's application metadata.
"""
from __future__ import annotations

import os
import re
import subprocess
import sys
import unicodedata
from pathlib import Path

import gi

gi.require_version("Gtk", "3.0")
gi.require_version("Gdk", "3.0")
from gi.repository import Gdk, Gio, GLib, Gtk, Pango


APP_ID = "org.brasillinux.StartMenu"
MENU_WIDTH = 600
MENU_HEIGHT = 500
PANEL_HEIGHT = 48
FOCUS_OUT_CLOSE_DELAY_MS = 180
OPEN_FOCUS_GRACE_MS = 400

PRIORITY_TERMS = (
    ("firefox", "navegador"),
    ("org.gnome.software", "gnome software", "loja de aplicativos", "software"),
    ("thunderbird", "e-mail", "email", "mail"),
    ("thunar", "gerenciador de arquivos", "file manager", "arquivos"),
    ("libreoffice writer", "writer", "processador de texto"),
    ("libreoffice calc", "calc", "planilha"),
    ("captura de tela", "screenshooter", "screenshot"),
    ("configurações", "settings manager", "settings"),
    ("xfce4-taskmanager", "task manager", "gerenciador de tarefas", "processos"),
    ("gerenciador de arquivos", "file-roller", "archive manager"),
)


LIGHT_CSS = """
window.brasil-start-menu {
  background-color: #eaf1f6;
  color: #183247;
  border: 1px solid #174d72;
  border-radius: 5px;
}
.brasil-start-menu .menu-header {
  padding: 8px 12px;
  background-image: linear-gradient(to bottom, #9bdcf5 0%, #4b9bc5 42%, #15527f 100%);
  border-bottom: 1px solid #0e4169;
}
.brasil-start-menu .header-name {
  color: #ffffff;
  font-size: 15px;
  font-weight: 700;
  text-shadow: 0 1px 2px #082d49;
}
.brasil-start-menu .header-brand {
  color: #e8f8ff;
  font-size: 11px;
  font-weight: 600;
}
.brasil-start-menu .menu-body {
  background-color: #f7fafc;
}
.brasil-start-menu .programs-pane {
  padding: 8px;
  background-color: #ffffff;
}
.brasil-start-menu .places-pane {
  padding: 8px 7px;
  background-image: linear-gradient(to right, #e9f2f8, #d9e7f0);
  border-left: 1px solid #bdcfdb;
}
.brasil-start-menu .section-title {
  color: #315d78;
  font-size: 13px;
  font-weight: 700;
  padding: 4px 6px 8px 6px;
}
.brasil-start-menu button.program-row,
.brasil-start-menu button.place-row {
  padding: 5px 7px;
  min-height: 42px;
  border: 1px solid transparent;
  border-radius: 4px;
  background-image: none;
  background-color: transparent;
  color: #183247;
  box-shadow: none;
  text-shadow: none;
}
.brasil-start-menu button.place-row {
  min-height: 36px;
  padding: 4px 7px;
}
.brasil-start-menu button.program-row:hover,
.brasil-start-menu button.place-row:hover {
  border-color: #91bad2;
  background-image: linear-gradient(to bottom, #ffffff, #cde9f8);
  color: #123b59;
  box-shadow: inset 0 1px #ffffff, 0 1px 3px alpha(#194b70, 0.18);
}
.brasil-start-menu button.program-row:active,
.brasil-start-menu button.place-row:active {
  background-image: linear-gradient(to bottom, #c3e3f3, #eaf7fd);
  border-color: #6a9dbb;
}
.brasil-start-menu .program-label,
.brasil-start-menu .place-label {
  color: inherit;
  font-size: 14px;
}
.brasil-start-menu button.all-programs {
  margin-top: 5px;
  padding: 5px 8px;
  min-height: 30px;
  color: #245879;
  border: 1px solid #bed1de;
  border-radius: 4px;
  background-image: linear-gradient(to bottom, #ffffff, #e0edf5);
}
.brasil-start-menu button.all-programs:hover {
  border-color: #77a9c6;
  background-image: linear-gradient(to bottom, #ffffff, #cbe7f7);
}
.brasil-start-menu .menu-footer {
  padding: 7px 9px;
  background-image: linear-gradient(to bottom, #eaf1f6, #d1e0ea);
  border-top: 1px solid #b3c8d7;
}
.brasil-start-menu entry.search-entry {
  min-height: 36px;
  padding: 6px 11px;
  border: 1px solid #8eacbf;
  border-radius: 4px;
  background-color: #ffffff;
  color: #183247;
  box-shadow: inset 0 1px 2px alpha(#164d78, 0.12);
}
.brasil-start-menu button.power-button {
  min-width: 38px;
  min-height: 34px;
  padding: 2px 8px;
  color: #ffffff;
  border: 1px solid #174f78;
  border-radius: 4px;
  background-image: linear-gradient(to bottom, #74bce2, #246b9c);
  box-shadow: inset 0 1px alpha(#ffffff, 0.45);
}
.brasil-start-menu button.power-button:hover {
  background-image: linear-gradient(to bottom, #9bd7f3, #337eaf);
}
.brasil-start-menu .empty-label {
  color: #627b8d;
  padding: 14px 8px;
}
"""

DARK_CSS = """
window.brasil-start-menu.dark {
  background-color: #1c2a35;
  color: #e7f1f7;
  border: 1px solid #0a1b27;
  border-radius: 5px;
}
.brasil-start-menu.dark .menu-header {
  background-image: linear-gradient(to bottom, #34647f 0%, #204b65 48%, #12344b 100%);
  border-bottom: 1px solid #0b283a;
}
.brasil-start-menu.dark .header-name {
  color: #ffffff;
  font-size: 15px;
  font-weight: 700;
  text-shadow: 0 1px 2px #000000;
}
.brasil-start-menu.dark .header-brand {
  color: #bcd9e8;
  font-size: 11px;
  font-weight: 600;
}
.brasil-start-menu.dark .menu-body {
  background-color: #17252f;
}
.brasil-start-menu.dark .programs-pane {
  padding: 8px;
  background-color: #17252f;
}
.brasil-start-menu.dark .places-pane {
  padding: 8px 7px;
  background-image: linear-gradient(to right, #213541, #182b37);
  border-left: 1px solid #304b5b;
}
.brasil-start-menu.dark .section-title {
  color: #a9c8da;
  font-size: 13px;
  font-weight: 700;
  padding: 4px 6px 8px 6px;
}
.brasil-start-menu.dark button.program-row,
.brasil-start-menu.dark button.place-row {
  padding: 5px 7px;
  min-height: 48px;
  border: 1px solid transparent;
  border-radius: 4px;
  background-image: none;
  background-color: transparent;
  color: #e2edf3;
  box-shadow: none;
  text-shadow: none;
}
.brasil-start-menu.dark button.place-row {
  min-height: 42px;
  padding: 5px 8px;
}
.brasil-start-menu.dark button.program-row:hover,
.brasil-start-menu.dark button.place-row:hover {
  border-color: #547e98;
  background-image: linear-gradient(to bottom, #35576d, #254459);
  color: #ffffff;
  box-shadow: inset 0 1px alpha(#ffffff, 0.22), 0 1px 3px alpha(#000000, 0.22);
}
.brasil-start-menu.dark button.program-row:active,
.brasil-start-menu.dark button.place-row:active {
  background-image: linear-gradient(to bottom, #203b4e, #31566d);
  border-color: #6995af;
}
.brasil-start-menu.dark .program-label,
.brasil-start-menu.dark .place-label {
  color: inherit;
  font-size: 14px;
}
.brasil-start-menu.dark button.all-programs {
  margin-top: 5px;
  padding: 5px 8px;
  min-height: 30px;
  color: #c9e4f3;
  border: 1px solid #405d70;
  border-radius: 4px;
  background-image: linear-gradient(to bottom, #304a5b, #223b4b);
}
.brasil-start-menu.dark button.all-programs:hover {
  border-color: #6a93aa;
  background-image: linear-gradient(to bottom, #3e6178, #29485c);
}
.brasil-start-menu.dark .menu-footer {
  padding: 7px 9px;
  background-image: linear-gradient(to bottom, #263d4d, #1a2e3b);
  border-top: 1px solid #3c5668;
}
.brasil-start-menu.dark entry.search-entry {
  min-height: 42px;
  padding: 6px 11px;
  border: 1px solid #526e80;
  border-radius: 4px;
  background-color: #111e27;
  color: #eff8fd;
  box-shadow: inset 0 1px 2px alpha(#000000, 0.3);
}
.brasil-start-menu.dark button.power-button {
  min-width: 38px;
  min-height: 34px;
  padding: 2px 8px;
  color: #ffffff;
  border: 1px solid #315b75;
  border-radius: 4px;
  background-image: linear-gradient(to bottom, #477e9f, #254e69);
  box-shadow: inset 0 1px alpha(#ffffff, 0.24);
}
.brasil-start-menu.dark button.power-button:hover {
  background-image: linear-gradient(to bottom, #5a94b7, #30627f);
}
.brasil-start-menu.dark .empty-label {
  color: #9ab5c5;
  padding: 14px 8px;
}
"""


def search_tokens(value: str) -> tuple[str, ...]:
    """Normalize accents, common Wi-Fi spelling and split into complete words."""
    normalized = unicodedata.normalize("NFKD", value.casefold().replace("wi-fi", "wifi"))
    without_marks = "".join(
        character for character in normalized
        if not unicodedata.combining(character)
    )
    return tuple(re.findall(r"[^\W_]+", without_marks, flags=re.UNICODE))


# Plain-language terms help people coming from Windows find familiar tasks
# without needing to know the Linux application or package name.
SEARCH_ALIASES = {
    "internet": ("firefox", "chromium", "browser"),
    "navegador": ("firefox", "chromium", "browser"),
    "navegar": ("firefox", "chromium", "browser"),
    "correio": ("thunderbird", "email", "mail"),
    "mensagem": ("thunderbird", "email", "mail"),
    "texto": ("writer", "word processor"),
    "documento": ("writer", "word processor"),
    "documentos": ("writer", "word processor"),
    "planilha": ("calc", "spreadsheet"),
    "tabela": ("calc", "spreadsheet"),
    "apresentacao": ("impress", "presentation"),
    "slides": ("impress", "presentation"),
    "arquivos": ("thunar", "file manager"),
    "lixeira": ("thunar", "file manager"),
    "excluidos": ("thunar", "file manager"),
    "pastas": ("thunar", "file manager"),
    "explorador": ("thunar", "file manager"),
    "loja": ("gnome software", "software"),
    "atualizar": ("gnome software", "software"),
    "atualizacao": ("gnome software", "software"),
    "atualizacoes": ("gnome software", "software"),
    "updates": ("gnome software", "software"),
    "instalar": ("gnome software", "software"),
    "aplicativos": ("gnome software", "software"),
    "captura": ("screenshooter", "screenshot"),
    "print": ("screenshooter", "screenshot"),
    # Match both the desktop-file ID and Portuguese-localized metadata.
    "tarefas": ("xfce4-taskmanager", "taskmanager", "task manager", "gerenciador de tarefas", "processos"),
    "processos": ("xfce4-taskmanager", "taskmanager", "task manager", "gerenciador de tarefas"),
    "travado": ("xfce4-taskmanager", "taskmanager", "task manager", "gerenciador de tarefas", "processos"),
    "travada": ("xfce4-taskmanager", "taskmanager", "task manager", "gerenciador de tarefas", "processos"),
    "congelado": ("xfce4-taskmanager", "taskmanager", "task manager", "gerenciador de tarefas", "processos"),
    "congelada": ("xfce4-taskmanager", "taskmanager", "task manager", "gerenciador de tarefas", "processos"),
    "wifi": ("nm-connection-editor", "network"),
    "rede": ("nm-connection-editor", "network"),
    "tela": ("xfce4-settings-manager", "display settings", "monitor"),
    "monitor": ("xfce4-settings-manager", "display settings"),
    "resolucao": ("xfce4-settings-manager", "display settings"),
    "brilho": ("xfce4-settings-manager", "display settings"),
    "som": ("pavucontrol", "volume control"),
    "volume": ("pavucontrol", "volume control"),
    "audio": ("pavucontrol", "volume control"),
    "microfone": ("pavucontrol", "volume control"),
    "acessibilidade": ("xfce4-settings-manager", "accessibility settings"),
    "acessivel": ("xfce4-settings-manager", "accessibility settings"),
    "teclado": ("xfce4-settings-manager", "keyboard settings"),
    "mouse": ("xfce4-settings-manager", "mouse settings"),
    "touchpad": ("xfce4-settings-manager", "mouse settings"),
    "bateria": ("xfce4-settings-manager", "power manager"),
    "energia": ("xfce4-settings-manager", "power manager"),
    "impressora": ("system-config-printer", "print settings", "printer"),
    "imprimir": ("system-config-printer", "print settings", "printer"),
    "bluetooth": ("blueman-manager", "bluetooth", "dispositivos bluetooth"),
    "fone": ("blueman-manager", "bluetooth", "headset", "pavucontrol", "volume control"),
    "alto": ("pavucontrol", "volume control"),
    "falante": ("pavucontrol", "volume control"),
    "ajuda": ("brasil-comecar", "help"),
}

# Multi-word recovery requests are intentionally matched as phrases. Mapping
# generic words such as "programa" or "fechar" alone to the task manager
# creates noisy results for unrelated searches.
SEARCH_PHRASE_ALIASES = {
    "nao responde": ("xfce4-taskmanager", "taskmanager", "task manager", "gerenciador de tarefas"),
    "aplicativo nao responde": ("xfce4-taskmanager", "taskmanager", "task manager", "gerenciador de tarefas"),
    "programa nao responde": ("xfce4-taskmanager", "taskmanager", "task manager", "gerenciador de tarefas"),
    "aplicativo nao fecha": ("xfce4-taskmanager", "taskmanager", "task manager", "gerenciador de tarefas"),
    "programa nao fecha": ("xfce4-taskmanager", "taskmanager", "task manager", "gerenciador de tarefas"),
    "janela nao fecha": ("xfce4-taskmanager", "taskmanager", "task manager", "gerenciador de tarefas"),
    "janela travada": ("xfce4-taskmanager", "taskmanager", "task manager", "gerenciador de tarefas"),
    "janela congelada": ("xfce4-taskmanager", "taskmanager", "task manager", "gerenciador de tarefas"),
    "programa travado": ("xfce4-taskmanager", "taskmanager", "task manager", "gerenciador de tarefas"),
    "programa congelado": ("xfce4-taskmanager", "taskmanager", "task manager", "gerenciador de tarefas"),
    "aplicativo travado": ("xfce4-taskmanager", "taskmanager", "task manager", "gerenciador de tarefas"),
    "aplicativo congelado": ("xfce4-taskmanager", "taskmanager", "task manager", "gerenciador de tarefas"),
    "encerrar programa": ("xfce4-taskmanager", "taskmanager", "task manager", "gerenciador de tarefas"),
    "finalizar programa": ("xfce4-taskmanager", "taskmanager", "task manager", "gerenciador de tarefas"),
    "fechar aplicativo": ("xfce4-taskmanager", "taskmanager", "task manager", "gerenciador de tarefas"),
    "fechar programa": ("xfce4-taskmanager", "taskmanager", "task manager", "gerenciador de tarefas"),
    "aplicativo travou": ("xfce4-taskmanager", "taskmanager", "task manager", "gerenciador de tarefas"),
    "programa travou": ("xfce4-taskmanager", "taskmanager", "task manager", "gerenciador de tarefas"),
    "janela travou": ("xfce4-taskmanager", "taskmanager", "task manager", "gerenciador de tarefas"),
    "aplicativo congelou": ("xfce4-taskmanager", "taskmanager", "task manager", "gerenciador de tarefas"),
    "programa congelou": ("xfce4-taskmanager", "taskmanager", "task manager", "gerenciador de tarefas"),
    "parou de responder": ("xfce4-taskmanager", "taskmanager", "task manager", "gerenciador de tarefas"),
    "nao esta respondendo": ("xfce4-taskmanager", "taskmanager", "task manager", "gerenciador de tarefas"),
    "app nao responde": ("xfce4-taskmanager", "taskmanager", "task manager", "gerenciador de tarefas"),
    "app travou": ("xfce4-taskmanager", "taskmanager", "task manager", "gerenciador de tarefas"),
    "app congelou": ("xfce4-taskmanager", "taskmanager", "task manager", "gerenciador de tarefas"),
    "aplicativo parou de funcionar": ("xfce4-taskmanager", "taskmanager", "task manager", "gerenciador de tarefas"),
    "programa parou de funcionar": ("xfce4-taskmanager", "taskmanager", "task manager", "gerenciador de tarefas"),
    "navegador travou": ("xfce4-taskmanager", "taskmanager", "task manager", "gerenciador de tarefas"),
    "firefox travou": ("xfce4-taskmanager", "taskmanager", "task manager", "gerenciador de tarefas"),
    "chrome travou": ("xfce4-taskmanager", "taskmanager", "task manager", "gerenciador de tarefas"),
    "libreoffice travou": ("xfce4-taskmanager", "taskmanager", "task manager", "gerenciador de tarefas"),
    "navegador congelou": ("xfce4-taskmanager", "taskmanager", "task manager", "gerenciador de tarefas"),
    "firefox congelou": ("xfce4-taskmanager", "taskmanager", "task manager", "gerenciador de tarefas"),
    "chrome congelou": ("xfce4-taskmanager", "taskmanager", "task manager", "gerenciador de tarefas"),
    "libreoffice congelou": ("xfce4-taskmanager", "taskmanager", "task manager", "gerenciador de tarefas"),
}



def is_recovery_search(query: str) -> bool:
    """Identify explicit requests for help with an unresponsive application."""
    terms = search_tokens(query)
    phrases = {
        tuple(search_tokens(phrase))
        for phrase in SEARCH_PHRASE_ALIASES
    }
    return any(
        terms[index:index + len(phrase)] == phrase
        for phrase in phrases
        for index in range(len(terms) - len(phrase) + 1)
    )


def search_term_matches(term: str, available_words: set[str]) -> bool:
    """Match a literal word or a familiar task alias against app metadata."""
    if any(word.startswith(term) for word in available_words):
        return True
    for alias in SEARCH_ALIASES.get(term, ()):
        alias_words = search_tokens(alias)
        if alias_words and all(
            any(word.startswith(alias_word) for word in available_words)
            for alias_word in alias_words
        ):
            return True
    return False


def app_matches_search(name: str, description: str, desktop_id: str, query: str) -> bool:
    """Match every query word using app metadata and beginner-friendly aliases."""
    terms = search_tokens(query)
    if not terms:
        return True

    available_words: set[str] = set()
    for value in (name, description, desktop_id):
        available_words.update(search_tokens(value))

    normalized_query = " ".join(terms)
    # Consume the longest matching phrases first. This prevents a short
    # phrase such as "nao responde" from partially consuming
    # "aplicativo nao responde" and leaving a generic word behind.
    remaining = normalized_query
    matched_aliases = []
    for phrase, aliases in sorted(
        SEARCH_PHRASE_ALIASES.items(),
        key=lambda item: len(search_tokens(item[0])),
        reverse=True,
    ):
        pattern = rf"(?<!\w){re.escape(phrase)}(?!\w)"
        if re.search(pattern, remaining):
            remaining = re.sub(pattern, " ", remaining, count=1)
            matched_aliases.append(aliases)

    if matched_aliases:
        # A recovery phrase is a strong intent signal. Do not require words
        # naming the affected application (for example, "Firefox") to also
        # appear in the task manager's own metadata.
        return any(
            all(
                any(word.startswith(alias_word) for word in available_words)
                for alias_word in search_tokens(alias)
            )
            for aliases in matched_aliases
            for alias in aliases
        )


    return all(search_term_matches(term, available_words) for term in terms)


def all_desktop_apps() -> list[Gio.DesktopAppInfo]:
    """Return visible desktop entries from XDG application directories."""
    roots = [Path(GLib.get_user_data_dir()) / "applications"]
    roots.extend(Path(root) / "applications" for root in GLib.get_system_data_dirs())
    apps: dict[str, Gio.DesktopAppInfo] = {}
    for root in roots:
        if not root.is_dir():
            continue
        try:
            paths = root.rglob("*.desktop")
            for path in paths:
                try:
                    try:
                        info = Gio.DesktopAppInfo.new_from_filename(str(path))
                    except TypeError:
                        # PyGObject raises TypeError when the underlying
                        # GIO constructor returns NULL for an invalid or
                        # unsupported desktop entry. Skip that entry and
                        # keep scanning the remaining applications.
                        continue
                    if info is None or not info.should_show():
                        continue
                    desktop_id = info.get_id() or path.name
                    if desktop_id == "brasil-start-menu.desktop":
                        continue
                    apps.setdefault(desktop_id, info)
                except (GLib.Error, OSError):
                    continue
        except OSError:
            continue
    return sorted(apps.values(), key=lambda item: (item.get_name() or "").casefold())


def app_priority(info: Gio.DesktopAppInfo) -> tuple[int, str]:
    identity = " ".join((info.get_id() or "", info.get_name() or "")).casefold()
    for position, terms in enumerate(PRIORITY_TERMS):
        if any(term in identity for term in terms):
            return position, (info.get_name() or "").casefold()
    return len(PRIORITY_TERMS), (info.get_name() or "").casefold()



def menu_size_for_resolution(width: int, height: int) -> dict[str, int]:
    """Choose a compact menu profile that fits the available display resolution."""
    if width <= 1152 or height <= 700:
        profile = (480, 520, 260, 190, 5)
    elif width <= 1366 or height <= 768:
        profile = (520, 540, 290, 200, 6)
    elif width <= 1600 or height <= 900:
        profile = (560, 560, 320, 210, 7)
    elif width <= 1920 or height <= 1080:
        profile = (600, 580, 345, 225, 8)
    else:
        profile = (640, 600, 370, 240, 8)
    menu_width, menu_height, left_width, right_width, app_limit = profile
    actual_width = min(menu_width, max(1, width - 24))
    # Preserve the standard proportions, but shrink both panes together on
    # unusually narrow displays so their combined minimum requests cannot
    # force the menu wider than the available screen area.
    pane_budget = max(1, actual_width - 24)
    preferred_panes = left_width + right_width
    if preferred_panes > pane_budget:
        left_width = max(1, round(pane_budget * left_width / preferred_panes))
        right_width = max(1, pane_budget - left_width)
    return {
        "width": actual_width,
        # Keep a 16 px top margin and reserve the full bottom panel. Earlier
        # fixed caps left excessive unused space on common 600p/768p screens.
        "height": min(menu_height, max(1, height - PANEL_HEIGHT - 16)),
        "left_width": left_width,
        "right_width": right_width,
        "app_limit": app_limit,
    }

def special_directory(user_directory: GLib.UserDirectory, fallback: str) -> str:
    path = GLib.get_user_special_dir(user_directory)
    if not path:
        path = os.path.join(GLib.get_home_dir(), fallback)
    return path


class BrasilStartMenuWindow(Gtk.ApplicationWindow):
    def __init__(self, application: Gtk.Application):
        super().__init__(application=application, title="Menu BRASIL")
        screen = self.get_screen()
        monitor = screen.get_primary_monitor()
        self.monitor_geometry = screen.get_monitor_geometry(monitor)
        self.menu_layout = menu_size_for_resolution(
            self.monitor_geometry.width, self.monitor_geometry.height
        )
        self.set_default_size(self.menu_layout["width"], self.menu_layout["height"])
        self.set_size_request(self.menu_layout["width"], self.menu_layout["height"])
        self.set_resizable(False)
        self.set_decorated(False)
        self.set_keep_above(True)
        self.set_skip_taskbar_hint(True)
        self.set_skip_pager_hint(True)
        # This is an undecorated, anchored application window, not a
        # WM-managed popup menu. POPUP_MENU can be non-focusable in Xfwm4;
        # then focus-out fires immediately and the search window vanishes.
        self.set_type_hint(Gdk.WindowTypeHint.NORMAL)
        self.set_accept_focus(True)
        self.set_focus_on_map(True)
        self.get_style_context().add_class("brasil-start-menu")

        settings = Gtk.Settings.get_default()
        theme_name = settings.get_property("gtk-theme-name") if settings else ""
        self.dark_mode = "escuro" in (theme_name or "").casefold()
        if self.dark_mode:
            self.get_style_context().add_class("dark")
        if settings is not None:
            settings.connect("notify::gtk-theme-name", self.on_gtk_theme_changed)
        self.load_css()

        self.apps = all_desktop_apps()
        self.apps_by_id = {item.get_id(): item for item in self.apps if item.get_id()}
        self.show_all_apps = False
        self.window_is_closing = False
        self.focus_close_source = 0
        self.ignore_focus_out_until = 0
        self.power_menu_open = False

        self.build_interface()
        self.connect("delete-event", self.on_delete)
        self.connect("focus-in-event", self.on_focus_in)
        self.connect("focus-out-event", self.on_focus_out)
        self.connect("hide", self.on_window_hidden)
        self.connect("key-press-event", self.on_key_press)

    def load_css(self) -> None:
        provider = Gtk.CssProvider()
        # Load both variants once; the GTK theme notification toggles the
        # window's .dark class without reconstructing the menu or restarting GTK.
        css = LIGHT_CSS + DARK_CSS
        provider.load_from_data(css.encode("utf-8"))
        Gtk.StyleContext.add_provider_for_screen(
            self.get_screen(), provider, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION
        )
        self.css_provider = provider

    def on_gtk_theme_changed(self, settings: Gtk.Settings, _property) -> None:
        """Update the menu palette when XFCE changes the active GTK3 theme."""
        theme_name = settings.get_property("gtk-theme-name") or ""
        self.dark_mode = "escuro" in theme_name.casefold()
        style = self.get_style_context()
        if self.dark_mode:
            style.add_class("dark")
        else:
            style.remove_class("dark")

    def build_interface(self) -> None:
        shell = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=0)
        shell.get_style_context().add_class("menu-shell")
        self.add(shell)

        body = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=0)
        body.get_style_context().add_class("menu-body")
        shell.pack_start(body, True, True, 0)

        # Windows 7-inspired two-column composition: white program list on
        # the left, blue navigation/account rail on the right.
        left = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4)
        left.set_size_request(self.menu_layout["left_width"], -1)
        left.get_style_context().add_class("programs-pane")
        right = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=2)
        right.set_size_request(self.menu_layout["right_width"], -1)
        right.get_style_context().add_class("places-pane")
        body.pack_start(left, True, True, 0)
        body.pack_start(right, False, False, 0)

        real_name = GLib.get_real_name() or GLib.get_user_name() or "Usuário"
        if real_name.strip().casefold() in ("debian live user", "live user", "user"):
            real_name = GLib.get_user_name() or "Usuário"
        header = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=9)
        header.get_style_context().add_class("menu-header")
        header.set_size_request(-1, 58)
        avatar = Gtk.Image.new_from_icon_name("avatar-default", Gtk.IconSize.DIALOG)
        avatar.set_pixel_size(40)
        header.pack_start(avatar, False, False, 2)
        name_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=2)
        name = Gtk.Label(label=real_name)
        name.set_xalign(0)
        name.set_ellipsize(Pango.EllipsizeMode.END)
        name.get_style_context().add_class("header-name")
        brand = Gtk.Label(label="BRASIL Linux")
        brand.set_xalign(0)
        brand.get_style_context().add_class("header-brand")
        name_box.pack_start(name, True, True, 0)
        name_box.pack_start(brand, True, True, 0)
        header.pack_start(name_box, True, True, 0)
        right.pack_start(header, False, False, 0)

        self.programs_title = Gtk.Label(label="Programas mais usados")
        self.programs_title.set_xalign(0)
        self.programs_title.get_style_context().add_class("section-title")
        left.pack_start(self.programs_title, False, False, 0)

        self.program_list = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=1)
        scroll = Gtk.ScrolledWindow()
        scroll.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC)
        scroll.set_shadow_type(Gtk.ShadowType.NONE)
        scroll.set_min_content_height(max(150, self.menu_layout["height"] - 205))
        scroll.add(self.program_list)
        left.pack_start(scroll, True, True, 0)

        self.all_programs_button = Gtk.Button(label="Ver todos os programas  ›")
        self.all_programs_button.set_relief(Gtk.ReliefStyle.NONE)
        self.all_programs_button.get_style_context().add_class("all-programs")
        self.all_programs_button.connect("clicked", self.toggle_all_programs)
        left.pack_start(self.all_programs_button, False, False, 0)

        places_scroll = Gtk.ScrolledWindow()
        places_scroll.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC)
        places_scroll.set_shadow_type(Gtk.ShadowType.NONE)
        places_scroll.set_min_content_height(max(120, self.menu_layout["height"] - 150))
        places_content = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=2)
        places_title = Gtk.Label(label="Pastas e configurações")
        places_title.set_xalign(0)
        places_title.get_style_context().add_class("section-title")
        places_content.pack_start(places_title, False, False, 0)
        self.build_places(places_content)
        places_scroll.add(places_content)
        right.pack_start(places_scroll, True, True, 0)

        footer = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        footer.get_style_context().add_class("menu-footer")
        self.search_entry = Gtk.SearchEntry()
        self.search_entry.set_placeholder_text("Busque: internet, texto, Wi-Fi, tela...")
        self.search_entry.get_style_context().add_class("search-entry")
        self.search_entry.connect("search-changed", self.on_search_changed)
        footer.pack_start(self.search_entry, True, True, 0)

        power_button = Gtk.Button(label="Desligar")
        power_button.set_tooltip_text("Opções de energia e sessão")
        power_button.set_relief(Gtk.ReliefStyle.NONE)
        power_button.get_style_context().add_class("power-button")
        power_button.connect("clicked", self.show_power_menu)
        footer.pack_end(power_button, False, False, 0)
        shell.pack_end(footer, False, False, 0)

        self.render_programs()

    def build_places(self, container: Gtk.Box) -> None:
        places = [
            ("Pasta pessoal", "user-home", Gio.File.new_for_path(GLib.get_home_dir()).get_uri()),
            ("Documentos", "folder-documents", Gio.File.new_for_path(special_directory(GLib.UserDirectory.DIRECTORY_DOCUMENTS, "Documentos")).get_uri()),
            ("Imagens", "folder-pictures", Gio.File.new_for_path(special_directory(GLib.UserDirectory.DIRECTORY_PICTURES, "Imagens")).get_uri()),
            ("Músicas", "folder-music", Gio.File.new_for_path(special_directory(GLib.UserDirectory.DIRECTORY_MUSIC, "Músicas")).get_uri()),
            ("Vídeos", "folder-videos", Gio.File.new_for_path(special_directory(GLib.UserDirectory.DIRECTORY_VIDEOS, "Vídeos")).get_uri()),
            ("Downloads", "folder-download", Gio.File.new_for_path(special_directory(GLib.UserDirectory.DIRECTORY_DOWNLOAD, "Downloads")).get_uri()),
            ("Lixeira", "user-trash", "trash:///"),
            ("Computador", "computer", "computer:///"),
            ("Rede", "network-workgroup", "network:///"),
        ]
        for label, icon_name, uri in places:
            self.add_place(container, label, icon_name, uri)

        separator = Gtk.Separator(orientation=Gtk.Orientation.HORIZONTAL)
        container.pack_start(separator, False, False, 7)
        self.add_place(
            container,
            "Comece aqui",
            "help-browser",
            None,
            ["xdg-open", "/usr/share/brasil-linux/ajuda/comecar.html"],
        )
        self.add_place(container, "Configurações", "preferences-system", None, ["xfce4-settings-manager"])
        self.add_place(container, "Atualizações", "software-update-available", None, ["gnome-software", "--mode=updates"])
        self.add_place(container, "Tela e monitores", "video-display", None, ["xfce4-display-settings"])
        self.add_place(container, "Rede e Wi-Fi", "network-wireless", None, ["nm-connection-editor"])
        self.add_place(container, "Impressoras", "printer", None, ["system-config-printer"])
        self.add_place(container, "Bluetooth", "bluetooth", None, ["blueman-manager"])
        self.add_place(container, "Som e microfone", "audio-card", None, ["pavucontrol"])
        self.add_place(container, "Acessibilidade", "preferences-desktop-accessibility", None, ["xfce4-accessibility-settings"])
        self.add_place(container, "Programas padrão", "applications-default", None, ["exo-preferred-applications"])

    def add_place(
        self,
        container: Gtk.Box,
        label: str,
        icon_name: str,
        uri: str | None,
        command: list[str] | None = None,
    ) -> None:
        button = Gtk.Button()
        button.set_relief(Gtk.ReliefStyle.NONE)
        button.get_style_context().add_class("place-row")
        row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=9)
        icon = Gtk.Image.new_from_icon_name(icon_name, Gtk.IconSize.LARGE_TOOLBAR)
        icon.set_pixel_size(24)
        text = Gtk.Label(label=label)
        text.set_xalign(0)
        text.get_style_context().add_class("place-label")
        row.pack_start(icon, False, False, 0)
        row.pack_start(text, True, True, 0)
        button.add(row)
        if uri:
            button.connect("clicked", lambda _button, target=uri: self.open_uri(target))
        elif command:
            button.connect("clicked", lambda _button, argv=command: self.open_command(argv))
        container.pack_start(button, False, False, 0)

    def current_app_list(self) -> list[Gio.DesktopAppInfo]:
        query = self.search_entry.get_text().strip()
        if query:
            return [
                app for app in self.apps
                if app_matches_search(
                    app.get_name() or "",
                    app.get_description() or "",
                    app.get_id() or "",
                    query,
                )
            ]
        if self.show_all_apps:
            return self.apps
        return sorted(self.apps, key=app_priority)[:self.menu_layout["app_limit"]]

    def render_programs(self) -> None:
        for child in self.program_list.get_children():
            self.program_list.remove(child)

        query = self.search_entry.get_text().strip()
        apps = self.current_app_list()
        if query:
            if is_recovery_search(query):
                hint = Gtk.Label(
                    label=(
                        "O aplicativo pode voltar a responder. Aguarde e tente salvar "
                        "seu trabalho. Se continuar travado, tente fechá-lo normalmente. "
                        "Encerrar o processo pelo Gerenciador de tarefas é o último recurso "
                        "e pode causar perda de dados não salvos."
                    )
                )
                hint.set_xalign(0)
                hint.set_line_wrap(True)
                hint.set_margin_bottom(8)
                hint.get_style_context().add_class("empty-label")
                self.program_list.pack_start(hint, False, False, 4)
            title = "Resultados da pesquisa"
        elif self.show_all_apps:
            title = "Todos os programas"
        else:
            title = "Programas mais usados"
        # Keep the pane label informative without changing the panel configuration.
        children = self.program_list.get_children()
        if not apps:
            empty = Gtk.Label(label="Nenhum programa encontrado.")
            empty.set_xalign(0)
            empty.get_style_context().add_class("empty-label")
            self.program_list.pack_start(empty, False, False, 0)
        else:
            for info in apps:
                self.add_program(info)
        self.program_list.show_all()
        self.all_programs_button.set_label(
            "Ver programas mais usados  ‹" if self.show_all_apps else "Ver todos os programas  ›"
        )
        self.all_programs_button.set_sensitive(not bool(query))
        self.programs_title.set_text(title)

    def add_program(self, info: Gio.DesktopAppInfo) -> None:
        button = Gtk.Button()
        button.set_relief(Gtk.ReliefStyle.NONE)
        button.get_style_context().add_class("program-row")
        row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=9)

        icon = Gtk.Image()
        app_icon = info.get_icon()
        if app_icon is not None:
            icon.set_from_gicon(app_icon, Gtk.IconSize.DIALOG)
        else:
            icon.set_from_icon_name("application-x-executable", Gtk.IconSize.DIALOG)
        icon.set_pixel_size(28)

        label = Gtk.Label(label=info.get_name() or info.get_id() or "Aplicativo")
        label.set_xalign(0)
        label.set_ellipsize(Pango.EllipsizeMode.END)
        label.get_style_context().add_class("program-label")
        row.pack_start(icon, False, False, 0)
        row.pack_start(label, True, True, 0)
        button.add(row)
        button.set_tooltip_text(info.get_description() or info.get_name())
        button.connect("clicked", lambda _button, app=info: self.launch_app(app))
        self.program_list.pack_start(button, False, False, 0)

    def toggle_all_programs(self, _button: Gtk.Button) -> None:
        self.show_all_apps = not self.show_all_apps
        self.render_programs()

    def on_search_changed(self, _entry: Gtk.SearchEntry) -> None:
        self.render_programs()

    def launch_app(self, info: Gio.DesktopAppInfo) -> None:
        try:
            info.launch([], None)
            self.hide()
        except GLib.Error as error:
            self.show_error("Não foi possível abrir o aplicativo.", str(error))

    def open_uri(self, uri: str) -> None:
        try:
            Gio.AppInfo.launch_default_for_uri(uri, None)
            self.hide()
        except GLib.Error as error:
            self.show_error("Não foi possível abrir este local.", str(error))

    def open_command(self, argv: list[str]) -> None:
        executable = GLib.find_program_in_path(argv[0])
        if executable is None:
            self.show_error("Recurso indisponível", "O componente solicitado não está instalado.")
            return
        try:
            subprocess.Popen(
                [executable, *argv[1:]],
                stdin=subprocess.DEVNULL,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                start_new_session=True,
            )
            self.hide()
        except OSError as error:
            self.show_error("Não foi possível iniciar o recurso.", str(error))

    def show_error(self, primary: str, secondary: str) -> None:
        dialog = Gtk.MessageDialog(
            transient_for=self,
            modal=True,
            message_type=Gtk.MessageType.ERROR,
            buttons=Gtk.ButtonsType.CLOSE,
            text=primary,
        )
        dialog.format_secondary_text(secondary)
        dialog.run()
        dialog.destroy()
        self.present()

    def cancel_focus_close(self) -> None:
        if self.focus_close_source:
            GLib.source_remove(self.focus_close_source)
            self.focus_close_source = 0

    def arm_focus_tracking(self) -> None:
        # The panel launcher can cause a brief focus transition while the
        # undecorated window is being presented. Ignore only that opening
        # transition; a pending close is rechecked after the grace period.
        self.ignore_focus_out_until = (
            GLib.get_monotonic_time() + OPEN_FOCUS_GRACE_MS * 1000
        )
        self.cancel_focus_close()

    def on_focus_in(self, _window, _event) -> bool:
        self.cancel_focus_close()
        return False

    def on_focus_out(self, _window, _event) -> bool:
        self.schedule_focus_close()
        return False

    def schedule_focus_close(self) -> None:
        if not self.get_visible() or self.power_menu_open:
            return
        self.cancel_focus_close()
        remaining_us = self.ignore_focus_out_until - GLib.get_monotonic_time()
        grace_ms = max(0, (remaining_us + 999) // 1000)
        delay_ms = max(FOCUS_OUT_CLOSE_DELAY_MS, grace_ms)
        self.focus_close_source = GLib.timeout_add(
            delay_ms, self.close_if_focus_left
        )

    def has_visible_transient_window(self) -> bool:
        for window in Gtk.Window.list_toplevels():
            if window is self or not window.get_visible():
                continue
            if window.get_transient_for() is self:
                return True
        return False

    def close_if_focus_left(self) -> bool:
        self.focus_close_source = 0
        if not self.get_visible() or self.power_menu_open:
            return GLib.SOURCE_REMOVE
        if self.has_toplevel_focus() or self.has_visible_transient_window():
            return GLib.SOURCE_REMOVE
        self.hide()
        return GLib.SOURCE_REMOVE

    def on_power_menu_deactivate(self, _menu: Gtk.Menu) -> None:
        self.power_menu_open = False
        self.schedule_focus_close()

    def on_window_hidden(self, *_args) -> None:
        self.cancel_focus_close()
        self.power_menu_open = False

    def show_power_menu(self, button: Gtk.Button) -> None:
        menu = Gtk.Menu()
        menu.connect("deactivate", self.on_power_menu_deactivate)
        self.power_menu_open = True
        actions = [
            ("Bloquear sessão", ["xflock4"]),
            ("Suspender", ["xfce4-session-logout", "--suspend"]),
            ("Encerrar sessão", ["xfce4-session-logout", "--logout"]),
            ("Reiniciar", ["xfce4-session-logout", "--reboot"]),
            ("Desligar", ["xfce4-session-logout", "--halt"]),
        ]
        for label, command in actions:
            item = Gtk.MenuItem(label=label)
            item.connect("activate", lambda _item, argv=command: self.open_command(argv))
            menu.append(item)
        menu.show_all()
        menu.popup_at_widget(button, Gdk.Gravity.SOUTH_WEST, Gdk.Gravity.NORTH_WEST, None)

    def on_delete(self, *_args) -> bool:
        self.hide()
        return True

    def on_key_press(self, _window, event) -> bool:
        if event.keyval == Gdk.KEY_Escape:
            self.hide()
            return True
        return False

    def position_at_panel(self) -> None:
        geometry = self.monitor_geometry
        width, height = self.get_size()
        x = geometry.x
        y = geometry.y + geometry.height - height - PANEL_HEIGHT
        self.move(x, max(geometry.y, y))

    def focus_search(self) -> bool:
        if self.get_visible():
            self.search_entry.grab_focus()
        return GLib.SOURCE_REMOVE


class BrasilStartMenuApp(Gtk.Application):
    def __init__(self):
        super().__init__(application_id=APP_ID, flags=Gio.ApplicationFlags.FLAGS_NONE)
        self.window: BrasilStartMenuWindow | None = None

    def do_activate(self) -> None:
        if self.window is None:
            self.window = BrasilStartMenuWindow(self)
        if self.window.get_visible():
            self.window.hide()
            return
        self.window.arm_focus_tracking()
        self.window.show_all()
        self.window.present()
        self.window.position_at_panel()
        GLib.idle_add(self.window.focus_search)


def main() -> int:
    app = BrasilStartMenuApp()
    return app.run(sys.argv)


if __name__ == "__main__":
    raise SystemExit(main())
