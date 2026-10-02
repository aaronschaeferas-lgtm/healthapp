import SwiftUI

/// Detailseite einer Übung (aus der Trainingsentwicklung): geschätztes Maximalgewicht (e1RM) mit
/// Veränderung, Verlauf mit Bestwert-Punkten und Prognose für die nächsten 4 Wochen, Empfehlung fürs
/// nächste Mal (lässt sich als Ziel in die Vorlage übernehmen), Wiederholungs-Maxima, Bestleistungen,
/// Verlauf aller Einheiten und eine Notiz zur Übung.
struct ExerciseDetailView: View {
    let progress: ExerciseProgress
    @ObservedObject var store: TrainingAvatarStore
    let onClose: () -> Void

    @State private var metric: ProgressMetric = .e1rm
    @State private var showsAllSessions = false
    @State private var adopted = false

    private var bodyweight: Bool { progress.isBodyweight }
    private var metrics: [ProgressMetric] { bodyweight ? [.reps, .volume] : [.e1rm, .topSet, .volume, .reps] }
    private var activeMetric: ProgressMetric { metrics.contains(metric) ? metric : metrics[0] }

    private static let longDate: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "d. MMMM"
        return formatter
    }()

    var body: some View {
        PremiumFocusScaffold(glow: .home, onClose: onClose) {
            DetailHeader(
                title: progress.name,
                dateText: progress.subtitle.isEmpty ? "Übung" : progress.subtitle,
                info: .exercise,
                infoValues: infoValues,
                onBack: onClose
            )
            .fadeUp(0)
        } sections: {
            let color = AppPalette.age
            FocusSection("Überblick", color: color) {
                VStack(alignment: .leading, spacing: 16) {
                    hero.fadeUp(1)
                    chartCard.fadeUp(2)
                }
            }
            if let suggestion = progress.suggestion {
                FocusSection("Nächstes Mal", color: color) { nextCard(suggestion).fadeUp(3) }
            }
            if !bodyweight, let e1RM = progress.last?.e1RM, e1RM > 0 {
                FocusSection("Wdh.-Maxima", color: color) { repMaximaCard(e1RM: e1RM).fadeUp(4) }
            }
            FocusSection("Bestwerte", color: color) { bestsCard.fadeUp(5) }
            FocusSection("Verlauf", color: color) { historySection.fadeUp(6) }
            FocusSection("Notiz", color: color) {
                VStack(spacing: 16) {
                    noteCard.fadeUp(7)
                    AskTopicChip(topic: .exercise(progress.name)).fadeUp(8)
                }
            }
        }
    }

    /// Eigene Werte für das ⓘ: bester Satz der letzten Einheit und das daraus geschätzte Maximalgewicht.
    private var infoValues: [InfoValue] {
        guard let last = progress.last, !last.sets.isEmpty else { return [] }
        let top = last.topSet
        if last.isBodyweight {
            return [
                InfoValue(label: "Meiste Wdh. (letzte Einheit)", value: "\(top.reps)"),
                InfoValue(label: "Wiederholungen gesamt", value: "\(last.totalReps)"),
            ]
        }
        return [
            InfoValue(label: "Bester Satz", value: top.longText),
            InfoValue(
                label: "e1RM = \(StrengthMath.kg(top.kg)) × (1 + \(top.reps) ÷ 30)",
                value: "\(StrengthMath.kg(last.e1RM)) kg"
            ),
            InfoValue(label: "Volumen (kg × Wdh.)", value: "\(PremiumFormat.num(last.volume)) kg"),
        ]
    }

    // MARK: Kopf

    private var hero: some View {
        let recent = progress.recent
        let first = recent.first?.primaryValue ?? 0
        let last = recent.last?.primaryValue ?? 0
        let delta = last - first
        let percent = first > 0 ? delta / first * 100 : 0
        let prs = recent.filter(\.isPR).count

        return VStack(alignment: .leading, spacing: 10) {
            PremiumLabel(text: bodyweight ? "Meiste Wiederholungen" : "Geschätztes Maximalgewicht (e1RM)")
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                AnimatedNumber(value: bodyweight ? last : StrengthMath.roundToHalf(last), decimals: bodyweight || last == last.rounded() ? 0 : 1)
                    .font(AppPalette.font(64, .ultraLight))
                    .tracking(-3)
                    .foregroundStyle(AppPalette.textPrimary)
                Text(bodyweight ? "Wdh." : "kg")
                    .font(AppPalette.font(20, .light))
                    .foregroundStyle(AppPalette.textSecondary)
                Spacer(minLength: 6)
                if recent.count >= 2 {
                    HStack(spacing: 6) {
                        Image(systemName: delta >= 0 ? "arrow.up" : "arrow.down")
                            .font(.system(size: 11, weight: .bold))
                        Text("\(delta >= 0 ? "+" : "−")\(bodyweight ? "\(Int(abs(delta).rounded()))" : StrengthMath.kg(abs(delta)) + " kg") · \(DevFormat.signedPercent(percent))")
                            .font(AppPalette.font(13, .bold))
                            .monospacedDigit()
                    }
                    .foregroundStyle(delta >= 0 ? AppPalette.fillSuccess : AppPalette.accentCoral)
                    .padding(.horizontal, 12)
                    .frame(height: 30)
                    .background((delta >= 0 ? AppPalette.fillSuccess : AppPalette.accentCoral).opacity(0.12), in: Capsule())
                }
            }
            if let firstDate = recent.first?.date {
                Text("in \(recent.count) Einheit\(recent.count == 1 ? "" : "en") seit \(Self.longDate.string(from: firstDate)) · \(prs) Bestwert\(prs == 1 ? "" : "e")")
                    .font(AppPalette.font(13.5))
                    .foregroundStyle(AppPalette.textSecondary)
            }
        }
        .padding(.horizontal, 4)
        .padding(.top, 6)
    }

    // MARK: Verlauf-Diagramm

    private var chartCard: some View {
        let recent = progress.recent
        let metric = activeMetric
        let forecast = progress.forecast(metric)
        let format: (Double) -> String = { metric.format($0, bodyweight: bodyweight) }
        let unit = metric.unit(bodyweight: bodyweight)

        return VStack(alignment: .leading, spacing: 18) {
            FullWidthSegmented(
                options: metrics.map { (value: $0, label: $0.label) },
                selection: Binding(get: { activeMetric }, set: { self.metric = $0 })
            )
            ProgressLineChart(
                values: recent.map { metric.value($0) },
                dates: recent.map(\.date),
                prFlags: recent.map(\.isPR),
                height: 170,
                forecast: forecast,
                showsAxis: true,
                format: format,
                unit: unit
            )
            .id(metric.rawValue)

            HStack(spacing: 16) {
                HStack(spacing: 6) {
                    Circle().fill(AppPalette.fillSuccess).frame(width: 8, height: 8)
                    Text("Bestwert").font(AppPalette.font(12)).foregroundStyle(AppPalette.textSecondary)
                }
                if let forecast {
                    HStack(spacing: 6) {
                        Rectangle()
                            .stroke(style: StrokeStyle(lineWidth: 2, dash: [3, 3]))
                            .foregroundStyle(AppPalette.age)
                            .frame(width: 14, height: 1)
                        Text("Prognose: \(format(forecast)) \(unit == "kg e1RM" ? "kg" : unit) in 4 Wochen")
                            .font(AppPalette.font(12))
                            .foregroundStyle(AppPalette.textSecondary)
                    }
                }
            }
        }
        .playfulCard()
    }

    // MARK: Nächstes Mal

    private func nextCard(_ suggestion: NextStepSuggestion) -> some View {
        let template = progress.group
        let alreadySet = store.exerciseTargets[progress.name] == suggestion.target
        let done = adopted || alreadySet

        return VStack(alignment: .leading, spacing: 12) {
            PremiumLabel(text: "Nächstes Mal", color: AppPalette.age)
            Text(suggestion.headline)
                .font(AppPalette.font(24, .semibold))
                .tracking(-0.4)
                .foregroundStyle(AppPalette.textPrimary)
            Text(suggestion.detail)
                .font(AppPalette.font(14.5))
                .foregroundStyle(AppPalette.textSecondary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                store.setTarget(suggestion.target, forExercise: progress.name, template: template)
                withAnimation(.premium(0.3)) { adopted = true }
            } label: {
                HStack(spacing: 8) {
                    if done { Image(systemName: "checkmark").font(.system(size: 14, weight: .bold)) }
                    Text(done
                         ? "Als Ziel übernommen"
                         : (template.map { "In Vorlage „\($0)“ übernehmen" } ?? "Als Ziel fürs nächste Mal merken"))
                        .font(AppPalette.font(15.5, .bold))
                }
                .foregroundStyle(done ? AppPalette.textPrimary : AppPalette.bgApp)
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(done ? Color.white.opacity(0.08) : AppPalette.textPrimary, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(PlayfulPressStyle())
            .disabled(done)
            .appHaptic(.success, trigger: adopted)
            .padding(.top, 4)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(colors: [AppPalette.age.opacity(0.12), AppPalette.age.opacity(0.03)], startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous)
        )
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(AppPalette.age.opacity(0.25), lineWidth: 1))
    }

    // MARK: Wiederholungs-Maxima

    private func repMaximaCard(e1RM: Double) -> some View {
        let reps = [1, 3, 5, 8, 10, 12]
        let usual = reps.min { abs($0 - progress.usualReps) < abs($1 - progress.usualReps) } ?? 8

        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("Wiederholungs-Maxima")
                    .font(AppPalette.font(17, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Spacer()
                Text("geschätzt")
                    .font(AppPalette.font(12.5))
                    .foregroundStyle(AppPalette.textMuted)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                ForEach(reps, id: \.self) { count in
                    let isUsual = count == usual
                    VStack(alignment: .leading, spacing: 6) {
                        PremiumLabel(text: "\(count) Wdh.", size: 9.5)
                        HStack(alignment: .firstTextBaseline, spacing: 3) {
                            Text(StrengthMath.kg(StrengthMath.weight(forReps: count, e1RM: e1RM)))
                                .font(AppPalette.font(19, .semibold))
                                .foregroundStyle(AppPalette.textPrimary)
                                .monospacedDigit()
                            Text("kg")
                                .font(AppPalette.font(12))
                                .foregroundStyle(AppPalette.textMuted)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(isUsual ? AppPalette.fillSuccess.opacity(0.07) : Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(isUsual ? AppPalette.fillSuccess.opacity(0.45) : Color.white.opacity(0.06), lineWidth: 1))
                }
            }
            Text("Markiert: dein üblicher Bereich (\(progress.usualReps) Wdh.)")
                .font(AppPalette.font(12.5))
                .foregroundStyle(AppPalette.textSecondary)
        }
        .playfulCard()
    }

    // MARK: Bestleistungen

    private var bestsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Bestleistungen")
                .font(AppPalette.font(17, .bold))
                .foregroundStyle(AppPalette.textPrimary)
            HStack(spacing: 8) {
                if bodyweight {
                    bestTile("Meiste Wdh.", progress.mostRepsSet.map { "\($0.set.reps)" } ?? "–", progress.mostRepsSet?.date)
                    let maxTotal = progress.sessions.max { $0.totalReps < $1.totalReps }
                    bestTile("Max. gesamt", maxTotal.map { "\($0.totalReps) Wdh." } ?? "–", maxTotal?.date)
                    bestTile("Einheiten", "\(progress.sessions.count)", progress.sessions.first?.date)
                } else {
                    bestTile("Schwerster Satz", progress.heaviestSet.map { $0.set.shortText } ?? "–", progress.heaviestSet?.date)
                    bestTile("Meiste Wdh.", progress.mostRepsSet.map { $0.set.shortText } ?? "–", progress.mostRepsSet?.date)
                    bestTile("Max. Volumen", progress.maxVolumeSession.map { "\(PremiumFormat.num($0.volume)) kg" } ?? "–", progress.maxVolumeSession?.date)
                }
            }
        }
        .playfulCard()
    }

    private func bestTile(_ label: String, _ value: String, _ date: Date?) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            PremiumLabel(text: label, size: 9.5)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            Text(value)
                .font(AppPalette.font(17, .semibold))
                .foregroundStyle(AppPalette.textPrimary)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            if let date {
                Text(DevFormat.shortDate(date))
                    .font(AppPalette.font(12))
                    .foregroundStyle(AppPalette.textMuted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .subTile(padding: 12)
    }

    // MARK: Verlauf

    private var historySection: some View {
        let sessions = Array(progress.sessions.reversed())
        let shown = showsAllSessions ? sessions : Array(sessions.prefix(5))

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                PremiumLabel(text: "Verlauf")
                Spacer()
                Text("\(sessions.count) Einheit\(sessions.count == 1 ? "" : "en")")
                    .font(AppPalette.font(12.5))
                    .foregroundStyle(AppPalette.textSecondary)
            }
            .padding(.horizontal, 4)
            .padding(.top, 6)

            GroupList {
                ForEach(Array(shown.enumerated()), id: \.element.id) { index, session in
                    if index > 0 { GroupDivider(inset: 18) }
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 8) {
                            Text(DevFormat.weekdayDate(session.date))
                                .font(AppPalette.font(15.5, .bold))
                                .foregroundStyle(AppPalette.textPrimary)
                            if session.isPR {
                                StatusBadge(text: "PR", color: AppPalette.fillSuccess)
                            }
                            Spacer()
                            Text(session.isBodyweight ? "\(session.totalReps) Wdh." : "\(PremiumFormat.num(session.volume)) kg")
                                .font(AppPalette.font(13))
                                .foregroundStyle(AppPalette.textSecondary)
                                .monospacedDigit()
                        }
                        FlowLayout(spacing: 8, lineSpacing: 8) {
                            ForEach(Array(session.sets.enumerated()), id: \.offset) { _, set in
                                Text(set.kg > 0 ? "\(StrengthMath.kg(set.kg)) × \(set.reps) kg" : "\(set.reps) Wdh.")
                                    .font(AppPalette.font(13.5, .semibold))
                                    .foregroundStyle(AppPalette.textPrimary)
                                    .padding(.horizontal, 10)
                                    .frame(height: 32)
                                    .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            }
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 14)
                }
            }

            if sessions.count > 5 {
                Button {
                    withAnimation(.premium(0.4)) { showsAllSessions.toggle() }
                } label: {
                    Text(showsAllSessions ? "Weniger anzeigen" : "Alle Einheiten anzeigen")
                        .font(AppPalette.font(14.5, .bold))
                        .foregroundStyle(AppPalette.fillSuccess)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 44)
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: Notiz

    private var noteCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Notiz zur Übung")
                .font(AppPalette.font(17, .bold))
                .foregroundStyle(AppPalette.textPrimary)
            DebouncedTextField(
                placeholder: "z. B. Sitzhöhe, Griffbreite, Einstellungen …",
                initial: store.exerciseNotes[progress.name] ?? "",
                minHeight: 72
            ) { text in
                store.setNote(text, forExercise: progress.name)
            }
            .id("note-" + progress.name)
        }
        .playfulCard()
    }
}
