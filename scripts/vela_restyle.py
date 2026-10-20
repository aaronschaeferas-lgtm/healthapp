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


# Reihenfolge wichtig: längere Namen vor kürzeren (surfaceAltHover vor surfaceAlt vor surface).
# Werte 1:1 aus der Übergangsschicht AppPalette (Phase 1), damit sich nichts sichtbar verschiebt.
COLORS = [
    ("AppPalette.textPrimary", "VelaColor.textPrimary"),
    ("AppPalette.textSecondary", "VelaColor.textSecondary"),
    ("AppPalette.textMuted", "VelaColor.textTertiary"),
    ("AppPalette.onAccent", "VelaColor.textInverse"),
    ("AppPalette.bgGradient", "VelaColor.bgBase"),
    ("AppPalette.bgApp", "VelaColor.bgBase"),
    ("AppPalette.bgTop", "VelaColor.bgBase"),
    ("AppPalette.surfaceAltHover", "VelaColor.bgOverlay"),
    ("AppPalette.surfaceAlt", "VelaColor.bgRaised"),
    ("AppPalette.surface", "VelaColor.bgSurface"),
    ("AppPalette.tabTrackBg", "VelaColor.bgSurface"),
    ("AppPalette.borderAccent", "VelaColor.borderDefault"),
    ("AppPalette.borderWidthCard", "1"),
    ("AppPalette.borderWidthItem", "1"),
    ("AppPalette.borderWidthThin", "0.75"),
    ("AppPalette.border", "VelaColor.borderDefault"),
    ("AppPalette.dashedDivider", "VelaColor.borderSubtle"),
    ("AppPalette.line", "VelaColor.borderSubtle"),
    ("AppPalette.ink", "VelaColor.dataBaseline"),
    ("AppPalette.fillControl", "VelaColor.borderDefault"),
    ("AppPalette.fillSuccessDark", "VelaColor.actionPrimaryPressed"),
    ("AppPalette.fillSuccess", "VelaColor.actionPrimary"),
    ("AppPalette.fill", "VelaColor.dataGrid"),
    ("AppPalette.accentBlueDark", "VelaColor.accentRecovery"),
    ("AppPalette.accentBlue", "VelaColor.accentRecovery"),
    ("AppPalette.accentCoralDark", "VelaColor.accentStrain"),
    ("AppPalette.accentCoral", "VelaColor.accentStrain"),
    ("AppPalette.accentRedDark", "VelaColor.statusCritical"),
    ("AppPalette.accentRed", "VelaColor.statusCritical"),
    ("AppPalette.lilac", "VelaColor.accentStrain"),
    ("AppPalette.purple", "VelaColor.accentStrain"),
    ("AppPalette.age", "VelaColor.mood"),
    ("AppPalette.gold", "VelaColor.stateMid"),
    ("AppPalette.yellow", "VelaColor.stateMid"),
    ("AppPalette.warning", "VelaColor.stateMid"),
    ("AppPalette.recoveryHigh", "VelaColor.stateHigh"),
    ("AppPalette.recoveryMedium", "VelaColor.stateMid"),
    ("AppPalette.recoveryLow", "VelaColor.stateLow"),
    ("AppPalette.recoveryNeutral", "VelaColor.accentRecovery"),
    ("AppPalette.recoveryBandName", "VelaScoreState.name"),
    ("AppPalette.recoveryBand", "VelaColor.score"),
    ("AppPalette.sleepAwake", "VelaColor.sleepAwake"),
    ("AppPalette.sleepLight", "VelaColor.sleepCore"),
    ("AppPalette.sleepDeep", "VelaColor.sleepDeep"),
    ("AppPalette.sleepREM", "VelaColor.sleepREM"),
    ("AppPalette.zoneColors", "VelaColor.zones"),
    ("AppPalette.danger", "VelaColor.accentStrain"),
    ("AppPalette.blue", "VelaColor.accentRecovery"),
    ("AppPalette.teal", "VelaColor.actionPrimary"),
    ("AppPalette.success", "VelaColor.actionPrimary"),
    ("AppPalette.coral", "VelaColor.accentStrain"),
    ("AppPalette.recovery", "VelaColor.accentRecovery"),
    ("AppPalette.sleep", "VelaColor.accentRecovery"),
    ("AppPalette.strain", "VelaColor.accentStrain"),
    ("AppPalette.stress", "VelaColor.accentStrain"),
    ("AppPalette.tintBlue", "VelaColor.stateHighTint"),
    ("AppPalette.tintGreen", "VelaColor.bgRaised"),
    ("AppPalette.tintCream", "VelaColor.bgRaised"),
    ("AppPalette.tintCoral", "VelaColor.stateLowTint"),
    ("AppPalette.tintPurple", "VelaColor.stateLowTint"),
    ("AppPalette.tintPeach", "VelaColor.stateMidTint"),
    ("AppPalette.detailSleepBg", "VelaColor.bgSurface"),
    ("AppPalette.detailRecoveryBg", "VelaColor.bgSurface"),
    ("AppPalette.detailStrainBg", "VelaColor.bgSurface"),
    ("AppPalette.radiusSheet", "VelaRadius.xxl"),
    ("AppPalette.radiusCard", "VelaRadius.xl"),
    ("AppPalette.radiusInner", "VelaRadius.xl"),
    ("AppPalette.radiusSub", "VelaRadius.md"),
    ("AppPalette.radiusItem", "VelaRadius.md"),
]

