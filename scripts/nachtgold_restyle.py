#!/usr/bin/env python3
"""Mechanische Umstellung von Vela-Bausteinen auf Nachtgold (Phase 4 ff.).

Ersetzt nur, was eindeutig ist: Vela-Farben → NGColor, `.velaSurface()` → `.ngMaterial()`, gedrückte Stile →
Nachtgold-Drückstile, Hintergrund-Leuchten (`ScreenGlow`) entfällt. Aufbau und Typografie bleiben, die passt der
Mensch danach von Hand an.

Aufruf: python3 scripts/nachtgold_restyle.py <dateien> [--backdrop]
  --backdrop  `VelaColor.bgBase.ignoresSafeArea()` als eigene Ebene → `NGTrainingBackdrop()` (Fenster mit Plasma)
"""
import re
import sys

COLORS = {
    "textPrimary": "ink",
    "textSecondary": "inkSoft",
    "textTertiary": "inkMuted",
    "textInverse": "onGold",
    "accentStrain": "copper",
    "accentRecovery": "jade",
    "actionPrimary": "gold",
    "stateHighText": "jadeLight",
    "stateLowText": "copperLight",
    "stateMid": "goldLight",
    "statusCritical": "alertLight",
    "borderSubtle": "hairline",
    "borderDefault": "hairlineStrong",
    "borderStrong": "hairlineStrong",
    "bgRaised": "fillSoft",
    "bgOverlay": "fill",
    "bgPressed": "fillStrong",
    "bgSurface": "surface",
    "dataNeutral": "fillStrong",
}


def restyle(text: str, backdrop: bool) -> str:
    if backdrop:
        text = re.sub(r"^(\s*)VelaColor\.bgBase\.ignoresSafeArea\(\)\s*$", r"\1NGTrainingBackdrop()", text, flags=re.M)
    text = re.sub(r"^\s*ScreenGlow\(colors: .*\)\s*\n", "", text, flags=re.M)
    for old, new in COLORS.items():
        text = re.sub(r"VelaColor\.%s\b" % old, "NGColor.%s" % new, text)
    text = text.replace(".velaSurface()", ".ngMaterial()")
    text = re.sub(r"\.playfulCard\(padding: ([\d.]+)\)", r".padding(\1).ngMaterial()", text)
    text = text.replace(".playfulCard()", ".padding(20).ngMaterial()")
    text = re.sub(r"\.subTile\(padding: ([\d.]+)\)",
                  r".padding(\1).background(NGColor.fillSoft, in: RoundedRectangle(cornerRadius: 16, style: .continuous))", text)
    text = text.replace(".buttonStyle(VelaPlainPressStyle())", ".buttonStyle(.ngCard)")
    text = text.replace(".buttonStyle(VelaRowButtonStyle())", ".buttonStyle(.ngRow)")
    return text


def main() -> None:
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    backdrop = "--backdrop" in sys.argv
    for path in args:
        with open(path, encoding="utf-8") as handle:
            original = handle.read()
        changed = restyle(original, backdrop)
        if changed != original:
            with open(path, "w", encoding="utf-8") as handle:
                handle.write(changed)
            print("umgestellt:", path)


if __name__ == "__main__":
    main()
