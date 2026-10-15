import SwiftUI

/// Transparenz: Für jede berechnete Kennzahl erklärt ein ⓘ oben rechts, wie sie entsteht – Formel, Gewichte
/// und die eigenen Werte von heute. Die Erklärungen liegen gesammelt hier statt als Fließtext auf den
/// Seiten, damit die Anzeigen nicht voller werden.
enum MetricInfo: Identifiable {
    case dayForm, recovery, sleep, strain, stress, vitals
    case vital(VitalzeichenCard.TrendMetricKey)
    case goals, trainingWeek, development, exercise
    case ayriAge, bedtime, departure

    var id: String {
        switch self {
        case .vital(let key): return "vital-" + key.rawValue
        default: return String(describing: self)
        }
    }

    struct Section {
        let title: String
        let lines: [String]
    }

    var title: String {
        switch self {
        case .dayForm: return "Tagesform"
        case .recovery: return "Erholung"
        case .sleep: return "Schlafleistung & Schlafbedarf"
        case .strain: return "Belastung"
        case .stress: return "Stress"
        case .vitals: return "Vitalzeichen"
        case .vital(let key): return key.label
        case .goals: return "Ziele"
        case .trainingWeek: return "Training diese Woche"
        case .development: return "Trainingsentwicklung"
        case .exercise: return "Kraft-Kennzahlen"
        case .ayriAge: return "AyriAge"
        case .bedtime: return "Bettzeit & Abendroutine"
        case .departure: return "Abfahrt & Los-Check"
        }
    }

    var summary: String {
        switch self {
        case .dayForm:
            return "Dein Tageswert aus Erholung und Schlafleistung – eine schnelle Antwort auf „Wie fit bin ich heute?“."
        case .recovery:
            return "Wie gut dein Körper heute auf Belastung vorbereitet ist (0–100 %). Verglichen wird immer mit deinen eigenen Werten, nicht mit anderen."
        case .sleep:
            return "Die Schlafleistung (0–100 %) zeigt, wie gut die letzte Nacht deinen persönlichen Schlafbedarf gedeckt hat."
        case .strain:
            return "Wie stark dein Herz-Kreislauf-System heute gefordert war – Alltag und Training zusammen, auf einer Skala von 0 bis 21."
        case .stress:
            return "Wie aktiviert dein Körper in Ruhe ist (0 = völlig entspannt, 3 = starke Aktivierung)."
        case .vitals:
            return "Deine Werte der letzten Nacht, eingeordnet gegen deinen persönlichen Normalbereich."
        case .vital(let key):
            return key.aboutText
        case .goals:
            return "Fortschritt zu deinen Zielen für Gewicht, Schritte und Kalorien – die Ziele selbst legst du in den Einstellungen fest."
        case .trainingWeek:
            return "Deine Einheiten der laufenden Woche (Montag bis Sonntag) gegen dein Wochenziel."
        case .development:
            return "Wie sich Umfang und Kraft im gewählten Zeitraum gegenüber der gleich langen Vorperiode entwickeln."
        case .exercise:
            return "Wie die Werte einer Übung aus deinen abgehakten Sätzen entstehen."
        case .ayriAge:
            return "Ein geschätztes biologisches Alter: Kalenderalter plus der Einfluss von neun Werten aus Schlaf, Fitness und Herz. Eine Einschätzung zur Motivation – keine medizinische Diagnose."
        case .bedtime:
            return "Wann du ins Bett solltest, damit du deinen Schlafbedarf bis zum Wecker deckst."
        case .departure:
            return "Wann du los musst und was du dabeihaben solltest."
        }
    }

