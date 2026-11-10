import SwiftUI

// Navigations-Shell: Kopf jedes Tabs (seit Nachtgold Phase 2 im Layout `ng-trtab-head`), dazu die früheren
// Vela-Leisten (Live, Studio), die Phase 7 entfernt.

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

/// Kopf eines Tabs im Nachtgold-Layout (`ng-trtab-head`): oben links auf Höhe des Schnellzugriffs die kleine Zeile
/// (Datum, Woche), direkt darunter der große Titel, beide bündig am Seitenrand. Rechts neben dem Titel ist Platz für
/// genau eine Sache (`aside`). AyriAI und Profil liegen nicht mehr im Kopf, sondern als Schnellzugriff in der Shell.
///
/// Übergang bis zu den Phasen 4–6: Zusätzliche Knöpfe (`extras`) stehen ohne `aside` als runde Knöpfe neben dem
/// Titel, mit `aside` als Kapseln unter dem Titel.
struct VelaTabHeader<Subtitle: View>: View {
    var subtitle: String?
    let title: String
    var extras: [VelaHeaderExtra] = []
    var aside: AnyView?
    let subtitleView: () -> Subtitle

    init(subtitle: String? = nil, title: String, extras: [VelaHeaderExtra] = [], aside: AnyView? = nil,
         @ViewBuilder subtitleView: @escaping () -> Subtitle) {
        self.subtitle = subtitle
        self.title = title
        self.extras = extras
        self.aside = aside
        self.subtitleView = subtitleView
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Kleine Zeile auf Höhe des Schnellzugriffs; rechts bleibt Platz für ihn.
            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 2) {
                    if let subtitle {
                        Text(subtitle)
                            .ngFont(.meta)
                            .foregroundStyle(NGColor.inkSoft)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                    subtitleView()
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkSoft)
                }
                Spacer(minLength: NGHeadMetrics.quickAccessWidth)
            }
            .frame(minHeight: NGHeadMetrics.firstRow)

            HStack(alignment: .center, spacing: NGSpace.s) {
                Text(title)
                    .ngFont(.titleLarge)
                    .foregroundStyle(NGColor.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .layoutPriority(1)
                    .accessibilityAddTraits(.isHeader)
                if let aside {
                    aside
                        .frame(maxWidth: .infinity, alignment: .trailing)
                } else {
                    Spacer(minLength: 0)
                    extraButtons
                }
            }
            .frame(minHeight: 44)

            if aside != nil, !extras.isEmpty {
                extraChips
                    .padding(.top, NGSpace.s)
            }
        }
    }

    private var extraButtons: some View {
        HStack(spacing: NGSpace.xs) {
            ForEach(extras) { extra in
                Button(action: extra.action) {
                    VelaIcon(name: extra.icon, size: 19)
                        .foregroundStyle(NGColor.ink)
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(NGColor.fill))
                        .frame(width: NGLayout.hitTarget, height: NGLayout.hitTarget)
                        .contentShape(Circle())
                }
                .buttonStyle(.ngGlass)
                .accessibilityLabel(extra.label)
            }
        }
    }

    private var extraChips: some View {
        HStack(spacing: NGSpace.xs) {
            ForEach(extras) { extra in
                Button(action: extra.action) {
                    HStack(spacing: 6) {
                        VelaIcon(name: extra.icon, size: 15)
                        Text(extra.label)
                            .ngFont(.callout)
                    }
                    .foregroundStyle(NGColor.ink)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 34)
                    .background(Capsule(style: .continuous).fill(NGColor.scrimPill))
                    .frame(minHeight: NGLayout.hitTarget)
                    .contentShape(Capsule())
                }
                .buttonStyle(.ngGlass)
            }
        }
    }
}

extension VelaTabHeader where Subtitle == EmptyView {
    init(subtitle: String? = nil, title: String, extras: [VelaHeaderExtra] = [], aside: AnyView? = nil) {
        self.init(subtitle: subtitle, title: title, extras: extras, aside: aside, subtitleView: { EmptyView() })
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
