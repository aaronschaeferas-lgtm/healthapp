# Kamera

Foto vom Teller (`CameraView mode="photo"`): Sucher mit vier Ecken, Hinweis, Auslöser.

**Der Aufrufer liefert:** `mode`, `onCapture`, `onBack`.

- Eigenes dunkles Bild; das Fenster dahinter bleibt durchscheinend, damit der Wechsel nicht schwarz blitzt.
- Der Auslöser sinkt beim Tippen auf 0,84, nach 260 ms setzt sich das Ergebnis (`AiResult`).
- Im Prototyp ersetzt ein ruhiges, unscharfes Bild die Kamera.
