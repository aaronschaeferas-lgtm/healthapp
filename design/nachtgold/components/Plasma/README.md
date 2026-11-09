# Plasma

Der lebendige Hintergrund jeder Ansicht: goldener Rauch, der langsam fließt, unter dem Zeiger kippt und an der Berührung aufglüht.

**Einsatz:** Genau ein `Plasma` pro Bildschirm, ganz hinten, randlos (`position: absolute; inset: 0` ist Standard). Der Container braucht `position: relative` und eine Höhe.

**Kontext steuert die Stimmung** – nie die Laune des Designers:
- Ruhe: `tone="gold"`, `speed={1}`.
- Detail-Blatt offen: Ton der Messgröße (`jade` Erholung, `copper` Belastung, `moon` Schlaf, `gold` HRV), `speed={0.55}`, `opacity={0.7}`.
- Laufendes Training: `tone="copper"`, `speed={2.3}`, `pulse`.
- Beim Scrollen: `opacity` auf bis 0.5 senken und `tilt={scrollY * 0.00045}` für leichte Parallaxe.

Farbe, Tempo und Deckkraft wechseln selbst weich – einfach neue Props setzen, nie hart umschalten.

**Lesbarkeit:** Das Plasma kann sehr hell werden. Text direkt darauf nur groß (Titel, Hero-Zahl) und mit `scrim` darunter; Fließtext gehört auf `material`.

**Technik:** WebGL 2, Raymarching mit 60 Schritten, Render-Auflösung `quality` (0.62). Ohne WebGL 2 zeigt es den Ersatzverlauf (`fallback-glow`). Pausiert außerhalb des Sichtbereichs. Bei „Bewegung reduzieren“ steht es still.
