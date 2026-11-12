import SwiftUI

/// Zeitleiste 0–24 Uhr: Essensfenster in Chalk (über Mitternacht in zwei Teilen), Rest leer, jetzt als Tide-Strich.
private struct FastingDayLine: View {
    let startMinutes: Int
    let eatHours: Int
    let now: Date

    var body: some View {
        let start = Double(startMinutes) / 1440
        let length = Double(eatHours * 60) / 1440
        let components = Calendar.current.dateComponents([.hour, .minute], from: now)
        let current = Double((components.hour ?? 0) * 60 + (components.minute ?? 0)) / 1440
        VStack(spacing: VelaSpace.s1) {
            GeometryReader { proxy in
                let width = proxy.size.width
                ZStack(alignment: .leading) {
                    Capsule().fill(NGColor.fillStrong).frame(height: 6)
                    Capsule()
                        .fill(NGColor.ink)
                        .frame(width: width * CGFloat(min(length, 1 - start)), height: 6)
                        .offset(x: width * CGFloat(start))
                    if start + length > 1 {
                        Capsule()
                            .fill(NGColor.ink)
                            .frame(width: width * CGFloat(start + length - 1), height: 6)
                    }
                    Rectangle()
                        .fill(NGColor.jade)
                        .frame(width: 2, height: 16)
                        .offset(x: width * CGFloat(current) - 1)
                }
                .frame(height: 16)
            }
            .frame(height: 16)
            HStack {
                Text("0 Uhr")
                Spacer()
                Text("12")
                Spacer()
                Text("24")
            }
            .font(VelaFont.micro)
            .foregroundStyle(NGColor.inkMuted)
        }
        .accessibilityHidden(true)
    }
}

/// Intervallfasten einrichten bzw. anpassen.
struct FastingSetupView: View {
    @ObservedObject var fasting: FastingStore
    let onClose: () -> Void

    @State private var fastHours = 16
    @State private var windowStart = Date()
    @State private var remind = true
    @State private var loaded = false

    private var eatHours: Int { 24 - fastHours }

    var body: some View {
        ZStack {
            NGColor.ground.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack {
                        Button("Abbrechen", action: onClose)
                            .font(VelaFont.bodyM)
                            .foregroundStyle(NGColor.inkSoft)
                        Spacer()
                        Text("Intervallfasten")
                            .font(VelaFont.titleS)
                            .foregroundStyle(NGColor.ink)
                        Spacer()
                        Button(fasting.settings.enabled ? "Sichern" : "Starten", action: save)
                            .font(VelaFont.bodyM)
                            .foregroundStyle(NutritionPalette.accent)
                    }
                    .frame(minHeight: 44)
                    .padding(.top, 12)

                    PremiumLabel(text: "Plan")
                    HStack(spacing: 8) {
                        planChip(16, title: "16:8", subtitle: "Klassiker")
                        planChip(18, title: "18:6", subtitle: "fortgeschritten")
                        planChip(nil, title: "Eigener", subtitle: "\(fastHours):\(eatHours)")
                    }
                    if ![16, 18].contains(fastHours) {
                        Stepper("Fasten: \(fastHours) Stunden", value: $fastHours, in: 12...22)
                            .font(VelaFont.bodyM)
                            .foregroundStyle(NGColor.ink)
                            .padding(14)
                            .background(NGColor.fillSoft, in: RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous))
                    }

                    PremiumLabel(text: "Essensfenster").padding(.top, 4)
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Beginnt um")
                                .font(VelaFont.bodyM)
                                .foregroundStyle(NGColor.ink)
                            Text("endet nach \(eatHours) h um \(PremiumFormat.time(windowStart.addingTimeInterval(Double(eatHours) * 3600)))")
                                .font(VelaFont.labelRegular)
                                .foregroundStyle(NGColor.inkSoft)
                        }
                        Spacer()
                        DatePicker("", selection: $windowStart, displayedComponents: .hourAndMinute)
                            .labelsHidden()
                            .tint(NutritionPalette.accent)
                    }
                    .padding(14)
                    .background(NGColor.fillSoft, in: RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous))

                    Toggle(isOn: $remind) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Erinnerung")
                                .font(VelaFont.bodyM)
                                .foregroundStyle(NGColor.ink)
                            Text("Zum Ende des Essensfensters")
                                .font(VelaFont.labelRegular)
                                .foregroundStyle(NGColor.inkSoft)
                        }
                    }
                    .tint(NutritionPalette.accent)
                    .padding(14)
                    .background(NGColor.fillSoft, in: RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous))

                    Text("Intervallfasten ist kein Muss – es hilft manchen, das Essen zu strukturieren. Bei Diabetes, in der Schwangerschaft oder mit Essstörungen bitte vorher ärztlich abklären.")
                        .font(VelaFont.labelRegular)
                        .foregroundStyle(NGColor.inkMuted)
                        .fixedSize(horizontal: false, vertical: true)

                    if fasting.settings.enabled {
                        Button {
                            fasting.settings.enabled = false
                            fasting.settings.fastStart = nil
                            onClose()
                        } label: {
                            Text("Intervallfasten ausschalten")
                                .font(VelaFont.bodyM)
                                .foregroundStyle(NGColor.alertLight)
                                .frame(maxWidth: .infinity, minHeight: 48)
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 30)
            }
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            let settings = fasting.settings
            fastHours = settings.fastHours
            remind = settings.remind
            windowStart = Calendar.current.startOfDay(for: Date()).addingTimeInterval(Double(settings.windowStartMinutes) * 60)
        }
    }

    private func planChip(_ hours: Int?, title: String, subtitle: String) -> some View {
        let selected = hours.map { $0 == fastHours } ?? ![16, 18].contains(fastHours)
        return Button {
            withAnimation(.premium(0.3)) { fastHours = hours ?? 14 }
            Feedback.play(.select)
        } label: {
            VStack(spacing: 2) {
                Text(title)
                    .font(VelaFont.titleS)
                    .foregroundStyle(selected ? NGColor.gold : NGColor.ink)
                Text(subtitle)
                    .font(VelaFont.caption)
                    .foregroundStyle(NGColor.inkSoft)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 64)
            .background(selected ? NGColor.gold.opacity(0.1) : NGColor.fillSoft, in: RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous)
                .strokeBorder(selected ? NGColor.gold.opacity(0.5) : NGColor.fill, lineWidth: 1))
        }
        .buttonStyle(.ngCard)
    }

    private func save() {
        let components = Calendar.current.dateComponents([.hour, .minute], from: windowStart)
        var settings = fasting.settings
        settings.enabled = true
        settings.fastHours = fastHours
        settings.windowStartMinutes = (components.hour ?? 12) * 60 + (components.minute ?? 0)
        settings.remind = remind
        fasting.settings = settings
        Feedback.play(.success)
        onClose()
    }
}
