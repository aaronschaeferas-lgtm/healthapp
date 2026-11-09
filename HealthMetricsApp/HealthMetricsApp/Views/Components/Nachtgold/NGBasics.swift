import SwiftUI

// Grundbausteine aus `design/nachtgold/components` (Maße aus bundle.css): Punkt, Eyebrow, StatusPill, AiOrb,
// Glas-Knopf, Glas-Gruppe, Avatar, Play-Knopf, Text-Knopf, Halo, Disclosure, Bestätigung mit Rückgängig.

// MARK: - Punkt und Eyebrow

/// Farbpunkt (6 pt, in Legenden 8 pt).
struct NGDot: View {
    var color: Color
    var size: CGFloat = 6

    var body: some View {
        Circle().fill(color).frame(width: size, height: size)
    }
}

/// Label über jedem Messwert: Versalien im Stil `eyebrow`, davor ein Punkt in der Tonfarbe. Der Text bleibt `ink`.
struct NGEyebrow: View {
    let text: String
    var tone: NGTone = .gold

    init(_ text: String, tone: NGTone = .gold) {
        self.text = text
        self.tone = tone
    }

    var body: some View {
        HStack(spacing: 7) {
            NGDot(color: tone.color)
            Text(text.uppercased())
                .ngFont(.eyebrow)
                .foregroundStyle(NGColor.ink)
                .lineLimit(1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(text)
    }
}

// MARK: - StatusPill

/// Kurze Zustandsaussage in einer dunklen Kapsel (`scrim-pill`) – für Text direkt auf dem Plasma. Nicht klickbar.
struct NGStatusPill: View {
    let text: String
    var tone: NGTone = .jade
    var showsIcon = true

    var body: some View {
        HStack(spacing: NGSpace.xs) {
            if showsIcon {
                NGStatusBars(color: tone.color)
            }
            Text(text)
                .ngFont(.callout)
                .foregroundStyle(NGColor.ink)
                .lineLimit(1)
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 34)
        .background(Capsule(style: .continuous).fill(NGColor.scrimPill))
        .accessibilityElement(children: .combine)
    }
}

/// Drei steigende Balken (14 × 14).
private struct NGStatusBars: View {
    let color: Color

    var body: some View {
        HStack(alignment: .bottom, spacing: 1.5) {
            RoundedRectangle(cornerRadius: 1).fill(color).frame(width: 3, height: 5)
            RoundedRectangle(cornerRadius: 1).fill(color).frame(width: 3, height: 8)
            RoundedRectangle(cornerRadius: 1).fill(color).frame(width: 3, height: 11.5)
        }
        .frame(width: 14, height: 14, alignment: .bottom)
        .accessibilityHidden(true)
    }
}

// MARK: - AiOrb

/// Das Zeichen für AyriAI: eine kleine Kugel, in der alle vier Tonfarben langsam kreisen. Größen 22–44.
/// Nur für AyriAI, nie als Deko oder Ladeanzeige; rein dekorativ (der umgebende Knopf trägt die Bedeutung).
struct NGAiOrb: View {
    var size: CGFloat = 24
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var spin = false

    var body: some View {
        ZStack {
            AngularGradient(colors: [NGColor.gold, NGColor.jade, NGColor.moon, NGColor.copper, NGColor.gold],
                            center: .center)
                .frame(width: size * 1.8, height: size * 1.8)
                .blur(radius: max(1, size / 12))
                .rotationEffect(.degrees(spin ? 360 : 0))
            // Glanz oben links, Schatten unten
            RadialGradient(colors: [Color(ngRed: 255, 255, 255, 0.8), Color(ngRed: 255, 255, 255, 0)],
                           center: UnitPoint(x: 0.32, y: 0.28), startRadius: 0, endRadius: size * 0.5)
            RadialGradient(colors: [Color(ngRed: 0, 0, 0, 0.45), Color(ngRed: 0, 0, 0, 0)],
                           center: UnitPoint(x: 0.5, y: 1.2), startRadius: 0, endRadius: size * 0.75)
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .accessibilityHidden(true)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.linear(duration: 7).repeatForever(autoreverses: false)) { spin = true }
        }
    }
}

// MARK: - Glas-Knopf und Glas-Gruppe

/// Runder, schwebender Glas-Knopf für eine einzelne Funktion. Nur auf der Funktionsebene, nie in einer Karte.
struct NGGlassButton: View {
    let label: String
    var icon: NGIconName = .plus
    var size: CGFloat = NGLayout.glassButton
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            NGIcon(name: icon, size: size * 0.42)
                .foregroundStyle(NGColor.ink)
                .frame(width: size, height: size)
                .ngGlass(in: Circle(), interactive: true)
        }
        .buttonStyle(.ngGlass)
        .accessibilityLabel(label)
    }
}

