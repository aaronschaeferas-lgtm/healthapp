import SwiftUI

// Nachtgold · Kopf der Tabs und Schnellzugriff (Nachträge vom 10. November, `ng-trtab-head` in bundle.css):
// • Oben links auf Höhe des Schnellzugriffs die kleine Zeile (Datum, Woche), direkt darunter der große Titel – beide
//   bündig am Seitenrand. Rechts neben dem Titel ist Platz für genau eine Sache (`ng-trhead-aside`).
// • Oben rechts schwebt der Schnellzugriff aus Glas (AyriAI-Orb mit goldenem Punkt, Profil). Er gleitet weg, solange
//   eine Seite oder der AyriAI-Chat offen ist.
// • Beim Scrollen klappt der Titel in die Leiste ein; darunter läuft eine Unschärfe aus (Scroll-Kante).

enum NGHeadMetrics {
    /// Höhe der ersten Zeile = Höhe des Schnellzugriffs (die kleine Zeile steht auf seiner Höhe).
    static let firstRow: CGFloat = 48
    /// Rechts in der ersten Zeile frei für den Schnellzugriff.
    static let quickAccessWidth: CGFloat = 112
    /// Ab hier ist der große Titel eingeklappt (pt gescrollt).
    static let collapseOffset: CGFloat = 46
}

// MARK: - Schnellzugriff oben rechts

/// AyriAI-Knopf: Orb, bei Neuem ein goldener Punkt, der einmal aufspringt (`AyriButton`).
struct NGAyriButtonLabel: View {
    var size: CGFloat = 28
    var unread = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dotScale: CGFloat = 0

