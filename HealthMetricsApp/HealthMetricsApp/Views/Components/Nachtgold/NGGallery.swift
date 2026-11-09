import SwiftUI

// Übersicht der Nachtgold-Bausteine aus Phase 1 – nur für die Xcode-Vorschau (Canvas) und zum Prüfen am Gerät.

struct NGGallery: View {
    @State private var tone: NGTone = .gold
    @State private var segment = 0
    @State private var chip = "10 km"
    @State private var reps = 8
    @State private var on = true
    @State private var heat: CGFloat = 0
    @State private var toast: NGToastData?

    var body: some View {
        ZStack {
            NGColor.ground.ignoresSafeArea()
            NGPlasma(tone: tone, speed: 1 + Double(heat) * 1.3, intensity: 1 + Double(heat) * 0.35)

            ScrollView {
                VStack(alignment: .leading, spacing: NGSpace.m) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Freitag, 6. November").ngFont(.meta).foregroundStyle(NGColor.inkSoft)
                            Text("Bausteine").ngFont(.titleLarge).foregroundStyle(NGColor.ink)
                        }
                        Spacer()
                        NGGlassGroup {
                            NGGlassGroupButton("AyriAI", action: {}) { NGAiOrb(size: 28) }
                            NGGlassGroupButton("Profil", action: {}) { NGAvatar(initials: "AS") }
                        }
                    }

                    NGSegmented(options: NGTone.allCases.prefix(4).enumerated().map { (value: $0.offset, label: $0.element.rawValue) },
                                selection: $segment)
                        .onChange(of: segment) { _, new in tone = Array(NGTone.allCases)[new] }

                    HStack {
                        Spacer()
                        NGTabDial(fill: 0.78, tone: .jade, markTone: .jade,
                                  points: [NGDialPoint(at: 0.2, state: .done), NGDialPoint(at: 0.5, state: .today, isKey: true),
                                           NGDialPoint(at: 0.8, state: .upcoming, tone: .copper)],
                                  label: "Erholung", value: "78", sub: "▲ 8 über Ø 7 Tage", subTone: .jade, onPress: {})
                        Spacer()
                    }
                    HStack {
                        Spacer()
                        NGStatusPill(text: "Bereit für Intensität")
                        Spacer()
                    }

                    VStack(alignment: .leading, spacing: NGSpace.s) {
                        NGEyebrow("Belastung", tone: .copper)
                        Text("8,7").ngFont(.metric).foregroundStyle(NGColor.copperLight)
                        NGRangeIndicator(value: 15.8, low: 12.5, high: 15.2, scaleMin: 10, scaleMax: 18, size: .large,
                                         lowLabel: "12,5", highLabel: "15,2", accessibilityText: "Atemfrequenz 15,8, erhöht")
                        NGRangeIndicator(value: 48, low: 46, high: 52, scaleMin: 40, scaleMax: 58, delay: 0.07)
                    }
                    .padding(NGSpace.xl)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .ngMaterial()

                    NGChipRow(options: ["5 km", "10 km", "Halbmarathon", "Marathon"].map { (value: $0, label: $0, icon: nil) },
                              isOn: { $0 == chip }, wrap: true) { chip = $0 }

                    VStack(spacing: NGSpace.s) {
                        NGOptionRow(label: "Wiederholungen", sub: "1–12") {
                            NGStepper(accessibilityName: "Wiederholungen", canDecrement: reps > 1, canIncrement: reps < 12,
                                      compact: true, onStep: { reps += $0 }) {
                                Text("\(reps)").ngFont(.vitalValue).foregroundStyle(NGColor.ink)
                            }
                        }
                        Toggle("Ansagen", isOn: $on).toggleStyle(.ng)
                            .ngFont(.body).foregroundStyle(NGColor.ink)
                    }
                    .padding(NGSpace.xl)
                    .ngMaterial()

                    NGDisclosure("So wird der Erholungswert berechnet") {
                        Text("HRV 50 %, Schlafleistung 30 %, Ruhepuls 20 %.")
                            .ngFont(.body).foregroundStyle(NGColor.inkBody)
                    }

                    NGSlideToConfirm(onProgress: { heat = $0 }) {
                        toast = NGToastData(text: "Training gestartet", actionTitle: "Rückgängig", action: {})
                    }

                    HStack(spacing: NGSpace.l) {
                        NGPlayButton {}
                        NGGlassButton(label: "Hinzufügen", icon: .plus) {}
                        NGHoldButton(label: "Halten zum Beenden") {}
                    }

                    HStack {
                        NGSensorPill(kind: .heartRate, status: .good, value: 128)
                        NGSensorPill(kind: .gps, status: .waiting)
                    }

                    NGFlowLayout(spacing: 14) {
                        ForEach(NGIconName.allCases) { name in
                            NGIcon(name: name, size: 22).foregroundStyle(NGColor.ink)
                        }
                    }
                    .padding(NGSpace.xl)
                    .ngMaterial()
                }
                .padding(.horizontal, NGLayout.margin)
                .padding(.top, 60)
                .padding(.bottom, NGLayout.bottomInset)
            }
        }
        .ngToast($toast)
        .preferredColorScheme(.dark)
    }
}

#Preview("Nachtgold-Bausteine") {
    NGGallery()
}