/// Glas-Kapsel, die zusammengehörige Knöpfe bündelt (oben rechts: AyriAI und Profil). Zwei, höchstens drei
/// Einträge; Inhalte im Glas sind nie selbst Glas.
struct NGGlassGroup<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        HStack(spacing: 0) {
            content()
        }
        .padding(.horizontal, 2)
        .frame(height: 48)
        .ngGlassCapsule(interactive: true)
    }
}

/// Eintrag einer Glas-Gruppe (44 × 44).
struct NGGlassGroupButton<Label: View>: View {
    let accessibilityLabel: String
    let action: () -> Void
    @ViewBuilder let label: () -> Label

    init(_ accessibilityLabel: String, action: @escaping () -> Void, @ViewBuilder label: @escaping () -> Label) {
        self.accessibilityLabel = accessibilityLabel
        self.action = action
        self.label = label
    }

    var body: some View {
        Button(action: action) {
            label()
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .buttonStyle(.ngGlass)
        .accessibilityLabel(accessibilityLabel)
    }
}

/// Avatar mit Initialen auf `fill`.
struct NGAvatar: View {
    let initials: String
    var size: CGFloat = 34

    var body: some View {
        Text(initials)
            .font(NGFont.fixed(size * 0.38, weight: 650, tabular: false))
            .foregroundStyle(NGColor.ink)
            .frame(width: size, height: size)
            .background(Circle().fill(NGColor.fill))
            .accessibilityHidden(true)
    }
}

// MARK: - Play-Knopf und Text-Knopf

/// Die goldene Fläche einer Ansicht: Play bzw. Stop (gefüllt) auf Gold, goldener Schein.
struct NGPlayButton: View {
    var size: CGFloat = 56
    var playing = false
    var label: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            NGIcon(name: playing ? .stop : .play, size: (size * 0.36).rounded())
                .foregroundStyle(NGColor.onGold)
                .padding(.leading, playing ? 0 : 2)
                .frame(width: size, height: size)
                .background(Circle().fill(NGColor.gold).ngShadow(NGShadow.gold))
                .overlay(
                    Circle()
                        .strokeBorder(LinearGradient(colors: [Color(ngRed: 255, 255, 255, 0.45), .clear],
                                                     startPoint: .top, endPoint: .center), lineWidth: 1)
                        .allowsHitTesting(false)
                )
        }
        .buttonStyle(.ngPlay)
        .accessibilityLabel(label ?? (playing ? "Training beenden" : "Training starten"))
    }
}

/// Textknopf (Gold), leise (`ink-soft`) oder gefährlich (`alert-light`) – für alles neben der einen Aktion.
struct NGTextButton: View {
    enum Role { case normal, quiet, danger }

    let title: String
    var role: Role = .normal
    var icon: NGIconName?
    let action: () -> Void

    init(_ title: String, role: Role = .normal, icon: NGIconName? = nil, action: @escaping () -> Void) {
        self.title = title
        self.role = role
        self.icon = icon
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 3) {
                Text(title)
                if let icon {
                    NGIcon(name: icon, size: 14, strokeWidth: 2.2)
                }
            }
            .font(Font(NGFont.uiFont(size: NGFont.size(.body), weight: 600, tabular: false)))
            .foregroundStyle(color)
            .padding(.vertical, 6)
            .frame(minHeight: NGLayout.hitTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(NGTextButtonStyle())
    }

    private var color: Color {
        switch role {
        case .normal: return NGColor.goldLight
        case .quiet: return NGColor.inkSoft
        case .danger: return NGColor.alertLight
        }
    }
}

private struct NGTextButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.6 : 1)
            .animation(.easeOut(duration: 0.2), value: configuration.isPressed)
    }
}

/// Runder Neben-Knopf auf `fill` (Schließen, Zurück, Stepper): 40 pt, in Live 44 pt.
struct NGRoundButton: View {
    let label: String
    var icon: NGIconName
    var size: CGFloat = 40
    var iconSize: CGFloat = 18
    var strokeWidth: CGFloat = 2.2
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            NGIcon(name: icon, size: iconSize, strokeWidth: strokeWidth)
                .foregroundStyle(NGColor.ink)
                .frame(width: size, height: size)
                .background(Circle().fill(NGColor.fill))
                .frame(minWidth: NGLayout.hitTarget, minHeight: NGLayout.hitTarget)
                .contentShape(Circle())
        }
        .buttonStyle(.ngGlass)
        .accessibilityLabel(label)
    }
}

// MARK: - Halo