    var body: some View {
        NGAiOrb(size: size)
            .overlay(alignment: .topTrailing) {
                if unread {
                    Circle()
                        .fill(NGColor.goldLight)
                        .frame(width: 11, height: 11)
                        .overlay(Circle().strokeBorder(NGColor.ground, lineWidth: 2).padding(-2))
                        .shadow(color: NGColor.gold.opacity(0.8), radius: 5)
                        .offset(x: 3, y: -2)
                        .scaleEffect(reduceMotion ? 1 : dotScale)
                        .onAppear {
                            guard !reduceMotion else { return }
                            dotScale = 0
                            withAnimation(NGMotion.spring(0.52).delay(0.9)) { dotScale = 1 }
                        }
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .animation(NGMotion.spring(), value: unread)
    }
}

/// Glas-Gruppe oben rechts: AyriAI und Profil. Beide sind Ziele der App-Tour.
struct NGQuickAccess: View {
    let unread: Bool
    let initials: String
    let onAyri: () -> Void
    let onProfile: () -> Void

    var body: some View {
        NGGlassGroup {
            NGGlassGroupButton(unread ? "AyriAI öffnen, eine neue Einschätzung" : "AyriAI öffnen", action: onAyri) {
                NGAyriButtonLabel(size: 28, unread: unread)
            }
            .tourTarget(.ayriButton)
            NGGlassGroupButton("Profil öffnen", action: onProfile) {
                NGAvatar(initials: initials, size: 34)
            }
            .tourTarget(.profileButton)
        }
    }
}

// MARK: - Scroll-Kante und eingeklappter Titel

/// Unter der eingeklappten Titelleiste: Unschärfe, die nach unten ausläuft, darauf der Titel als `headline`. Liegt
/// einmal in der Shell und folgt der Scroll-Lage des aktiven Bereichs (ab 46 pt eingeklappt).
struct NGScrollEdge: View {
    let title: String
    let scrollKey: String
    var enabled = true

    @ObservedObject private var chrome = NGChrome.shared
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        let visible = enabled && chrome.offset(scrollKey) > NGHeadMetrics.collapseOffset
        GeometryReader { proxy in
            let top = proxy.safeAreaInsets.top
            ZStack(alignment: .top) {
                edge
                    .frame(height: top + 57)
                    .mask(
                        LinearGradient(stops: [
                            .init(color: .black, location: 0),
                            .init(color: .black, location: 0.55),
                            .init(color: .black.opacity(0), location: 1)
                        ], startPoint: .top, endPoint: .bottom)
                    )
                    .opacity(visible ? 1 : 0)
                Text(title)
                    .ngFont(.headline)
                    .foregroundStyle(NGColor.ink)
                    .lineLimit(1)
                    .padding(.horizontal, NGHeadMetrics.quickAccessWidth)
                    .padding(.top, top + 8)
                    .opacity(visible ? 1 : 0)
                    .offset(y: visible ? 0 : 6)
                    .accessibilityHidden(true)
            }
            .frame(width: proxy.size.width, alignment: .top)
            .ignoresSafeArea(edges: .top)
        }
        .allowsHitTesting(false)
        .animation(.easeOut(duration: NGMotion.fade), value: visible)
    }

    @ViewBuilder
    private var edge: some View {
        if reduceTransparency {
            NGColor.ground.opacity(0.92)
        } else {
            ZStack {
                Rectangle().fill(.ultraThinMaterial)
                NGColor.ground.opacity(0.3)
            }
        }
    }
}

// MARK: - „Training erkannt“ im Kopf

/// Mitteilung als Glas-Kapsel rechts neben „Training“ (`DetectedNote`): fällt beim Öffnen des Tabs leicht von oben
/// ein (640 ms, Feder, nach 700 ms). Tippen öffnet „Training übernehmen“.
struct NGDetectedNote: View {
    let candidate: DetectedWorkout
    var more = 0
    let onOpen: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.velaCascadeActive) private var paneActive
    @State private var shown = false

    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: 10) {
                NGIcon(name: candidate.type.isStrength ? .training : .run, size: 15, strokeWidth: 2)
                    .foregroundStyle(NGColor.copperLight)
                    .frame(width: 30, height: 30)
                    .background(Circle().fill(NGColor.copper.opacity(0.26)))
                    .overlay(alignment: .topTrailing) {
                        Circle()
                            .fill(NGColor.gold)
                            .frame(width: 9, height: 9)
                            .overlay(Circle().strokeBorder(NGColor.ground.opacity(0.7), lineWidth: 2).padding(-2))
                            .shadow(color: NGColor.gold.opacity(0.7), radius: 5)
                    }
                VStack(alignment: .leading, spacing: 0) {
                    Text("Training erkannt")
                        .font(NGFont.fixed(14, weight: 600, tabular: false))
                        .foregroundStyle(NGColor.ink)
                        .lineLimit(1)
                    Text(subtitle)
                        .font(NGFont.fixed(12, weight: 400))
                        .foregroundStyle(NGColor.inkSoft)
                        .lineLimit(1)
                }
            }
            .padding(.leading, 6)
            .padding(.trailing, NGSpace.l)
            .frame(height: 42)
            .ngGlassCapsule(interactive: true)
            .contentShape(Capsule())
        }
        .buttonStyle(.ngGlass)
        .opacity(shown ? 1 : 0)
        .offset(y: shown ? 0 : -10)
        .scaleEffect(shown ? 1 : 0.94)
        .onAppear(perform: drop)
        .onChange(of: paneActive) { _, active in
            if active { drop() }
        }
        .accessibilityLabel("Mitteilung: Training erkannt, \(subtitle). Öffnen zum Übernehmen")
    }

    private var subtitle: String {
        let calendar = Calendar.current
        let day = calendar.isDateInToday(candidate.start) ? "Heute"
            : (calendar.isDateInYesterday(candidate.start) ? "Gestern" : PremiumFormat.weekdayShort(candidate.start))
        let minutes = max(1, Int(candidate.end.timeIntervalSince(candidate.start) / 60))
        var parts = [day, "\(minutes) min"]
        if more > 0 { parts.append("+\(more)") }
        return parts.joined(separator: " · ")
    }

    private func drop() {
        guard !reduceMotion else {
            shown = true
            return
        }
        var instant = Transaction()
        instant.disablesAnimations = true
        withTransaction(instant) { shown = false }
        DispatchQueue.main.async {
            withAnimation(NGMotion.spring(0.64).delay(0.7)) { shown = true }
        }
    }
}