# Feste Hex-Farben → nächstliegendes semantisches Token.
HEX = {
    "0A0A0D": "VelaColor.bgBase", "0B0B10": "VelaColor.bgBase", "0B0D1C": "VelaColor.bgBase",
    "121318": "VelaColor.bgSurface", "15161B": "VelaColor.bgSurface", "3A3A42": "VelaColor.bgPressed",
    "23407A": "VelaColor.stateHighTint", "7A5A45": "VelaColor.stateLowTint",
    "5CF0C0": "VelaColor.accentRecovery", "8FD4FF": "VelaColor.stateHighText",
    "B79CF0": "VelaColor.mood", "B9B4E8": "VelaColor.mood",
    "FDB27E": "VelaColor.accentStrain", "E7A57A": "VelaColor.accentStrain", "C9773F": "VelaColor.accentStrain",
    "F59A8F": "VelaColor.stateLowText", "F59AB5": "VelaColor.stateLowText",
    "E86E6E": "VelaColor.statusCritical", "FF7A7A": "VelaColor.statusCritical",
    "A87F22": "VelaColor.stateMid", "E8B84B": "VelaColor.stateMid",
    "7A7A88": "VelaColor.textTertiary", "A7A7B4": "VelaColor.textSecondary",
    "C9CDD6": "VelaColor.textSecondary", "C9CED6": "VelaColor.textSecondary",
    "D4D4DC": "VelaColor.textPrimary", "F2F2F5": "VelaColor.textPrimary", "F4FFFB": "VelaColor.textPrimary",
    "FFFDF5": "VelaColor.textPrimary", "EAE4FF": "VelaColor.textPrimary", "FFF6DE": "VelaColor.textPrimary",
    "FFE3C4": "VelaColor.textPrimary", "FFE7A8": "VelaColor.textPrimary",
}
HEX_CALL = re.compile(r'Color\(hex:\s*"#?([0-9A-Fa-f]{6})"\)')

WHITE = re.compile(r"Color\.white\.opacity\(\s*([\d.]+)\s*\)")


def white_token(value: float, context: str) -> str:
    """Weiß mit Deckkraft → Token je nach Verwendung (Linie, Text, Fläche)."""
    if "stroke" in context or "Divider" in context or "border" in context.lower():
        if value <= 0.07:
            return "VelaColor.borderSubtle"
        if value <= 0.13:
            return "VelaColor.borderDefault"
        if value <= 0.3:
            return "VelaColor.borderStrong"
    if value >= 0.3 or "foreground" in context:
        if value <= 0.2:
            return "VelaColor.borderDefault"
        if value <= 0.38:
            return "VelaColor.textDisabled"
        if value <= 0.6:
            return "VelaColor.textTertiary"
        if value <= 0.8:
            return "VelaColor.textSecondary"
        return "VelaColor.textPrimary"
    if value <= 0.05:
        return "VelaColor.bgRaised"
    if value <= 0.1:
        return "VelaColor.bgOverlay"
    return "VelaColor.bgPressed"


def replace_white(text: str) -> str:
    out = []
    for line in text.split("\n"):
        def repl(m, line=line):
            before = line[:m.start()]
            return white_token(float(m.group(1)), before[-40:])
        out.append(WHITE.sub(repl, line))
    return "\n".join(out)

FONT_CALL = re.compile(r"AppPalette\.(?:font|headline|body|display)\(\s*([\d.]+)\s*(?:,\s*(?:weight:\s*)?\.(\w+))?\s*\)")
NUMBER_CALL = re.compile(r"AppPalette\.number\(\s*([\d.]+)\s*(?:,\s*\.(\w+))?\s*\)")
SYSTEM_CALL = re.compile(r"\.font\(\.system\(size:\s*([\d.]+)((?:,\s*(?:weight|design):\s*\.\w+)*)\)(\.monospacedDigit\(\))?\)")
PULSE_LINE = re.compile(r"^[ \t]*\.pulseHeadline\([\d.]+\)[ \t]*\n", re.M)
PLAYFUL = re.compile(r"PlayfulPressStyle\([^)]*\)")


def system_repl(m) -> str:
    style = system_style(float(m.group(1)))
    weight = re.search(r"weight:\s*\.(\w+)", m.group(2) or "")
    if weight and weight.group(1) != "regular":
        style += ".weight(." + weight.group(1) + ")"
    if m.group(3):
        style += ".monospacedDigit()"
    return ".font(" + style + ")"


def convert(text: str) -> str:
    text = FONT_CALL.sub(lambda m: text_font(float(m.group(1)), m.group(2) or "regular"), text)
    text = NUMBER_CALL.sub(lambda m: number_font(float(m.group(1))), text)
    text = SYSTEM_CALL.sub(system_repl, text)
    text = PULSE_LINE.sub("", text)
    text = PLAYFUL.sub("VelaPlainPressStyle()", text)
    for old, new in COLORS:
        text = re.sub(re.escape(old) + r"\b", new, text)
    text = HEX_CALL.sub(lambda m: HEX.get(m.group(1).upper(), m.group(0)), text)
    text = replace_white(text)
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
