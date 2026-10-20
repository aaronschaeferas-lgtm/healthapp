import SwiftUI

// MARK: - Ziele der Tour

/// Elemente, die die App-Tour (Teil 11) hervorhebt. Sie werden über `.tourTarget(_:)` markiert und per
/// Anker vermessen – keine festen Koordinaten, passt sich jeder Bildschirmgröße an.
enum TourTarget: String, CaseIterable {
    /// Vela: Anker der neuen Struktur (Heute-Fokus, Jetzt-Slot, fünf Tabs, globale Knöpfe im Header).
    case todayFocus, nowSlot, tabBody, tabTraining, tabFood, tabDay, ayriButton, profileButton
}

struct TourTargetKey: PreferenceKey {
    static let defaultValue: [TourTarget: Anchor<CGRect>] = [:]
    static func reduce(value: inout [TourTarget: Anchor<CGRect>], nextValue: () -> [TourTarget: Anchor<CGRect>]) {
        value.merge(nextValue()) { $1 }
    }
}

extension View {
    /// Markiert ein Element als Ziel der App-Tour (`nil` = kein Ziel).
    func tourTarget(_ target: TourTarget?) -> some View {
        anchorPreference(key: TourTargetKey.self, value: .bounds) { anchor in
            target.map { [$0: anchor] } ?? [:]
        }
    }
}

/// Eine Station: Ziel, Titel, Text, Akzentfarbe und Eckenradius des Spotlights.
struct TourStation {
    let target: TourTarget
    let title: String
    let text: String
    let accent: Color
    let radius: CGFloat

    static let all: [TourStation] = [
        TourStation(target: .todayFocus, title: "Wie es dir geht",
                    text: "Oben steht dein Hauptwert für heute. Tippen führt zur Detailseite mit Verlauf und Einflüssen.",
                    accent: VelaColor.accentRecovery, radius: 24),
        TourStation(target: .nowSlot, title: "Was jetzt dran ist",
                    text: "Hier steht immer genau eine Sache, die gerade zählt – Los-Check, Training, Check-in oder dein nächster Termin.",
                    accent: VelaColor.textPrimary, radius: 22),
        TourStation(target: .tabBody, title: "Körper",
                    text: "Alle Messwerte mit Verlauf: Erholung, Schlaf, Belastung, Stress, Vitalwerte, AyriAge und der Wochenrückblick.",
                    accent: VelaColor.accentRecovery, radius: 14),
        TourStation(target: .tabTraining, title: "Training",
                    text: "Heute laut Plan starten, dein Ziel verfolgen, Vorlagen und deine Entwicklung.",
                    accent: VelaColor.textPrimary, radius: 14),
        TourStation(target: .tabFood, title: "Ernährung",
                    text: "Essen erfassen, scannen oder fotografieren – mit Tagesbudget, Zielen, Trends und Intervallfasten.",
                    accent: VelaColor.textPrimary, radius: 14),
        TourStation(target: .tabDay, title: "Tag",
                    text: "Dein Planer: Los-Check, Top 3, Zeitleiste, Abendroutine und Journal.",
                    accent: VelaColor.textPrimary, radius: 14),
        TourStation(target: .ayriButton, title: "AyriAI",
                    text: "Frag AyriAI zu deinen Daten – von jedem Bereich aus.",
                    accent: VelaColor.accentRecovery, radius: 22),
        TourStation(target: .profileButton, title: "Profil & Einstellungen",
                    text: "Ziele, Weckzeit, Kalender und Mitteilungen. Diese Tour findest du dort unter „Hilfe“.",
                    accent: VelaColor.textPrimary, radius: 22),
    ]
}

/// Ablauf: Willkommen → Stationen 1–8 → Startklar.
enum OnboardingStage: Equatable {
    case welcome
    case station(Int)
    case ready
}

/// Erledigte Punkte der "Startklar"-Liste.
struct OnboardingSetupState {
    let goals: Bool
    let sleep: Bool
    let calendar: Bool
}

// MARK: - Ebene

