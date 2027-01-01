#!/usr/bin/env python3
"""Check the packaged beginner guide has valid navigation and core help topics."""
from html.parser import HTMLParser
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[2]
GUIDE = ROOT / "build/brasil-xfce-branding/brasil-comecar.html"


class GuideParser(HTMLParser):
    def __init__(self):
        super().__init__()
        self.ids = set()
        self.links = []
        self.text = []

    def handle_starttag(self, tag, attrs):
        values = dict(attrs)
        if "id" in values:
            self.ids.add(values["id"])
        if tag == "a" and values.get("href", "").startswith("#"):
            self.links.append(values["href"][1:])

    def handle_data(self, data):
        self.text.append(data)


def fail(message):
    print(message, file=sys.stderr)
    raise SystemExit(1)


parser = GuideParser()
parser.feed(GUIDE.read_text(encoding="utf-8"))
parser.close()

if not parser.ids or not parser.links:
    fail("Beginner guide is missing section IDs or navigation links.")

missing = sorted(set(parser.links) - parser.ids)
if missing:
    fail("Beginner guide has navigation links without matching sections: " + ", ".join(missing))

unlinked = sorted(parser.ids - set(parser.links))
if unlinked:
    fail("Beginner guide has sections missing from navigation: " + ", ".join(unlinked))

content = " ".join(parser.text).casefold()
for phrase in (
    "conectar ao wi-fi",
    "loja de aplicativos",
    "encontrar e organizar arquivos",
    "alt + tab",
    "ajustar resolução e monitores",
    "gerenciador de tarefas",
    "desligar, reiniciar ou sair",
    "relatar um problema",
):
    if phrase not in content:
        fail(f"Beginner guide is missing an essential help topic: {phrase}")

print("Beginner guide navigation and essential help topics are valid.")
