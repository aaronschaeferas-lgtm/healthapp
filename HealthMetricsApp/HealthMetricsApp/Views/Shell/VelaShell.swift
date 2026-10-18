import SwiftUI

// Vela-Navigations-Shell (Phase 3): Kopf jedes Tabs mit den globalen Knöpfen (AyriAI, Profil), Live-Leiste für
// ein laufendes Training und der Hinweis „Im Studio angekommen“ über der Tab Bar.

// MARK: - Umgebung

private struct VelaOpenProfileKey: EnvironmentKey {
    static let defaultValue: (() -> Void)? = nil
}

extension EnvironmentValues {
    /// Profil-Knopf im Tab-Header → Einstellungen (Sheet).
    var velaOpenProfile: (() -> Void)? {
        get { self[VelaOpenProfileKey.self] }
        set { self[VelaOpenProfileKey.self] = newValue }
    }
}

// MARK: - Tab-Header

/// Zusätzlicher Knopf im Tab-Header (Übergang, bis die Screens in Phase 4 neu gebaut sind).
struct VelaHeaderExtra: Identifiable {
    let icon: VelaIconName
    let label: String
    let action: () -> Void

    var id: String { label }
}

/// Großer Kopf eines Tabs (DESIGN.md §3 `VelaHeader`): Untertitel + Titel, rechts AyriAI-Orbit und Profil – in
/// jedem Tab gleich. Beide Knöpfe sind Ziele der App-Tour.
struct VelaTabHeader<Subtitle: View>: View {
    var subtitle: String?
    let title: String
    var extras: [VelaHeaderExtra] = []
    let subtitleView: () -> Subtitle

    @Environment(\.askAyri) private var askAyri
    @Environment(\.velaOpenProfile) private var openProfile
    @AppStorage("hm.userName") private var userName = ""

    init(subtitle: String? = nil, title: String, extras: [VelaHeaderExtra] = [],
         @ViewBuilder subtitleView: @escaping () -> Subtitle) {
        self.subtitle = subtitle
        self.title = title
        self.extras = extras
        self.subtitleView = subtitleView
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: VelaSpace.s3) {
            VStack(alignment: .leading, spacing: 2) {
                if let subtitle {
                    Text(subtitle)
                        .font(VelaFont.labelRegular)
                        .foregroundStyle(VelaColor.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
                subtitleView()
                Text(title)
                    .font(VelaFont.titleL)
                    .tracking(VelaFont.tracking(forSize: 30))
                    .foregroundStyle(VelaColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .accessibilityAddTraits(.isHeader)
            }
            Spacer(minLength: 0)
            HStack(spacing: VelaSpace.s2) {
                ForEach(extras) { extra in
                    VelaIconButton(icon: extra.icon, label: extra.label, action: extra.action)
                }
                if let askAyri {
                    VelaAyriButton { askAyri() }
                        .tourTarget(.ayriButton)
                }
                if let openProfile {
                    VelaProfileButton(initials: initials, action: openProfile)
                        .tourTarget(.profileButton)
                }
            }
        }
        .padding(.top, VelaSpace.s3)
    }

    private var initials: String {
        let name = userName.trimmingCharacters(in: .whitespaces)
        return name.isEmpty ? "Du" : VelaAvatar.initials(from: name)
    }
}

extension VelaTabHeader where Subtitle == EmptyView {
    init(subtitle: String? = nil, title: String, extras: [VelaHeaderExtra] = []) {
        self.init(subtitle: subtitle, title: title, extras: extras, subtitleView: { EmptyView() })
    }
}

// MARK: - Live-Leiste

/// Zeigt die Live-Leiste, solange ein Training läuft und dessen Vollbild minimiert ist. Wischt man sie weg, bleibt
/// sie für dieses Training ausgeblendet (dann übernimmt der Jetzt-Slot „Fortsetzen“, Phase 4).
struct VelaLiveBarHost: View {
    @ObservedObject var controller: ActiveWorkoutController
    @Binding var hiddenWorkoutID: UUID?

    var body: some View {
        if let workout = controller.workout, !controller.isPresented, hiddenWorkoutID != workout.id {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                VelaLiveBar(
                    title: workout.name.isEmpty ? workout.type.label : workout.name,
                    elapsed: TrainingMath.clock(workout.activeTime(at: context.date)),
                    bpm: currentBPM(workout, now: context.date),
                    icon: workout.isStrength ? .strength : .route,
                    isPaused: workout.isPaused,
                    onOpen: { controller.open() },
                    onDismiss: {
                        withAnimation(VelaMotion.standard) { hiddenWorkoutID = workout.id }
                    }
                )
            }
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }

    /// Letzter Pulswert, wenn er höchstens 15 s alt ist.
    private func currentBPM(_ workout: ActiveWorkout, now: Date) -> Int? {
        guard let last = workout.heartRate.last, now.timeIntervalSince(last.t) <= 15 else { return nil }
        return last.bpm
    }
}

// MARK: - Im Studio angekommen

/// Hinweis über der Tab Bar, wenn die App am Studio-Ort ein Training vermutet (ersetzt die Studio-Insel):
/// Vorlage laut Wochenplan starten oder ein anderes Training wählen; nach unten wischen bzw. ✕ schließt.
struct VelaStudioPromptBar: View {
    let prompt: LiveTrainingDetection.StudioPrompt
    let onStart: () -> Void
    let onOther: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: VelaSpace.s3) {
            HStack(alignment: .top, spacing: VelaSpace.s3) {
                VelaIcon(name: .goal, size: 20)
                    .foregroundStyle(VelaColor.textPrimary)
                    .frame(width: 36, height: 36)
                    .background(VelaColor.bgRaised, in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text("Im Studio angekommen")
                        .font(VelaFont.titleS)
                        .foregroundStyle(VelaColor.textPrimary)
                    Text(subtitle)
                        .font(VelaFont.caption)
                        .foregroundStyle(VelaColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Button(action: onDismiss) {
                    VelaIcon(name: .close, size: 16)
                        .foregroundStyle(VelaColor.textTertiary)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Schließen")
            }
            HStack(spacing: VelaSpace.s2) {
                Button(prompt.templateName.map { "\($0) starten" } ?? "Training starten", action: onStart)
                    .buttonStyle(VelaButtonStyle(.primary, size: .medium, fullWidth: true))
                Button("Andere", action: onOther)
                    .buttonStyle(VelaButtonStyle(.secondary, size: .medium))
            }
        }
        .padding(VelaSpace.s4)
        .velaSurface(.overlay, radius: VelaRadius.xl)
        .padding(.horizontal, VelaSpace.s3)
        .gesture(
            DragGesture(minimumDistance: 20).onEnded { value in
                if value.translation.height > 40 { onDismiss() }
            }
        )
        .accessibilityElement(children: .contain)
    }

    private var subtitle: String {
        if let name = prompt.templateName {
            return "Laut Wochenplan heute: \(name)" + (prompt.exerciseCount > 0 ? " · \(prompt.exerciseCount) Übungen" : "")
        }
        return "Training aufzeichnen? Puls und Sätze landen direkt im Verlauf."
    }
}