/// Die Tour als Ebene über der echten Oberfläche: Schleier (Willkommen/Startklar) bzw. Spotlight mit
/// Erklärkarte. Fängt alle Berührungen ab – hervorgehobene Elemente sind während der Tour nicht bedienbar.
struct OnboardingOverlay: View {
    let stage: OnboardingStage
    let targets: [TourTarget: CGRect]
    let safeArea: EdgeInsets
    let setup: OnboardingSetupState
    let onStartTour: () -> Void
    let onSkip: () -> Void
    let onNext: () -> Void
    let onBack: () -> Void
    let onEndTour: () -> Void
    let onFinish: () -> Void
    let onOpenSetting: (AppSettingsView.Section) -> Void

    var body: some View {
        ZStack {
            switch stage {
            case .welcome:
                OnboardingWelcome(safeArea: safeArea, onStart: onStartTour, onSkip: onSkip)
                    .transition(.opacity)
            case .station(let index):
                OnboardingSpotlight(
                    index: index, targets: targets, safeArea: safeArea,
                    onNext: onNext, onBack: onBack, onEnd: onEndTour
                )
                .transition(.opacity)
            case .ready:
                OnboardingReady(safeArea: safeArea, setup: setup, onFinish: onFinish, onRestart: onStartTour, onOpenSetting: onOpenSetting)
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.35), value: stageKind)
    }

    private var stageKind: Int {
        switch stage {
        case .welcome: return 0
        case .station: return 1
        case .ready: return 2
        }
    }
}

/// Schleier über der App: rgba(5,5,9,.78) + Unschärfe – die Startseite bleibt dahinter erkennbar.
private struct OnboardingVeil: View {
    var body: some View {
        ZStack {
            Rectangle().fill(.ultraThinMaterial)
            Color(red: 5 / 255, green: 5 / 255, blue: 9 / 255).opacity(0.78)
        }
        .environment(\.colorScheme, .dark)
        .ignoresSafeArea()
        .contentShape(Rectangle())
    }
}

// MARK: Willkommen

private struct OnboardingWelcome: View {
    let safeArea: EdgeInsets
    let onStart: () -> Void
    let onSkip: () -> Void
    @State private var start = Date()

    var body: some View {
        ZStack {
            OnboardingVeil()
            WeekPlanClock(start: start, runsFor: 3) { t in
                VStack(spacing: 0) {
                    Spacer(minLength: 20)
                    VelaOrb(state: .breathing, size: .avatar, tint: VelaColor.accentRecovery, scale: 2.062)
                        .tourPop(t, 0.1)
                    VStack(spacing: 12) {
                        Text("Willkommen bei\nVela Health")
                            .font(VelaFont.titleM)
                            .foregroundStyle(VelaColor.textPrimary)
                            .tourIn(t, 0.35)
                        Text("In einer Minute zeige ich dir, wo du was findest – und wie dich AyriAI durch deinen Tag begleitet.")
                            .font(VelaFont.bodyM)
                            .foregroundStyle(VelaColor.textSecondary)
                            .lineSpacing(3)
                            .tourIn(t, 0.5)
                    }
                    .multilineTextAlignment(.center)
                    .padding(.top, 34)
                    .padding(.horizontal, 32)

                    // Vela: fünf Tabs in zwei Reihen.
                    VStack(spacing: 8) {
                        HStack(spacing: 8) {
                            pill(.home)
                            pill(.body)
                            pill(.training)
                        }
                        HStack(spacing: 8) {
                            pill(.food)
                            pill(.day)
                        }
                    }
                    .padding(.top, 26)
                    .tourIn(t, 0.7)

                    Spacer(minLength: 20)

                    VStack(spacing: 12) {
                        WeekPlanPrimaryButton(title: "Tour starten · 1 Min.", icon: nil, action: onStart)
                        Button(action: onSkip) {
                            Text("Überspringen")
                                .font(VelaFont.bodyM)
                                .foregroundStyle(VelaColor.textPrimary)
                                .frame(maxWidth: .infinity)
                                .frame(height: 52)
                                .background(VelaColor.bgRaised, in: RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous).strokeBorder(VelaColor.borderDefault, lineWidth: 1))
                        }
                        .buttonStyle(VelaPlainPressStyle())
                        Text("Jederzeit unter Einstellungen → Hilfe abrufbar.")
                            .font(VelaFont.caption)
                            .foregroundStyle(VelaColor.textTertiary)
                            .padding(.top, 2)
                    }
                    .padding(.horizontal, 24)
                    .padding(.bottom, 12)
                    .tourIn(t, 0.85)
                }
                // Die Ebene liegt randlos über dem Bildschirm – Inhalt innerhalb der sicheren Fläche.
                .padding(.top, safeArea.top)
                .padding(.bottom, safeArea.bottom)
            }
        }
    }

    private func pill(_ tab: RootTab) -> some View {
        HStack(spacing: 6) {
            VelaIcon(name: tab.icon, size: 16)
                .foregroundStyle(VelaColor.textPrimary)
            Text(tab.title)
                .font(VelaFont.label)
                .foregroundStyle(VelaColor.textPrimary)
        }
        .padding(.horizontal, 13)
        .frame(height: 34)
        .background(VelaColor.bgRaised, in: Capsule())
        .overlay(Capsule().strokeBorder(VelaColor.borderDefault, lineWidth: 1))
    }
}

