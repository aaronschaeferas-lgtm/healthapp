import SwiftUI
import UIKit

/// Teil 22 · Planer als Sheet über Heute: Griff, zwei Höhen (mittel/groß, Start groß), Wischen nach unten
/// oder X schließt. Bewusst eine eigene Ebene statt `.sheet`: Unterseiten (Routinen, Journal), Wochenplanung,
/// Anpassen, Tagesrückblick und Toasts legen sich so ganz normal darüber.
enum PlannerSheetDetent: Equatable { case medium, large }

struct PlannerSheetLayer<Content: View>: View {
    @Binding var detent: PlannerSheetDetent
    let now: Date
    let phase: PlannerPhaseInfo
    /// Teil 22, Etappe 2: "Neu planen", sobald der Tag geplant ist.
    var onReplan: (() -> Void)? = nil
    let onClose: () -> Void
    @ViewBuilder let content: () -> Content

    @State private var drag: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Abstand des Sheets unter der Statusleiste.
    private static var topGap: CGFloat { 10 }

    var body: some View {
        GeometryReader { proxy in
            let height = max(320, proxy.size.height - Self.topGap)
            let medium = (height * 0.45).rounded()
            let base: CGFloat = detent == .large ? 0 : medium
            let raw = base + drag
            // Nach oben nur ein kurzer Gummiband-Weg.
            let offset = raw < 0 ? raw * 0.12 : raw
            ZStack(alignment: .top) {
                // Antippen auf das sichtbare Heute schließt.
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture(perform: onClose)
                card(height: height, medium: medium)
                    .offset(y: Self.topGap + offset)
            }
        }
        .ignoresSafeArea(.container, edges: .bottom)
    }

    private var shape: UnevenRoundedRectangle {
        UnevenRoundedRectangle(topLeadingRadius: AppPalette.radiusSheet, topTrailingRadius: AppPalette.radiusSheet, style: .continuous)
    }

    private func card(height: CGFloat, medium: CGFloat) -> some View {
        VStack(spacing: 0) {
            header
                .contentShape(Rectangle())
                .gesture(dragGesture(height: height, medium: medium))
            content()
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .frame(height: height, alignment: .top)
        // Pulse: Sheet auf Surface 1 mit feiner Linie, Radius 24.
        .background(shape.fill(AppPalette.surface))
        .overlay(shape.stroke(AppPalette.border, lineWidth: 1))
        .clipShape(shape)
    }

    // MARK: Kopf

    private var header: some View {
        VStack(spacing: 0) {
            Capsule()
                .fill(Color.white.opacity(0.25))
                .frame(width: 40, height: 5)
                .padding(.top, 8)
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(PremiumFormat.headerDate(now))
                        .font(AppPalette.font(12.5, .medium))
                        .foregroundStyle(AppPalette.textSecondary)
                        .lineLimit(1)
                    Text("Dein Tag")
                        .font(AppPalette.headline(22, .bold))
                        .pulseHeadline(22)
                        .foregroundStyle(AppPalette.textPrimary)
                }
                Spacer(minLength: 6)
                if let onReplan {
                    Button {
                        Feedback.play(.press)
                        onReplan()
                    } label: {
                        Text("Neu planen")
                            .font(AppPalette.font(12.5, .bold))
                            .foregroundStyle(AppPalette.accentCoral)
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                phasePill
                Button {
                    Feedback.play(.press)
                    onClose()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                        .frame(width: 34, height: 34)
                        .background(Color.white.opacity(0.08), in: Circle())
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PlayfulPressStyle())
                .accessibilityLabel("Schließen")
            }
            .padding(.leading, 20)
            .padding(.trailing, 10)
            .padding(.top, 6)
            .padding(.bottom, 8)
        }
    }

    /// "Tag · bis 19:50" in der Farbe der Phase (Teil 13).
    private var phasePill: some View {
        let kind = phase.phase
        return HStack(spacing: 6) {
            Image(systemName: kind.icon)
                .font(.system(size: 12, weight: .semibold))
            Text("\(kind.label) · bis \(PremiumFormat.time(phase.until))")
                .font(AppPalette.font(12, .bold))
                .monospacedDigit()
                .lineLimit(1)
        }
        .foregroundStyle(kind.color)
        .padding(.horizontal, 11)
        .frame(height: 30)
        .background(kind.color.opacity(0.12), in: Capsule())
        .accessibilityElement(children: .combine)
    }

    // MARK: Ziehen

    /// Loslassen: weit genug nach unten (oder schnell) → schließen, sonst die nähere Höhe.
    private func dragGesture(height: CGFloat, medium: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 6, coordinateSpace: .global)
            .onChanged { value in drag = value.translation.height }
            .onEnded { value in
                let base: CGFloat = detent == .large ? 0 : medium
                let projected = base + value.predictedEndTranslation.height
                if projected > medium + (height - medium) * 0.35 {
                    onClose()
                    return
                }
                let target: PlannerSheetDetent = projected > medium * 0.5 ? .medium : .large
                if target != detent { Feedback.play(.soft) }
                withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .timingCurve(0.16, 1, 0.3, 1, duration: 0.45)) {
                    detent = target
                    drag = 0
                }
            }
    }
}

/// Heute tritt hinter dem Sheet zurück: runde Ecken um den ganzen Bildschirm (inkl. Statusleiste, `top`/`bottom`
/// = sichere Ränder). Ohne Sheet reicht der Ausschnitt weit über den Rand – es wird nichts abgeschnitten.
struct RecedeClip: Shape {
    var radius: CGFloat
    var top: CGFloat
    var bottom: CGFloat

