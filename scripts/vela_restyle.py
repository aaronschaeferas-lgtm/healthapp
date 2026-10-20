#!/usr/bin/env python3
"""Vela-Umstellung (Phase 4/6): ersetzt in den übergebenen Swift-Dateien alte AppPalette-/Pulse-Aufrufe
mechanisch durch Vela-Tokens. Danach von Hand: Kopf, Fortschritt, Hauptknöpfe, Anordnung.

    python3 scripts/vela_restyle.py <datei.swift> [...]

Ersetzt:
- AppPalette.font/headline/body/display(<Zahl>, <Gewicht>) → VelaFont-Stufe nach Größe (und Gewicht)
- AppPalette.number(<Zahl>, …) → VelaFont.display*/titleM
- Zeilen `.pulseHeadline(<Zahl>)` (Versalien) entfallen
- AppPalette-Farben → VelaColor, Radien → VelaRadius
- PlayfulPressStyle(…) → VelaPlainPressStyle()
- .font(.system(size: <Zahl>, …)) → Text-Stil nach Größe (für SF-Symbole)
"""
import re
import sys

BOLD = {"bold", "heavy", "semibold", "black"}


def text_font(size: float, weight: str) -> str:
    bold = weight in BOLD
    if size >= 28:
        return "VelaFont.titleL"
    if size >= 19:
        return "VelaFont.titleM"
    if size >= 16.5:
        return "VelaFont.titleS" if bold else "VelaFont.bodyL"
    if size >= 14.5:
        return "VelaFont.bodyM"
    if size >= 12.5:
        return "VelaFont.label" if bold else "VelaFont.labelRegular"
    if size >= 11:
        return "VelaFont.caption"
    return "VelaFont.micro"


def number_font(size: float) -> str:
    if size >= 100:
        return "VelaFont.displayLive"
    if size >= 76:
        return "VelaFont.displayXL"
    if size >= 56:
        return "VelaFont.displayL"
    if size >= 42:
        return "VelaFont.displayM"
    if size >= 30:
        return "VelaFont.displayS"
    if size >= 19:
        return "VelaFont.titleM"
    return "VelaFont.titleS"


def system_style(size: float) -> str:
    if size <= 11:
        return ".caption2"
    if size <= 13:
        return ".footnote"
    if size <= 15:
        return ".subheadline"
    if size <= 17.5:
        return ".body"
    if size <= 20:
        return ".title3"
    if size <= 24:
        return ".title2"
    return ".title"


COLORS = [
    ("AppPalette.textPrimary", "VelaColor.textPrimary"),
    ("AppPalette.textSecondary", "VelaColor.textSecondary"),
    ("AppPalette.textMuted", "VelaColor.textTertiary"),
    ("AppPalette.onAccent", "VelaColor.textInverse"),
    ("AppPalette.bgApp", "VelaColor.bgBase"),
    ("AppPalette.surfaceAlt", "VelaColor.bgRaised"),
    ("AppPalette.surface", "VelaColor.bgSurface"),
    ("AppPalette.border", "VelaColor.borderDefault"),
    ("AppPalette.line", "VelaColor.borderSubtle"),
    ("AppPalette.fillSuccess", "VelaColor.accentRecovery"),
    ("AppPalette.accentCoral", "VelaColor.accentStrain"),
    ("AppPalette.accentBlue", "VelaColor.accentRecovery"),
    ("AppPalette.accentRed", "VelaColor.accentStrain"),
    ("AppPalette.gold", "VelaColor.stateLowText"),
    ("AppPalette.lilac", "VelaColor.accentRecovery"),
    ("AppPalette.radiusSheet", "VelaRadius.xxl"),
    ("AppPalette.radiusCard", "VelaRadius.xl"),
    ("AppPalette.radiusSub", "VelaRadius.md"),
]

FONT_CALL = re.compile(r"AppPalette\.(?:font|headline|body|display)\(\s*([\d.]+)\s*(?:,\s*(?:weight:\s*)?\.(\w+))?\s*\)")
NUMBER_CALL = re.compile(r"AppPalette\.number\(\s*([\d.]+)\s*(?:,\s*\.(\w+))?\s*\)")
SYSTEM_CALL = re.compile(r"\.font\(\.system\(size:\s*([\d.]+)(?:,\s*weight:\s*\.\w+)?(?:,\s*design:\s*\.\w+)?\)\)")
PULSE_LINE = re.compile(r"^[ \t]*\.pulseHeadline\([\d.]+\)[ \t]*\n", re.M)
PLAYFUL = re.compile(r"PlayfulPressStyle\([^)]*\)")


def convert(text: str) -> str:
    text = FONT_CALL.sub(lambda m: text_font(float(m.group(1)), m.group(2) or "regular"), text)
    text = NUMBER_CALL.sub(lambda m: number_font(float(m.group(1))), text)
    text = SYSTEM_CALL.sub(lambda m: ".font(" + system_style(float(m.group(1))) + ")", text)
    text = PULSE_LINE.sub("", text)
    text = PLAYFUL.sub("VelaPlainPressStyle()", text)
    for old, new in COLORS:
        text = re.sub(re.escape(old) + r"\b", new, text)
    return text


def main() -> None:
    for path in sys.argv[1:]:
        with open(path, encoding="utf-8") as handle:
            original = handle.read()
        converted = convert(original)
        if converted != original:
            with open(path, "w", encoding="utf-8") as handle:
                handle.write(converted)
            print("umgestellt:", path)


if __name__ == "__main__":
    main()