// MARK: Stationen

/// Spotlight: abgerundetes Rechteck um das Ziel, alles andere abgedunkelt (rgba(4,4,10,.76)); Rand 1,5 pt in
/// der Akzentfarbe mit Schein und pulsierendem Außenring (2 s). Wechsel gleiten in 650 ms.
private struct OnboardingSpotlight: View {
    let index: Int
    let targets: [TourTarget: CGRect]
    let safeArea: EdgeInsets
    let onNext: () -> Void
    let onBack: () -> Void
    let onEnd: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var cardHeight: CGFloat = 220

    private static let glide = VelaMotion.standard(VelaMotion.slow)

    private var station: TourStation { TourStation.all[min(max(index, 0), TourStation.all.count - 1)] }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let spot = spotRect(in: size)
            ZStack(alignment: .topLeading) {
                SpotlightCutout(rect: spot, radius: station.radius)
                    .fill(Color(red: 4 / 255, green: 4 / 255, blue: 10 / 255).opacity(0.76), style: FillStyle(eoFill: true))

                if spot.width > 0 {
                    RoundedRectangle(cornerRadius: station.radius + 3, style: .continuous)
                        .strokeBorder(station.accent, lineWidth: 1.5)
                        .frame(width: spot.width + 6, height: spot.height + 6)
                        .position(x: spot.midX, y: spot.midY)
                    if !reduceMotion {
                        pulse(spot)
                    }
                }

                card
                    .frame(width: max(0, size.width - 32))
                    .background(
                        GeometryReader { card in
                            Color.clear.preference(key: OnboardingCardHeightKey.self, value: card.size.height)
                        }
                    )
                    .position(x: size.width / 2, y: cardTop(spot: spot, size: size) + cardHeight / 2)
            }
            .animation(reduceMotion ? nil : Self.glide, value: index)
            .animation(reduceMotion ? nil : Self.glide, value: spot)
        }
        .ignoresSafeArea()
        .contentShape(Rectangle())
        .onPreferenceChange(OnboardingCardHeightKey.self) { height in
            if abs(height - cardHeight) > 0.5 { cardHeight = height }
        }
    }

    /// Ziel + 8 pt Luft; fehlt das Ziel, gibt es kein Spotlight (Karte mittig).
    private func spotRect(in size: CGSize) -> CGRect {
        guard let frame = targets[station.target], frame.width > 0 else { return .zero }
        return frame.insetBy(dx: -8, dy: -8)
    }

    /// Über oder unter dem Spotlight – wo mehr Platz ist –, 16 pt Abstand, innerhalb der sicheren Fläche.
    private func cardTop(spot: CGRect, size: CGSize) -> CGFloat {
        let minTop = safeArea.top + 8
        let maxTop = max(minTop, size.height - safeArea.bottom - cardHeight - 8)
        guard spot.width > 0 else { return min(maxTop, max(minTop, (size.height - cardHeight) / 2)) }
        let spaceAbove = spot.minY - safeArea.top
        let spaceBelow = size.height - safeArea.bottom - spot.maxY
        let top = spaceBelow >= spaceAbove ? spot.maxY + 16 : spot.minY - 16 - cardHeight
        return min(maxTop, max(minTop, top))
    }

    private func pulse(_ spot: CGRect) -> some View {
        TimelineView(.animation) { context in
            let cycle = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 2) / 2
            let e = TourMotion.expoOut.solve(cycle)
            RoundedRectangle(cornerRadius: station.radius + 3 + 10 * e, style: .continuous)
                .strokeBorder(station.accent, lineWidth: 1.5)
                .frame(width: spot.width + 6 + 20 * e, height: spot.height + 6 + 20 * e)
                .position(x: spot.midX, y: spot.midY)
                .opacity(0.8 * (1 - e))
        }
        .allowsHitTesting(false)
    }

    private var card: some View {
        let count = TourStation.all.count
        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("\(index + 1) / \(count)")
                    .font(VelaFont.caption)
                    .tracking(1.2)
                    .foregroundStyle(station.accent)
                    .monospacedDigit()
                Spacer()
                // Zweistufig: erster Tipp fragt, zweiter beendet.
                ConfirmEndButton(action: onEnd) { confirming in
                    Text(confirming ? "Wirklich beenden?" : "Tour beenden")
                        .font(VelaFont.label)
                        .foregroundStyle(confirming ? station.accent : VelaColor.textSecondary)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                Text(station.title)
                    .font(VelaFont.titleM)
                    .foregroundStyle(VelaColor.textPrimary)
                Text(station.text)
                    .font(VelaFont.labelRegular)
                    .foregroundStyle(VelaColor.textSecondary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, 14)
            .id(index)
            .transition(.asymmetric(insertion: .opacity.combined(with: .offset(y: 12)), removal: .opacity))

            HStack(spacing: 4) {
                ForEach(0..<count, id: \.self) { dot in
                    Capsule()
                        .fill(dot <= index ? VelaColor.textPrimary : VelaColor.bgPressed)
                        .frame(width: dot == index ? 18 : 6, height: 6)
                }
                Spacer()
                if index > 0 {
                    Button("Zurück", action: onBack)
                        .font(VelaFont.label)
                        .foregroundStyle(VelaColor.textSecondary)
                        .padding(.horizontal, 12)
                        .frame(height: 44)
                        .buttonStyle(.plain)
                }
                Button(action: onNext) {
                    Text(index == count - 1 ? "Fertig" : "Weiter")
                        .font(VelaFont.label)
                        .foregroundStyle(VelaColor.bgBase)
                        .padding(.horizontal, 18)
                        .frame(height: 40)
                        .background(VelaColor.accentRecovery, in: Capsule())
                }
                .buttonStyle(VelaPlainPressStyle())
            }
            .padding(.top, 18)
        }
        .padding(18)
        .background {
            RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous)
                .fill(.ultraThinMaterial)
                .environment(\.colorScheme, .dark)
                .overlay(RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous).fill(Color(red: 24 / 255, green: 24 / 255, blue: 34 / 255).opacity(0.92)))
        }
        .overlay(RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous).strokeBorder(VelaColor.borderDefault, lineWidth: 1))
        // Wischen links/rechts auf der Karte = vor/zurück.
        .gesture(
            DragGesture(minimumDistance: 24)
                .onEnded { value in
                    guard abs(value.translation.width) > abs(value.translation.height) else { return }
                    if value.translation.width < -50 { onNext() }
                    if value.translation.width > 50, index > 0 { onBack() }
                }
        )
    }
}

