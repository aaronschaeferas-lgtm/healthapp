import SwiftUI

/// Lade-Anzeige als kleine Pille oben am Bildschirm (statt Text mitten im Bild). Ablauf:
/// erscheint als kompakter Punkt mit Spinner → klappt zur Pille "Lade Health-Daten…" auf →
/// nach dem Laden kurz "Aktualisiert" mit Haken → klappt wieder zu und verschwindet nach oben.
struct LoadingPill: View {
    let isLoading: Bool
    /// Ist beim Laden ein Fehler aufgetreten, zeigt die Pille statt des Hakens ein Warnsymbol.
    var hasError = false

    private enum Phase { case hidden, loading, done }

    @State private var phase: Phase = .hidden
    @State private var expanded = false
    @State private var sequence = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var spring: Animation {
        reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.42, dampingFraction: 0.78)
    }

    var body: some View {
        ZStack {
            if phase != .hidden {
                pill
                    .transition(
                        .asymmetric(
                            insertion: .scale(scale: 0.4, anchor: .top).combined(with: .opacity),
                            removal: .scale(scale: 0.4, anchor: .top).combined(with: .opacity).combined(with: .offset(y: -12))
                        )
                    )
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(.top, 6)
        .allowsHitTesting(false)
        .onAppear { if isLoading { start() } }
        .onChange(of: isLoading) { _, loading in
            loading ? start() : finish()
        }
        .accessibilityElement(children: .combine)
    }

    private var pill: some View {
        HStack(spacing: 9) {
            icon
                .frame(width: 18, height: 18)
            if expanded {
                Text(phase == .done ? (hasError ? "Nicht alles geladen" : "Aktualisiert") : "Lade Health-Daten…")
                    .font(AppPalette.font(13.5, .semibold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .lineLimit(1)
                    .fixedSize()
                    .contentTransition(.opacity)
                    .transition(.opacity.combined(with: .scale(scale: 0.85, anchor: .leading)))
            }
        }
        .padding(.horizontal, expanded ? 16 : 9)
        .frame(height: 36)
        .background(.ultraThinMaterial, in: Capsule())
        .background(AppPalette.bgApp.opacity(0.75), in: Capsule())
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.1), lineWidth: 1))
        .clipShape(Capsule())
        .shadow(color: .black.opacity(0.35), radius: 14, y: 6)
    }

    @ViewBuilder
    private var icon: some View {
        switch phase {
        case .done:
            Image(systemName: hasError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(hasError ? AppPalette.gold : AppPalette.fillSuccess)
                .transition(.scale(scale: 0.3).combined(with: .opacity))
        default:
            ProgressView()
                .controlSize(.small)
                .tint(AppPalette.textPrimary)
                .transition(.opacity)
        }
    }

    /// Pille erscheinen lassen und kurz danach aufklappen.
    private func start() {
        sequence += 1
        let current = sequence
        if phase == .hidden {
            expanded = false
            withAnimation(spring) { phase = .loading }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
                guard current == sequence, phase == .loading else { return }
                withAnimation(spring) { expanded = true }
            }
        } else {
            withAnimation(spring) {
                phase = .loading
                expanded = true
            }
        }
    }

    /// "Aktualisiert" zeigen, dann zuklappen und ausblenden.
    private func finish() {
        guard phase != .hidden else { return }
        sequence += 1
        let current = sequence
        withAnimation(spring) {
            phase = .done
            expanded = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) {
            guard current == sequence else { return }
            withAnimation(spring) { expanded = false }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                guard current == sequence else { return }
                withAnimation(spring) { phase = .hidden }
            }
        }
    }
}
