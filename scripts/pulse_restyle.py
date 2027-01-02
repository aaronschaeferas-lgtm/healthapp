#!/usr/bin/env python3
"""Mechanische Pulse-Umstellung einzelner View-Dateien (siehe design/PULSE_UMBAU.md).

Aufruf: python3 scripts/pulse_restyle.py <datei.swift> [...]

- Radien: feste `RoundedRectangle(cornerRadius: N)` -> Pulse-Raster (Karten 16, große Flächen 24,
  kleine Kacheln 8).
- Weiße Hauptknöpfe (`.background(AppPalette.textPrimary, in: RoundedRectangle…)`) -> Teal-Pille.
- Verlaufsflächen „Farbe → Weiß“ als Kartenhintergrund -> Surface 1.
- Negative Laufweite unter großen Zahlen (ab 34 pt, jetzt Barlow Bold) entfernt.
- Einzeilige `.shadow(...)`-Modifier entfernt (keine Schatten, kein Schein).

Gibt je Datei die Anzahl der Änderungen aus; alles Weitere (Anordnung, Überschriften) bleibt Handarbeit.
"""
import re
import sys


def radius(match: re.Match) -> str:
    value = float(match.group(1))
    if value >= 30:
        new = "AppPalette.radiusSheet"
    elif value >= 17:
        new = "AppPalette.radiusCard"
    elif value >= 9:
        new = "AppPalette.radiusSub"
    else:
        return match.group(0)
    return f"RoundedRectangle(cornerRadius: {new}"


RULES = [
    (re.compile(r"RoundedRectangle\(cornerRadius: ([0-9]+(?:\.[0-9]+)?)(?=[,)])"), radius),
    (re.compile(r"\.background\(AppPalette\.textPrimary, in: RoundedRectangle\(cornerRadius: [^)]*\)\)"),
     lambda m: ".background(AppPalette.fillSuccess, in: Capsule())"),
    # Große Zahlen (ab 34 pt Barlow Bold): die alte negative Laufweite dünner Schnitte entfällt.
    (re.compile(r"(\.font\(AppPalette\.font\((?:3[4-9]|[4-9][0-9]|1[0-9][0-9])(?:\.[0-9]+)?, \.[a-zA-Z]+\)\))\n[ \t]*\.tracking\(-[0-9.]+\)"),
     lambda m: m.group(1)),
    # Pulse: keine Schatten und kein farbiger Schein (einzeilige `.shadow(...)`-Modifier).
    (re.compile(r"\n[ \t]*\.shadow\([^\n]*\)[ \t]*(?=\n)"), lambda m: ""),
    (re.compile(r"LinearGradient\(colors: \[[^\]\n]*?\.opacity\([0-9.]+\), Color\.white\.opacity\([0-9.]+\)\], "
                r"startPoint: \.topLeading, endPoint: \.bottomTrailing\)"),
     lambda m: "AppPalette.surface"),
]


def main() -> None:
    for path in sys.argv[1:]:
        with open(path, encoding="utf-8") as handle:
            text = handle.read()
        total = 0
        for pattern, replace in RULES:
            text, count = pattern.subn(replace, text)
            total += count
        with open(path, "w", encoding="utf-8") as handle:
            handle.write(text)
        print(f"{total:4d}  {path}")


if __name__ == "__main__":
    main()