private struct OnboardingCardHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

/// Abgedunkelte Fläche mit ausgeschnittenem, abgerundetem Rechteck – Position, Größe und Radius animierbar.
private struct SpotlightCutout: Shape {
    var rect: CGRect
    var radius: CGFloat

    var animatableData: AnimatablePair<CGRect.AnimatableData, CGFloat> {
        get { AnimatablePair(rect.animatableData, radius) }
        set {
            rect.animatableData = newValue.first
            radius = newValue.second
        }
    }

    func path(in bounds: CGRect) -> Path {
        var path = Path(bounds)
        if rect.width > 0 {
            path.addRoundedRect(in: rect, cornerSize: CGSize(width: radius, height: radius), style: .continuous)
        }
        return path
    }
}

// MARK: Startklar

private struct OnboardingReady: View {
    let safeArea: EdgeInsets
    let setup: OnboardingSetupState
    let onFinish: () -> Void
    let onRestart: () -> Void
    let onOpenSetting: (AppSettingsView.Section) -> Void
    @State private var start = Date()

    var body: some View {
        ZStack {
            OnboardingVeil()
            WeekPlanClock(start: start, runsFor: 3) { t in
                VStack(spacing: 0) {
                    Spacer(minLength: 20)
                    VelaOrb(state: .breathing, size: .avatar, tint: VelaColor.accentRecovery, scale: 1.5)
                        .tourPop(t, 0.1)
                    VStack(spacing: 10) {
                        Text("Du bist startklar.")
                            .font(VelaFont.titleM)
                            .foregroundStyle(VelaColor.textPrimary)
                            .tourIn(t, 0.3)
                        Text("Drei Dinge, damit AyriAI dich richtig kennt:")
                            .font(VelaFont.labelRegular)
                            .foregroundStyle(VelaColor.textSecondary)
                            .tourIn(t, 0.45)
                    }
                    .multilineTextAlignment(.center)
                    .padding(.top, 26)

                    VStack(spacing: 0) {
                        row(.goals, icon: "scope", color: VelaColor.accentRecovery, title: "Ziele festlegen",
                            subtitle: "Training pro Woche, Zielgewicht, Schritte", done: setup.goals)
                        Rectangle().fill(VelaColor.bgOverlay).frame(height: 1)
                        row(.sleep, icon: "alarm", color: VelaColor.accentRecovery, title: "Weckzeit & Schlafbedarf",
                            subtitle: "für Bettzeit und Abend-Intro", done: setup.sleep)
                        Rectangle().fill(VelaColor.bgOverlay).frame(height: 1)
                        row(.calendar, icon: "calendar", color: VelaColor.mood, title: "Kalender verbinden",
                            subtitle: "damit AyriAI um deine Termine plant", done: setup.calendar)
                    }
                    .background(VelaColor.bgRaised, in: RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous).strokeBorder(VelaColor.borderDefault, lineWidth: 1))
                    .padding(.horizontal, 20)
                    .padding(.top, 22)
                    .tourIn(t, 0.6)

                    Spacer(minLength: 20)

                    VStack(spacing: 12) {
                        WeekPlanPrimaryButton(title: "Los geht's", icon: nil, action: onFinish)
                        Button("Tour noch einmal ansehen", action: onRestart)
                            .font(VelaFont.label)
                            .foregroundStyle(VelaColor.textSecondary)
                            .frame(height: 44)
                            .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 8)
                    .tourIn(t, 0.8)
                }
                .padding(.top, safeArea.top)
                .padding(.bottom, safeArea.bottom)
            }
        }
    }

    private func row(_ section: AppSettingsView.Section, icon: String, color: Color, title: String, subtitle: String, done: Bool) -> some View {
        Button { onOpenSetting(section) } label: {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.subheadline)
                    .foregroundStyle(color)
                    .frame(width: 36, height: 36)
                    .background(color.opacity(0.14), in: RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(VelaFont.bodyM)
                        .foregroundStyle(VelaColor.textPrimary)
                    Text(subtitle)
                        .font(VelaFont.labelRegular)
                        .foregroundStyle(VelaColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 6)
                if done {
                    Image(systemName: "checkmark")
                        .font(.caption2)
                        .foregroundStyle(VelaColor.bgBase)
                        .frame(width: 22, height: 22)
                        .background(VelaColor.accentRecovery, in: Circle())
                } else {
                    Image(systemName: "chevron.right")
                        .font(.footnote)
                        .foregroundStyle(VelaColor.textTertiary)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