// MARK: - Tagesauswahl im Kopf (Ernährung)

/// Ein Tag der Tagesauswahl: Wochentag, Datum, Punkt für das Tagesurteil.
struct NGDayStripDay: Identifiable, Equatable {
    enum Verdict: Equatable { case none, ok, under, over }

    let key: String
    let weekday: String
    let number: String
    let label: String
    var state: Verdict = .none
    var isToday = false

    var id: String { key }
}

/// Kompakte Tagesauswahl rechts neben dem Titel (`DayStrip compact`): so viele Tage, wie Platz haben, seitlich
/// scrollbar mit Einrasten je Tag und weichen Kanten; der gewählte Tag rückt in die Mitte – auch, wenn der Tab erst
/// später sichtbar wird.
struct NGDayStrip: View {
    let days: [NGDayStripDay]
    let selection: String
    let onPick: (String) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var ready = false

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 2) {
                    ForEach(days) { day in
                        dayButton(day)
                            .id(day.key)
                    }
                }
                .padding(.horizontal, 10)
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.viewAligned)
            .mask(
                LinearGradient(stops: [
                    .init(color: .black.opacity(0), location: 0),
                    .init(color: .black, location: 0.08),
                    .init(color: .black, location: 0.92),
                    .init(color: .black.opacity(0), location: 1)
                ], startPoint: .leading, endPoint: .trailing)
            )
            .onAppear {
                proxy.scrollTo(selection, anchor: .center)
                DispatchQueue.main.async {
                    proxy.scrollTo(selection, anchor: .center)
                    ready = true
                }
            }
            .onChange(of: selection) { _, key in
                withAnimation(ready && !reduceMotion ? NGMotion.luxe(0.46) : nil) {
                    proxy.scrollTo(key, anchor: .center)
                }
            }
        }
        .frame(height: 58)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Tag wählen")
    }

    private func dayButton(_ day: NGDayStripDay) -> some View {
        let selected = day.key == selection
        return Button {
            guard !selected else { return }
            Feedback.ng(.snap)
            onPick(day.key)
        } label: {
            VStack(spacing: 3) {
                Text(day.weekday)
                    .ngFont(.meta)
                    .foregroundStyle(selected ? NGColor.inkSoft : NGColor.inkMuted)
                Text(day.number)
                    .font(NGFont.fixed(16, weight: 600))
                    .foregroundStyle(day.isToday ? NGColor.leafLight : (selected ? NGColor.ink : NGColor.inkSoft))
                Circle()
                    .fill(dotColor(day.state))
                    .frame(width: 5, height: 5)
            }
            .frame(width: 42)
            .padding(.top, 6)
            .padding(.bottom, 7)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(selected ? NGColor.fillSoft : Color.clear)
            )
            .animation(.easeOut(duration: 0.26), value: selected)
            .contentShape(Rectangle())
        }
        .buttonStyle(NGPressStyle(kind: .row))
        .accessibilityLabel(day.label + stateText(day.state))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func dotColor(_ state: NGDayStripDay.Verdict) -> Color {
        switch state {
        case .none: return .clear
        case .ok: return NGColor.leaf
        case .under: return NGColor.leaf.opacity(0.45)
        case .over: return NGColor.copper
        }
    }

    private func stateText(_ state: NGDayStripDay.Verdict) -> String {
        switch state {
        case .none: return ""
        case .ok: return ", im Ziel"
        case .under: return ", unter dem Ziel"
        case .over: return ", über dem Ziel"
        }
    }
}