    var sections: [Section] {
        switch self {
        case .dayForm:
            return [
                Section(title: "So wird berechnet", lines: [
                    "Tagesform = Mittelwert aus Erholung und Schlafleistung der letzten Nacht.",
                    "Fehlt einer der beiden Werte, zählt nur der andere.",
                ]),
                Section(title: "Die Überschrift", lines: [
                    "Richtet sich nach der Erholung: ab 67 % „bereit für eine intensive Einheit“, ab 34 % „moderat trainieren“, darunter „Erholung“.",
                    "Erholung, Schlaf, Belastung und Stress haben auf ihren Unterseiten jeweils ein eigenes ⓘ.",
                ]),
            ]
        case .recovery:
            return [
                Section(title: "Drei Bausteine", lines: [
                    "HRV (Gewicht 50 %): heutige HRV gegen deine Basis der letzten bis zu 30 Tage – auf logarithmischer Skala, weil HRV-Ausschläge nach oben größer sind als nach unten.",
                    "Ruhepuls (20 %): niedriger als deine Basis ist besser.",
                    "Schlafleistung der letzten Nacht (30 %).",
                ]),
                Section(title: "Von der Abweichung zur Prozentzahl", lines: [
                    "HRV und Ruhepuls werden in Standardabweichungen von deiner Basis gemessen und über eine S-Kurve auf 0–100 übertragen: ein ganz normaler Tag ergibt 70, +1 Standardabweichung ≈ 86, −1 ≈ 46.",
                    "Fehlt ein Baustein (z. B. weniger als 5 Tage Basis), wird er weggelassen und die übrigen werden neu gewichtet.",
                ]),
                Section(title: "Abzüge bei Infekt-Anzeichen", lines: [
                    "Atemfrequenz mehr als 1,5 /min über deiner Basis: bis −8.",
                    "Hauttemperatur mehr als 0,5 °C von der Basis entfernt: bis −8.",
                    "SpO₂ unter 92 %: bis −10.",
                ]),
                Section(title: "Einordnung", lines: ["Ab 67 % gut erholt, ab 34 % mittel, darunter niedrig."]),
            ]
        case .sleep:
            return [
                Section(title: "Schlafleistung aus vier Teilen", lines: [
                    "Dauer (45 %): Schlafzeit im Verhältnis zu deinem Bedarf.",
                    "Regelmäßigkeit (20 %): Streuung von Einschlaf- und Aufwachzeit über die letzten 4 Nächte – 0 Min. = 100, ab 90 Min. = 0.",
                    "Effizienz (15 %): Schlafzeit ÷ Zeit im Bett.",
                    "Qualität (20 %): REM-Anteil (ideal ≈ 22 %), Tiefschlaf-Anteil (ideal ≈ 17 %) und Wachzeit (−2 Punkte pro Minute), gewichtet 40 : 35 : 25.",
                ]),
                Section(title: "Schlafbedarf", lines: [
                    "Grundbedarf (Standard 8 h)",
                    "+ die Hälfte deiner durchschnittlichen Schlafschuld der letzten 3 Nächte (höchstens 45 Min.)",
                    "+ Belastungszuschlag: bis zu 30 Min. bei Belastung 21.",
                ]),
                Section(title: "Bettzeit", lines: [
                    "Übliche Aufwachzeit (Median der letzten 7 Nächte) minus Schlafbedarf; das Runterfahren beginnt 30 Min. davor.",
                ]),
            ]
        case .strain:
            return [
                Section(title: "So wird berechnet", lines: [
                    "Jede Minute in einer Herzfrequenzzone zählt gewichtet: Zone 1 (50–60 % der max. Herzfrequenz) × 0,5 · Zone 2 × 1 · Zone 3 × 2 · Zone 4 × 3,5 · Zone 5 (ab 90 %) × 5.",
                    "Die Summe wird über eine Sättigungskurve auf 0–21 abgebildet: 21 × (1 − e^(−0,0065 × Summe)). Je höher der Wert, desto mehr Aufwand braucht der nächste Punkt.",
                    "Maximale Herzfrequenz nach Tanaka: 208 − 0,7 × Alter.",
                ]),
                Section(title: "Zielbereich", lines: [
                    "Hängt von deiner Erholung ab: ab 67 % → 12–15, ab 34 % → 8–12, darunter → 0–8.",
                ]),
            ]
        case .stress:
            return [
                Section(title: "So wird berechnet (je Viertelstunde)", lines: [
                    "Median-Puls der Viertelstunde, eingeordnet zwischen deinem „ruhigen“ (10. Perzentil) und „aktivierten“ (90. Perzentil) Puls in Ruhe der letzten 14 Tage.",
                    "Ruhig → 0, aktiviert → 2,3, darüber bis 3.",
                    "Liegt die HRV des Tages unter deiner Basis: bis +0,4, darüber bis −0,3.",
                    "Nicht gewertet werden Viertelstunden mit Workout (inkl. 10 Min. danach) oder mindestens 250 Schritten – Bewegung hebt den Puls aus gutem Grund.",
                ]),
                Section(title: "Stufen", lines: ["unter 0,5 Ruhe · bis 1,5 niedrig · bis 2,3 mittel · ab 2,3 hoch."]),
            ]
        case .vitals, .vital:
            return [
                Section(title: "Persönlicher Normalbereich", lines: [
                    "Mittelwert ± 1 Standardabweichung deiner letzten 30 Nächte (ohne die heutige). Mindestens 5 Werte sind nötig, sonst bleibt der Status leer.",
                ]),
                Section(title: "Farben", lines: [
                    "Grün: im Normalbereich.",
                    "Blau: außerhalb, aber in die gute Richtung (z. B. HRV höher, Ruhepuls niedriger).",
                    "Rot: außerhalb in die ungünstige Richtung. Bei Atemfrequenz und Hauttemperatur gilt jede Abweichung als auffällig.",
                ]),
            ]
        case .goals:
            return [
                Section(title: "So wird berechnet", lines: [
                    "Gewicht: letzter Messwert aus Apple Health; Fortschritt = erreichte Veränderung ÷ gesamte Strecke vom Startgewicht zum Ziel.",
                    "Schritte und Kalorien: heutiger Stand gegen das Tagesziel aus den Einstellungen.",
                    "Grundumsatz (Kalorien-Detail) nach Mifflin-St Jeor: 10 × Gewicht + 6,25 × Größe − 5 × Alter, +5 für Männer bzw. −161 für Frauen.",
                ]),
            ]
        case .trainingWeek:
            return [
                Section(title: "So wird gezählt", lines: [
                    "Eingetragene Einheiten zählen auf das Wochenziel, solange „Zählt zum Wochenziel“ aktiv ist.",
                    "Trainings werden nur noch in der App aufgezeichnet („Training starten“) – mit Live-Puls von deinem Pulsmesser. Früher übernommene Workouts bleiben als „Import“ im Verlauf.",
                    "Rang nach Einheiten der Woche: 0–1 Beta · 2 Twink · 3 Sigma · ab 4 True Alpha Sigma.",
                ]),
            ]
        case .development:
            return [
                Section(title: "Trends", lines: [
                    "Jede Kachel vergleicht den Zeitraum mit der gleich langen Vorperiode davor.",
                    "Kraftzuwachs: durchschnittliche Veränderung des e1RM (erste → letzte Einheit) aller Übungen mit mindestens zwei Einheiten im Zeitraum.",
                ]),
                Section(title: "Fortschritt pro Übung", lines: [
                    "Bestwert: eine Einheit, deren e1RM (ohne Gewicht: Wiederholungen) höher ist als bei allen früheren Einheiten.",
                    "Steigend: Veränderung über die letzten 8 Einheiten positiv. Stagniert: die letzten 3 Einheiten liegen nicht über dem früheren Bestwert und kaum auseinander.",
                ]),
                Section(title: "Einordnung & Zonen", lines: [
                    "Wochenziel erreicht: abgeschlossene Wochen mit mindestens so vielen angerechneten Einheiten wie dein Ziel.",
                    "Herzfrequenzzonen: Zeit in Zonen aus allen Tagen mit Puls im Zeitraum.",
                ]),
            ]
        case .exercise:
            return [
                Section(title: "e1RM (geschätztes Maximalgewicht)", lines: [
                    "Nach Epley: Gewicht × (1 + Wiederholungen ÷ 30) – je Einheit zählt der beste Satz.",
                    "Wiederholungs-Maxima: dieselbe Formel rückwärts, auf 0,5 kg gerundet.",
                ]),
                Section(title: "Nächstes Mal (doppelte Progression)", lines: [
                    "Dein üblicher Bereich: häufigste Wiederholungszahl L bis L + 2.",
                    "Schaffst du in allen Sätzen mit dem Top-Gewicht die Obergrenze, geht es um 2,5 kg (ab 80 kg um 5 kg) hoch – sonst erst die Wiederholungen steigern.",
                ]),
                Section(title: "Prognose", lines: [
                    "Lineare Fortschreibung der letzten 8 Einheiten um 4 Wochen – nur bei steigendem Trend.",
                ]),
            ]
        case .ayriAge:
            return [
                Section(title: "So wird berechnet", lines: [
                    "AyriAge = Kalenderalter + Summe der Effekte von neun Werten. Jeder Effekt folgt einer Kurve gegen typische Werte deiner Altersgruppe und ist auf ±0,6 Jahre begrenzt.",
                    "Schlaf: Dauer, Regelmäßigkeit, erholsamer Anteil (Tief- + REM-Schlaf).",
                    "Fitness: VO₂max gegen den Altersmedian (0,15 Jahre je Punkt), Schritte, Krafttraining pro Woche, Zone-2-Minuten pro Woche.",
                    "Herz: Ruhepuls und HRV gegen die Altersnorm.",
                ]),
                Section(title: "Zeitraum", lines: [
                    "Mittelwerte deiner letzten 6 Monate bis zum letzten Montag – der Wert aktualisiert sich wöchentlich. Für den ersten Wert braucht es mindestens 4 Wochen Daten.",
                ]),
                Section(title: "Alterungstempo", lines: [
                    "Veränderung deines AyriAge pro Kalenderjahr über bis zu 6 Monate (mindestens 8 Wochen Verlauf). 1,0× = im Takt der Zeit, darunter ist besser.",
                ]),
                Section(title: "Dein größter Hebel", lines: [
                    "Der Wert mit dem größten Abstand zwischen aktuellem und bestmöglichem Effekt (mind. 0,05 Jahre).",
                    "Berechnet aus deinen letzten 4 Wochen bis heute und täglich neu – so zeigt er Veränderungen schneller als das AyriAge selbst.",
                ]),
            ]
        case .bedtime:
            return [
                Section(title: "So wird berechnet", lines: [
                    "Wecker: deine übliche Aufwachzeit (Median der letzten 7 Nächte, auf 5 Min. gerundet).",
                    "Schlafbedarf: Grundbedarf + halbe Schlafschuld der letzten 3 Nächte (max. 45 Min.) + Belastungszuschlag (bis 30 Min.).",
                    "Bettzeit = Wecker − Schlafbedarf. Runterfahren und Erinnerung: 30 Min. vor der Bettzeit.",
                ]),
            ]
        case .departure:
            return [
                Section(title: "Abfahrt", lines: [
                    "Deine Standard-Abfahrt aus den Planer-Einstellungen – oder früher, wenn der erste Termin außer Haus minus Wegzeit davor liegt.",
                ]),
                Section(title: "Los-Check", lines: [
                    "„Immer dabei“ plus Dinge, deren Regel heute zutrifft: Training im Kalender, Regen in der Vorhersage, Termin außer Haus, Reise.",
                ]),
            ]
        }
    }
}