/// Lichtring, der sich ausbreitet und vergeht (Marke am Zifferblatt, jetzt, auffälliger Wert).
/// Pulsiert nur, wo etwas echt ist; bei „Bewegung reduzieren“ unsichtbar.
struct NGHalo: View {
    var color: Color
    var duration: Double = 2.4
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var grow = false

    var body: some View {
        Circle()
            .fill(color)
            .scaleEffect(grow ? 3.2 : 1)
            .opacity(reduceMotion ? 0 : (grow ? 0 : 0.55))
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(NGMotion.luxe(duration).repeatForever(autoreverses: false)) { grow = true }
            }
    }
}

// MARK: - Disclosure

/// Ruhiger Aufklapper für alles, was nur auf Nachfrage gebraucht wird (vor allem „So wird … berechnet“).
/// Der Inhalt wird erst beim ersten Öffnen gebaut, damit Kurven dann ihren Eintritt zeigen.
struct NGDisclosure<Content: View>: View {
    let title: String
    @ViewBuilder let content: () -> Content
    @State private var open: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(_ title: String, defaultOpen: Bool = false, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.content = content
        _open = State(initialValue: defaultOpen)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(reduceMotion ? nil : NGMotion.luxe(NGMotion.expand)) { open.toggle() }
            } label: {
                HStack(spacing: NGSpace.s) {
                    Text(title)
                        .ngFont(.headline)
                        .foregroundStyle(NGColor.ink)
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                    NGIcon(name: .chevronDown, size: 16, strokeWidth: 2.2)
                        .foregroundStyle(NGColor.inkSoft)
                        .rotationEffect(.degrees(open ? 180 : 0))
                }
                .padding(.horizontal, 14)
                .frame(minHeight: 52)
                .contentShape(Rectangle())
            }
            .buttonStyle(NGPressStyle(kind: .row))
            .accessibilityAddTraits(.isHeader)
            .accessibilityValue(open ? "geöffnet" : "geschlossen")

            if open {
                VStack(alignment: .leading, spacing: 14) {
                    content()
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 14)
                .transition(.opacity.animation(.easeOut(duration: 0.36)))
            }
        }
        .padding(6)
        .clipped()
        .ngMaterial()
    }
}

// MARK: - Bestätigung mit Rückgängig

/// Inhalt einer Bestätigung („Zu Abendessen hinzugefügt · Rückgängig“).
struct NGToastData: Identifiable, Equatable {
    let id = UUID()
    var text: String
    var icon: NGIconName = .check
    var tone: NGTone = .jade
    var actionTitle: String?
    var action: (() -> Void)?

    static func == (lhs: NGToastData, rhs: NGToastData) -> Bool { lhs.id == rhs.id }
}

/// Zeile über der Tab-Leiste (bzw. unten, wenn ein Fenster offen ist); steigt auf und geht nach `duration`.
struct NGToast: View {
    let data: NGToastData
    let onDismiss: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            NGIcon(name: data.icon, size: 20, strokeWidth: 2.2)
                .foregroundStyle(data.tone.light)
            Text(data.text)
                .ngFont(.body)
                .foregroundStyle(NGColor.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let title = data.actionTitle, let action = data.action {
                NGTextButton(title) {
                    action()
                    onDismiss()
                }
                .padding(.horizontal, 8)
            }
        }
        .padding(.leading, 16)
        .padding(.trailing, 10)
        .padding(.vertical, 8)
        .frame(minHeight: 52)
        .ngMaterial(radius: 26)
        .accessibilityElement(children: .contain)
    }
}

extension View {
    /// Zeigt eine Bestätigung über dem Inhalt; sie geht nach `duration` (Standard 4,6 s) von selbst.
    func ngToast(_ data: Binding<NGToastData?>, bottom: CGFloat = 112, duration: Double = 4.6) -> some View {
        modifier(NGToastModifier(data: data, bottom: bottom, duration: duration))
    }
}

private struct NGToastModifier: ViewModifier {
    @Binding var data: NGToastData?
    let bottom: CGFloat
    let duration: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.overlay(alignment: .bottom) {
            ZStack {
                if let current = data {
                    NGToast(data: current) { dismiss(current) }
                        .padding(.horizontal, NGLayout.margin)
                        .padding(.bottom, bottom)
                        .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                        .task(id: current.id) {
                            try? await Task.sleep(for: .seconds(duration))
                            dismiss(current)
                        }
                }
            }
            .animation(reduceMotion ? nil : NGMotion.luxe(NGMotion.springBack), value: data)
        }
    }

    private func dismiss(_ toast: NGToastData) {
        guard data?.id == toast.id else { return }
        data = nil
    }
}
