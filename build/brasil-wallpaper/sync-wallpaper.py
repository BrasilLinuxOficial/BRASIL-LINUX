#!/usr/bin/python3
"""Switch only the BRASIL Linux wallpaper when the Plasma color scheme changes."""

from __future__ import annotations

import argparse
import configparser
import ctypes
import json
import os
import select
import shutil
import struct
import subprocess
import sys
import time
from pathlib import Path
from urllib.parse import unquote, urlsplit

CONFIG_DIR = Path.home() / ".config"
COLOR_CONFIG = CONFIG_DIR / "kdeglobals"
PLASMA_CONFIG = CONFIG_DIR / "plasma-org.kde.plasma.desktop-appletsrc"
LIGHT_DIR = Path(
    os.environ.get(
        "BRASIL_WALLPAPER_LIGHT_DIR",
        "/usr/share/desktop-base/brasil-theme/wallpaper/contents/images",
    )
).resolve()
DARK_DIR = Path(
    os.environ.get(
        "BRASIL_WALLPAPER_DARK_DIR",
        "/usr/share/wallpapers/BRASIL-Linux-Dark/contents/images",
    )
).resolve()

IN_CLOSE_WRITE = 0x00000008
IN_MOVED_TO = 0x00000080
IN_CREATE = 0x00000100
IN_ATTRIB = 0x00000004
IN_Q_OVERFLOW = 0x00004000
EVENT_HEADER = struct.Struct("iIII")
WATCHED_FILES = {COLOR_CONFIG.name, PLASMA_CONFIG.name}
LEGACY_WALLPAPER_STEMS = {
    "1920x1080", "2560x1440", "3840x2160", "7680x4320",
    "3840x2400", "3840x2560", "3840x2880", "5120x2160",
    "7680x2160", "2160x3840",
}


def read_ini(path: Path) -> configparser.ConfigParser:
    parser = configparser.ConfigParser(interpolation=None, strict=False)
    parser.optionxform = str
    try:
        parser.read(path, encoding="utf-8")
    except (OSError, configparser.Error):
        pass
    return parser


def color_scheme_is_dark(home: Path) -> bool | None:
    settings = read_ini(home / ".config" / "kdeglobals")
    scheme = settings.get("General", "ColorScheme", fallback="").strip()
    if not scheme:
        return None

    data_home = Path(os.environ.get("XDG_DATA_HOME", home / ".local" / "share"))
    data_dirs = os.environ.get("XDG_DATA_DIRS", "/usr/local/share:/usr/share").split(":")
    candidates: list[Path] = []
    if scheme.endswith(".colors"):
        candidate = Path(scheme).expanduser()
        if candidate.is_absolute():
            candidates.append(candidate)
        else:
            candidates.append(data_home / "color-schemes" / candidate)
    else:
        candidates.append(data_home / "color-schemes" / f"{scheme}.colors")
        for directory in data_dirs:
            if directory:
                candidates.append(Path(directory) / "color-schemes" / f"{scheme}.colors")

    for candidate in candidates:
        if not candidate.is_file():
            continue
        palette = read_ini(candidate)
        value = palette.get("Colors:Window", "BackgroundNormal", fallback="")
        components = value.split(",")
        if len(components) < 3:
            continue
        try:
            red, green, blue = (max(0, min(255, int(part.strip()))) for part in components[:3])
        except ValueError:
            continue

        def linear(channel: int) -> float:
            value = channel / 255.0
            return value / 12.92 if value <= 0.04045 else ((value + 0.055) / 1.055) ** 2.4

        luminance = (
            0.2126 * linear(red)
            + 0.7152 * linear(green)
            + 0.0722 * linear(blue)
        )
        return luminance < 0.40

    normalized = scheme.lower()
    if any(token in normalized for token in ("dark", "night", "noir")):
        return True
    if any(token in normalized for token in ("light", "day", "classic")):
        return False
    return None


def local_image_path(value: str) -> Path | None:
    parsed = urlsplit(value)
    if parsed.scheme == "file":
        path = unquote(parsed.path)
    elif not parsed.scheme:
        path = value
    else:
        return None
    if not path:
        return None
    return Path(path).expanduser().resolve()


def wallpaper_switch_map(home: Path) -> tuple[bool | None, dict[str, str]]:
    is_dark = color_scheme_is_dark(home)
    if is_dark is None or not PLASMA_CONFIG.is_file():
        return is_dark, {}

    config = read_ini(PLASMA_CONFIG)
    targets: dict[str, str] = {}
    for section in config.sections():
        suffix = "][Wallpaper][org.kde.image][General"
        if not section.startswith("Containments][") or not section.endswith(suffix):
            continue

        containment = section[: -len(suffix)]
        if config.get(containment, "wallpaperplugin", fallback="") != "org.kde.image":
            continue

        current_value = config.get(section, "Image", fallback="").strip()
        if not current_value:
            continue
        current_path = local_image_path(current_value)
        if current_path is None:
            continue

        if current_path.is_relative_to(LIGHT_DIR):
            source_dir, target_dir = LIGHT_DIR, DARK_DIR
        elif current_path.is_relative_to(DARK_DIR):
            source_dir, target_dir = DARK_DIR, LIGHT_DIR
        else:
            # Preserve user-selected wallpapers outside the two BRASIL directories.
            continue

        if current_path.suffix.lower() == ".svg" and current_path.stem in LEGACY_WALLPAPER_STEMS:
            # Upgrade an existing installation from the previous vector artwork
            # to the new photographic pair, even if the old SVG was removed.
            target_dir = DARK_DIR if is_dark else LIGHT_DIR
            target_path = target_dir / "1920x1080.jpg"
        elif current_path.name == "1920x1080.jpg":
            should_be_dark = is_dark
            currently_dark = source_dir == DARK_DIR
            if currently_dark == should_be_dark:
                continue
            target_path = target_dir / current_path.name
        else:
            continue
        if not target_path.is_file():
            continue
        targets[current_value] = target_path.as_uri()

    return is_dark, targets


