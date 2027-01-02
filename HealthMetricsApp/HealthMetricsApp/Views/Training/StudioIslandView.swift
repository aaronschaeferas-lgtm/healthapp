import SwiftUI

/// Teil 18 · "Im Studio angekommen" bei offener App (`2_studio.png`): Die Dynamic Island öffnet sich zu einer
/// großen Karte (Federn) mit pulsierendem Ort-Symbol, Plan des Tages und "Pull starten" / "Andere".
/// Nach oben wischen oder daneben tippen schließt sie.
struct StudioIslandView: View {
    let prompt: LiveTrainingDetection.StudioPrompt
    let onStart: () -> Void
    let onOther: () -> Void
    let onDismiss: () -> Void

    @State private var expanded = false
    @State private var pulse = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let green = AppPalette.fillSuccess

    private var subtitle: String {
        if let name = prompt.templateName {
            return "Laut Wochenplan heute: \(name)" + (prompt.exerciseCount > 0 ? " · \(prompt.exerciseCount) Übungen" : "")
        }
        return "Training aufzeichnen? Puls und Sätze landen direkt im Verlauf."
    }

    var body: some View {
        ZStack(alignment: .top) {
            Color.black.opacity(expanded ? 0.45 : 0)
                .background(.ultraThinMaterial.opacity(expanded ? 1 : 0))
                .ignoresSafeArea()
                .onTapGesture(perform: close)

            island
                .padding(.top, 11)
                .padding(.horizontal, expanded ? 10 : 0)
        }
        .onAppear {
            withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.55, dampingFraction: 0.72)) { expanded = true }
            guard !reduceMotion else { return }
            withAnimation(.easeOut(duration: 1.6).repeatForever(autoreverses: false)) { pulse = true }
        }
        .accessibilityAddTraits(.isModal)
    }

    private var island: some View {
        VStack(alignment: .leading, spacing: 16) {
            if expanded {
                HStack(spacing: 14) {
                    ZStack {
                        Circle()
                            .fill(Self.green.opacity(0.25))
                            .frame(width: 52, height: 52)
                            .scaleEffect(pulse ? 1.45 : 1)
                            .opacity(pulse ? 0 : 0.8)
                        Circle()
                            .fill(Self.green.opacity(0.16))
                            .frame(width: 52, height: 52)
                        Image(systemName: "mappin.and.ellipse")
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(Self.green)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Im \(prompt.placeName.isEmpty ? "Studio" : prompt.placeName) angekommen")
                            .font(AppPalette.font(18, .bold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        Text(subtitle)
                            .font(AppPalette.font(13.5))
                            .foregroundStyle(Color.white.opacity(0.65))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                .transition(.opacity)
                HStack(spacing: 10) {
                    Button(action: onStart) {
                        Label(prompt.templateName.map { "\($0) starten" } ?? "Kraft starten", systemImage: "play.fill")
                            .font(AppPalette.headline(14, .bold))
                            .pulseHeadline(14)
                            .foregroundStyle(AppPalette.onAccent)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .frame(maxWidth: .infinity)
                            .frame(height: 52)
                            .background(Self.green, in: Capsule())
                    }
                    .buttonStyle(PlayfulPressStyle())
                    Button(action: onOther) {
                        Text("Andere")
                            .font(AppPalette.headline(14, .bold))
                            .pulseHeadline(14)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 22)
                            .frame(height: 52)
                            .overlay(Capsule().strokeBorder(Color.white.opacity(0.32), lineWidth: 1))
                            .contentShape(Capsule())
                    }
                    .buttonStyle(PlayfulPressStyle())
                }
                .transition(.opacity)
            }
        }
        .padding(expanded ? 20 : 0)
        .frame(width: expanded ? nil : 126, height: expanded ? nil : 37)
        .frame(maxWidth: expanded ? .infinity : nil)
        .background(Color.black, in: RoundedRectangle(cornerRadius: expanded ? 40 : 19, style: .continuous))
        .gesture(
            DragGesture(minimumDistance: 10)
                .onEnded { value in
                    if value.translation.height < -30 { close() }
                }
        )
    }

    private func close() {
        withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.4, dampingFraction: 0.85)) { expanded = false }
        DispatchQueue.main.asyncAfter(deadline: .now() + (reduceMotion ? 0.2 : 0.35)) { onDismiss() }
    }
}
