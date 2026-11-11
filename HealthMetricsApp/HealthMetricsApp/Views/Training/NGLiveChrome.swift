import SwiftUI

// Nachtgold · Rahmen der Live-Bildschirme (bundle.js `CardioLive`, `StrengthLive`): reines Schwarz, Glas nur für die
// Steuerung (Minimieren, Sperre, Runde, Pause, Halten). Gesperrt verdeckt das Dock; entsperrt wird durch 1 s Halten.

/// Kopf: Minimieren (Glas), Titel mittig mit Statuszeile darunter, Sperre (Glas).
struct NGLiveHead<Status: View>: View {
    let title: String
    let onMinimize: () -> Void
    let onLock: () -> Void
    @ViewBuilder var status: () -> Status

    var body: some View {
        HStack(spacing: NGSpace.s) {
            NGGlassButton(label: "Minimieren", icon: .chevronDown, size: 44, action: onMinimize)
            VStack(spacing: 3) {
                Text(title)
                    .ngFont(.headline)
                    .foregroundStyle(NGColor.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .accessibilityAddTraits(.isHeader)
                status()
            }
            .frame(maxWidth: .infinity)
            NGGlassButton(label: "Sperren", icon: .lock, size: 44) {
                Feedback.ng(.veryLight)
                onLock()
            }
        }
    }
}

/// Statuspunkt mit Text („GPS · ±4 m · Puls verbunden“): Jade, wenn alles da ist, sonst Kupfer.
struct NGLiveStatus: View {
    let text: String
    var good = true
    var beatBPM: Int?

    var body: some View {
        HStack(spacing: 6) {
            if let beatBPM {
                HeartBeatIcon(bpm: beatBPM, size: 11)
            } else {
                NGDot(color: good ? NGColor.jade : NGColor.copperLight)
            }
            Text(text)
                .ngFont(.meta)
                .foregroundStyle(NGColor.inkSoft)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
    }
}

/// Runder Glas-Knopf mit Beschriftung darunter (Runde, Bahn, Pause).
struct NGLiveRoundButton: View {
    let icon: NGIconName
    let label: String
    var size: CGFloat = 64
    var showsLabel = true
    let action: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            Button {
                Feedback.ng(.snap)
                action()
            } label: {
                NGIcon(name: icon, size: (size * 0.34).rounded())
                    .foregroundStyle(NGColor.ink)
                    .frame(width: size, height: size)
                    .ngGlass(in: Circle(), interactive: true)
                    .contentShape(Circle())
            }
            .buttonStyle(.ngGlass)
            .accessibilityLabel(label)
            if showsLabel {
                Text(label)
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkSoft)
                    .accessibilityHidden(true)
            }
        }
    }
}

/// Fläche einer Live-Karte auf Schwarz (`surface` mit Haarlinie).
extension View {
    func ngLiveCard(radius: CGFloat = NGRadius.card) -> some View {
        background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(NGColor.surface))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(NGColor.hairline, lineWidth: 0.5))
    }
}

/// Seitenpunkte (drei Seiten im Cardio-Live).
struct NGPageDots: View {
    let count: Int
    let current: Int

    var body: some View {
        HStack(spacing: 5) {
            ForEach(0..<count, id: \.self) { index in
                Capsule(style: .continuous)
                    .fill(index == current ? NGColor.ink : NGColor.fillStrong)
                    .frame(width: index == current ? 16 : 6, height: 6)
            }
        }
        .animation(NGMotion.luxe(0.3), value: current)
        .accessibilityHidden(true)
    }
}

// MARK: - Sperre

/// Gesperrt: alle Berührungen abfangen und das Dock verdecken; Entsperren durch Halten (1 s), der Ring füllt sich in Gold.
struct LockedOverlay: View {
    let unlock: () -> Void
    @State private var progress: CGFloat = 0

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.opacity(0.35).ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture {}
            VStack(spacing: 10) {
                ZStack {
                    Circle()
                        .stroke(NGColor.fillStrong, lineWidth: 3)
                        .frame(width: 86, height: 86)
                    Circle()
                        .trim(from: 0, to: progress)
                        .stroke(NGColor.gold, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .frame(width: 86, height: 86)
                    NGIcon(name: .lock, size: 24)
                        .foregroundStyle(NGColor.ink)
                        .frame(width: 72, height: 72)
                        .ngGlass(in: Circle())
                }
                .contentShape(Circle())
                .onLongPressGesture(minimumDuration: 1, maximumDistance: 40) {
                    progress = 0
                    Feedback.ng(.snap)
                    unlock()
                } onPressingChanged: { pressing in
                    withAnimation(pressing ? .linear(duration: 1) : .easeOut(duration: 0.2)) { progress = pressing ? 1 : 0 }
                }
                .accessibilityLabel("Entsperren")
                .accessibilityHint("Eine Sekunde gedrückt halten")
                .accessibilityAction { unlock() }
                Text("Gesperrt · zum Entsperren halten")
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkSoft)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 28)
            .padding(.bottom, 34)
            .background(
                LinearGradient(colors: [Color.black.opacity(0), Color.black.opacity(0.95), Color.black],
                               startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea()
            )
        }
        .transition(.opacity)
    }
}