def plasma_script(targets: dict[str, str]) -> str:
    encoded = json.dumps(targets, ensure_ascii=True, separators=(",", ":"))
    return f"""var brasilWallpaperTargets = {encoded};
var brasilWallpaperDesktops = desktops();
for (var brasilWallpaperIndex = 0; brasilWallpaperIndex < brasilWallpaperDesktops.length; brasilWallpaperIndex++) {{
    var brasilWallpaperDesktop = brasilWallpaperDesktops[brasilWallpaperIndex];
    if (brasilWallpaperDesktop.wallpaperPlugin !== "org.kde.image") {{
        continue;
    }}
    brasilWallpaperDesktop.currentConfigGroup = Array("Wallpaper", "org.kde.image", "General");
    var brasilWallpaperCurrent = brasilWallpaperDesktop.readConfig("Image", "");
    var brasilWallpaperTarget = brasilWallpaperTargets[brasilWallpaperCurrent];
    if (brasilWallpaperTarget && brasilWallpaperTarget !== brasilWallpaperCurrent) {{
        brasilWallpaperDesktop.writeConfig("Image", brasilWallpaperTarget);
    }}
}}
"""


def synchronize(dry_run: bool = False) -> dict[str, object]:
    is_dark, targets = wallpaper_switch_map(Path.home())
    result: dict[str, object] = {
        "dark_scheme": is_dark,
        "changes": targets,
    }
    if dry_run:
        result["script"] = plasma_script(targets)
        print(json.dumps(result, ensure_ascii=False, sort_keys=True))
        return result
    if not targets:
        return result

    busctl = shutil.which("busctl")
    if not busctl:
        return result

    command = [
        busctl,
        "--user",
        "call",
        "org.kde.plasmashell",
        "/PlasmaShell",
        "org.kde.PlasmaShell",
        "evaluateScript",
        "s",
        plasma_script(targets),
    ]
    # Plasma may still be starting when its autostart entry is launched.
    for attempt in range(10):
        try:
            completed = subprocess.run(
                command,
                check=False,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                timeout=8,
            )
        except (OSError, subprocess.TimeoutExpired):
            completed = None
        if completed is not None and completed.returncode == 0:
            break
        if attempt < 9:
            time.sleep(2)
    return result


def event_names(data: bytes) -> set[str]:
    names: set[str] = set()
    offset = 0
    while offset + EVENT_HEADER.size <= len(data):
        _watch, mask, _cookie, name_length = EVENT_HEADER.unpack_from(data, offset)
        offset += EVENT_HEADER.size
        raw_name = data[offset : offset + name_length].split(b"\0", 1)[0]
        offset += name_length
        if mask & IN_Q_OVERFLOW:
            names.update(WATCHED_FILES)
        elif raw_name:
            names.add(os.fsdecode(raw_name))
    return names


def watch_config_changes() -> None:
    if not CONFIG_DIR.is_dir():
        return
    libc = ctypes.CDLL(None, use_errno=True)
    libc.inotify_init1.argtypes = [ctypes.c_int]
    libc.inotify_init1.restype = ctypes.c_int
    libc.inotify_add_watch.argtypes = [ctypes.c_int, ctypes.c_char_p, ctypes.c_uint32]
    libc.inotify_add_watch.restype = ctypes.c_int

    fd = libc.inotify_init1(os.O_NONBLOCK | os.O_CLOEXEC)
    if fd < 0:
        raise OSError(ctypes.get_errno(), "inotify_init1 failed")
    try:
        mask = IN_CLOSE_WRITE | IN_MOVED_TO | IN_CREATE | IN_ATTRIB
        watch_descriptor = libc.inotify_add_watch(fd, os.fsencode(CONFIG_DIR), mask)
        if watch_descriptor < 0:
            raise OSError(ctypes.get_errno(), "inotify_add_watch failed")

        while True:
            readable, _, _ = select.select([fd], [], [])
            if not readable:
                continue
            changed = False
            while True:
                try:
                    data = os.read(fd, 65536)
                except BlockingIOError:
                    break
                if not data:
                    break
                if event_names(data) & WATCHED_FILES:
                    changed = True
            if changed:
                # KDE writes settings atomically; wait for the final file to settle.
                time.sleep(0.3)
                synchronize()
    finally:
        os.close(fd)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--once", action="store_true", help="Perform one synchronization and exit")
    parser.add_argument("--dry-run", action="store_true", help="Print the intended change without contacting Plasma")
    args = parser.parse_args()

    try:
        synchronize(dry_run=args.dry_run)
        if not args.once and not args.dry_run:
            watch_config_changes()
    except (OSError, ValueError, configparser.Error) as error:
        print(f"brasil-wallpaper-sync: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