    var animatableData: CGFloat {
        get { radius }
        set { radius = newValue }
    }

    func path(in rect: CGRect) -> Path {
        guard radius > 0.5 else { return Path(rect.insetBy(dx: -2000, dy: -2000)) }
        let full = CGRect(x: rect.minX, y: rect.minY - top, width: rect.width, height: rect.height + top + bottom)
        return Path(roundedRect: full, cornerRadius: radius, style: .continuous)
    }

    /// Sichere Ränder des Fensters (Statusleiste, Home-Balken).
    @MainActor
    static var windowInsets: UIEdgeInsets {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        return scene?.keyWindow?.safeAreaInsets ?? .zero
    }
}

// MARK: - Aktionen (Tag-Phase)

/// Kopf leeren · Woche planen · Routinen · Abschließen.
struct PlannerActionsRow: View {
    let onBrainDump: () -> Void
    let onPlanWeek: (() -> Void)?
    let onRoutines: () -> Void
    let onCloseDay: (() -> Void)?

    var body: some View {
        HStack(spacing: 6) {
            tile("brain", AppPalette.fillSuccess, "Kopf leeren", onBrainDump)
            if let onPlanWeek {
                tile("calendar", AppPalette.accentBlue, "Woche planen", onPlanWeek)
            }
            tile("checklist", AppPalette.fillSuccess, "Routinen", onRoutines)
            if let onCloseDay {
                tile("moon", AppPalette.accentBlue, "Abschließen", onCloseDay)
            }
        }
    }

    private func tile(_ icon: String, _ color: Color, _ title: String, _ action: @escaping () -> Void) -> some View {
        Button {
            Feedback.play(.press)
            action()
        } label: {
            VStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(color)
                    .frame(height: 22)
                Text(title)
                    .font(AppPalette.font(11.5, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous).strokeBorder(Color.white.opacity(0.07), lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
        }
        .buttonStyle(PlayfulPressStyle(scale: 0.96))
    }
}

// MARK: - Kopf leeren (schnell erfassen)

/// Gedanken tagsüber loswerden – sie stehen abends im Tagesabschluss bzw. in "Kopf leeren" des Planers.
struct BrainDumpQuickSheet: View {
    @ObservedObject var planner: PlannerStore
    let onToast: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @FocusState private var focused: Bool

    private var thoughts: [PlannerThought] { planner.today.thoughts }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Kopf leeren")
                    .font(AppPalette.headline(20, .bold))
                    .pulseHeadline(20)
                    .foregroundStyle(AppPalette.textPrimary)
                Spacer()
                Button("Fertig") { dismiss() }
                    .font(AppPalette.font(16, .bold))
                    .foregroundStyle(AppPalette.fillSuccess)
                    .frame(minHeight: 44)
                    .buttonStyle(.plain)
            }
            Text("Alles, was gerade rumschwirrt – raus damit. Abends sortierst du es beim Tagesabschluss.")
                .font(AppPalette.font(14))
                .foregroundStyle(AppPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 10) {
                TextField("Gedanke …", text: $text)
                    .font(AppPalette.font(15.5))
                    .foregroundStyle(AppPalette.textPrimary)
                    .focused($focused)
                    .submitLabel(.done)
                    .onSubmit(add)
                Button(action: add) {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(AppPalette.onAccent)
                        .frame(width: 36, height: 36)
                        .background(AppPalette.fillSuccess, in: Circle())
                }
                .buttonStyle(PlayfulPressStyle())
                .disabled(text.trimmed.isEmpty)
                .opacity(text.trimmed.isEmpty ? 0.4 : 1)
                .accessibilityLabel("Hinzufügen")
            }
            .padding(.leading, 16)
            .padding(.trailing, 8)
            .padding(.vertical, 8)
            .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Color.white.opacity(0.1), lineWidth: 1))

            ScrollView {
                VStack(spacing: 8) {
                    ForEach(Array(thoughts.reversed())) { thought in
                        row(thought)
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                }
                .animation(.premium(0.3), value: thoughts.map(\.id))
            }
            .scrollIndicators(.hidden)
        }
        .padding(20)
        .background(AppPalette.surface.ignoresSafeArea())
        .onAppear { focused = true }
    }

    private func row(_ thought: PlannerThought) -> some View {
        HStack(spacing: 10) {
            Text(thought.text)
                .font(AppPalette.font(15))
                .foregroundStyle(AppPalette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 6)
            Button("Morgen") {
                planner.moveThoughtToTomorrow(thought)
                onToast("Für morgen gemerkt")
            }
            .font(AppPalette.font(13, .bold))
            .foregroundStyle(AppPalette.fillSuccess)
            .padding(.horizontal, 12)
            .frame(height: 34)
            .background(AppPalette.fillSuccess.opacity(0.12), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
            .buttonStyle(.plain)
            Button {
                planner.update { $0.thoughts.removeAll { $0.id == thought.id } }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(AppPalette.textMuted)
                    .frame(width: 34, height: 34)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Löschen")
        }
        .padding(.leading, 16)
        .padding(.trailing, 6)
        .frame(minHeight: 54)
        .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous).strokeBorder(Color.white.opacity(0.06), lineWidth: 1))
    }

    private func add() {
        let value = text.trimmed
        guard !value.isEmpty else { return }
        planner.update { $0.thoughts.append(PlannerThought(text: value)) }
        text = ""
        Feedback.play(.tick)
        focused = true
    }
}
