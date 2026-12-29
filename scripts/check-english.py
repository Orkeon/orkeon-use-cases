#!/usr/bin/env python3
"""Check that what this repository publishes is written in English (ADR-001).

    python3 -I scripts/check-english.py

Reads every text file git tracks or would track, and the names of all files. Two
rules, each with a short list of reviewed exceptions held in this file:

  * a word that carries a French accent and is not a known name;
  * a line that holds one unmistakably French word or elision, or two French function words.

It cannot read an image, and it cannot tell a clumsy translation from a good one:
both are left to a reviewer. An exception is a WORD or a PHRASE read in its
source first, never a path: a path would silence every later slip in that file.

Exit 0 when nothing is found, 1 otherwise; every finding is `file:line: what`.
"""

from __future__ import annotations

import re
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent if HERE.name == "scripts" else HERE
SELF = "scripts/check-english.py"

BINARY = {".webp", ".png", ".jpg", ".jpeg", ".gif", ".ico", ".zip", ".pdf"}

# Names of the sample data and of the places it invents, and loanwords English keeps. A person's
# or a place's accented name is added here, in lowercase, by the change that brings it.
NAMES = {"alès", "café", "naïve", "nîmes", "résumé", "rhône"}

# Phrases that hold French words and are a name, a code or a quotation of code.
PHRASES = ("Mairie de Sernhac", "Groupe Perrin", "Atelier Fabre")

ACCENTED = re.compile(r"[A-Za-zÀ-ÖØ-öø-ÿŒœ]*[àâçéèêëîïôûùüÿœæÀÂÇÉÈÊËÎÏÔÛÙÜŸŒÆ][A-Za-zÀ-ÖØ-öø-ÿŒœ]*")
STRONG = re.compile(
    r"\b(?:aujourd|avec|aucun|aucune|bonjour|cette|dossier|erreur|exemple|fichier|fichiers|"
    r"merci|nous|oui|puis|quand|réponse|sont|toujours|votre|vous)\b",
    re.IGNORECASE,
)
# An article or a pronoun cut before a vowel: it needs no accent, and the word after it may be English.
ELISION = re.compile(r"(?<![\w'’%\\\"])(?:[cdjln]|qu)['’][aeiouhyàâéèêëîïôûù]\w{2,}", re.IGNORECASE)
FUNCTION = re.compile(r"\b(?:au|aux|ce|dans|des|du|elle|est|et|il|la|le|les|mais|ne|ou|par|pas|pour|que|qui|sa|ses|son|sur|un|une)\b")


def files() -> list[str]:
    done = subprocess.run(
        ["git", "-C", str(ROOT), "ls-files", "-z", "--cached", "--others", "--exclude-standard"],
        check=True, capture_output=True,
    )
    return sorted({name for name in done.stdout.decode("utf-8").split("\0") if name})


def findings(text: str) -> list[str]:
    # A log quotes JSON: `\\nword` is a line break and a word, not one word.
    text = re.sub(r"\\+(?:u00a0|[nrt])", " ", text)
    for phrase in PHRASES:
        text = text.replace(phrase, "")
    found = [
        f"accented word {word!r}"
        for word in ACCENTED.findall(text)
        if word.lower() not in NAMES
    ]
    found += [f"French word {word!r}" for word in STRONG.findall(text)]
    found += [f"French elision {word!r}" for word in ELISION.findall(text)]
    small = set(FUNCTION.findall(text))
    if len(small) >= 2:
        found.append(f"French function words {', '.join(sorted(small))}")
    return found


def main() -> int:
    # A Windows console is not UTF-8 by default, and a finding quotes accented words.
    sys.stdout.reconfigure(encoding="utf-8")
    problems = 0
    read = 0
    for name in files():
        path = ROOT / name
        if not path.is_file():
            continue
        for what in findings(re.sub(r"[/._-]", " ", name)):
            print(f"{name}: in the file name, {what}")
            problems += 1
        if name == SELF or path.suffix.lower() in BINARY:
            continue
        try:
            text = path.read_text(encoding="utf-8")
        except UnicodeDecodeError:
            print(f"{name}: not UTF-8")
            problems += 1
            continue
        read += 1
        for number, line in enumerate(text.splitlines(), 1):
            for what in findings(line):
                print(f"{name}:{number}: {what}")
                problems += 1
    print(f"english: {read} text file(s) read, {problems} finding(s).")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