/// Ein eigener Wert in der Erklärung ("Deine Werte heute").
struct InfoValue: Identifiable {
    let label: String
    let value: String
    var id: String { label }
}

/// Kleines ⓘ oben rechts – öffnet die Erklärung als Sheet.
struct InfoButton: View {
    let info: MetricInfo
    var values: [InfoValue] = []
    var size: CGFloat = 32
    /// Zusätzlicher Inhalt im Sheet unter "Deine Werte" (z.B. AyriAge: Was-wäre-wenn + Geburtsdatum).
    var extra: AnyView? = nil

    @State private var showing = false

    var body: some View {
        Button { showing = true } label: {
            Image(systemName: "info.circle")
                .font(.system(size: size * 0.5, weight: .semibold))
                .foregroundStyle(AppPalette.textSecondary)
                .frame(width: size, height: size)
                .background(Color.white.opacity(0.05), in: Circle())
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("So entsteht der Wert: \(info.title)")
        .sheet(isPresented: $showing) {
            MetricInfoSheet(info: info, values: values, extra: extra)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
                .preferredColorScheme(.dark)
        }
    }
}

/// Erklärung einer Kennzahl: Kurzbeschreibung, eigene Werte von heute, Rechenweg.
struct MetricInfoSheet: View {
    let info: MetricInfo
    let values: [InfoValue]
    var extra: AnyView? = nil

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                VStack(alignment: .leading, spacing: 8) {
                    PremiumLabel(text: "So entsteht der Wert")
                    Text(info.title)
                        .font(AppPalette.headline(22, .bold))
                        .pulseHeadline(22)
                        .foregroundStyle(AppPalette.textPrimary)
                    Text(info.summary)
                        .font(AppPalette.font(15))
                        .foregroundStyle(AppPalette.textSecondary)
                        .lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if !values.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        PremiumLabel(text: "Deine Werte")
                        VStack(spacing: 0) {
                            ForEach(Array(values.enumerated()), id: \.element.id) { index, value in
                                if index > 0 { Rectangle().fill(Color.white.opacity(0.06)).frame(height: 1) }
                                HStack {
                                    Text(value.label)
                                        .font(AppPalette.font(14))
                                        .foregroundStyle(AppPalette.textSecondary)
                                    Spacer(minLength: 8)
                                    Text(value.value)
                                        .font(AppPalette.font(14.5, .bold))
                                        .foregroundStyle(AppPalette.textPrimary)
                                        .monospacedDigit()
                                        .multilineTextAlignment(.trailing)
                                }
                                .frame(minHeight: 40)
                            }
                        }
                        .padding(.horizontal, 14)
                        .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous).strokeBorder(Color.white.opacity(0.06), lineWidth: 1))
                    }
                }

                if let extra {
                    extra
                }

                ForEach(Array(info.sections.enumerated()), id: \.offset) { _, section in
                    VStack(alignment: .leading, spacing: 10) {
                        PremiumLabel(text: section.title)
                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(Array(section.lines.enumerated()), id: \.offset) { _, line in
                                HStack(alignment: .firstTextBaseline, spacing: 10) {
                                    Circle().fill(AppPalette.textMuted).frame(width: 4, height: 4)
                                    Text(line)
                                        .font(AppPalette.font(14))
                                        .foregroundStyle(AppPalette.textPrimary)
                                        .lineSpacing(3)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                    }
                }
            }
            .padding(24)
            .padding(.top, 8)
        }
        .scrollIndicators(.hidden)
        .background(AppPalette.surface.ignoresSafeArea())
    }
}
