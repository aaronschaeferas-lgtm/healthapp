import SwiftUI

/// Teil 20 · Einstellungen → Training → Ziele: aktive Ziele (öffnen im Tab Training), "Neues Ziel" und das
/// Archiv – erreichte Ziele mit Ergebnis, darunter beendete bzw. knapp verpasste.
struct GoalsSettingsView: View {
    let onOpen: (UUID) -> Void
    let onNew: () -> Void

    @ObservedObject private var goals = GoalStore.shared
    @Environment(\.dismiss) private var dismiss

    private static let peach = AppPalette.accentCoral

    var body: some View {
        let reached = goals.archive.filter { $0.result?.achieved == true }
        let others = goals.archive.filter { $0.result?.achieved != true }
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                HStack {
                    Text("Ziele")
                        .font(AppPalette.font(22, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                    Spacer()
                    Button("Fertig") { dismiss() }
                        .font(AppPalette.font(16, .bold))
                        .foregroundStyle(AppPalette.fillSuccess)
                        .frame(minHeight: 44)
                        .buttonStyle(.plain)
                }
                .padding(.top, 16)

                section("Aktiv") {
                    if goals.active.isEmpty {
                        Text("Kein aktives Ziel – setz dir eins mit Datum, AyriAI plant bis dahin.")
                            .font(AppPalette.font(14))
                            .foregroundStyle(AppPalette.textSecondary)
                            .padding(16)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        ForEach(goals.active) { goal in
                            activeRow(goal)
                        }
                    }
                }

                Button {
                    Feedback.play(.press)
                    onNew()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "flag").font(.system(size: 14, weight: .bold))
                        Text("Neues Ziel").font(AppPalette.font(16, .heavy))
                    }
                    .foregroundStyle(AppPalette.bgApp)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(Self.peach, in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
                }
                .buttonStyle(PlayfulPressStyle())

                if !reached.isEmpty {
                    section("Erreicht") {
                        ForEach(reached) { goal in archivedRow(goal) }
                    }
                }
                if !others.isEmpty {
                    section("Beendet") {
                        ForEach(others) { goal in archivedRow(goal) }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 32)
        }
        .scrollIndicators(.hidden)
        .background(AppPalette.surface.ignoresSafeArea())
        .preferredColorScheme(.dark)
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            PremiumLabel(text: title)
                .padding(.leading, 6)
            VStack(spacing: 0) {
                content()
            }
            .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Color.white.opacity(0.07), lineWidth: 1))
        }
    }

    private func activeRow(_ goal: TrainingGoal) -> some View {
        Button {
            Feedback.play(.press)
            onOpen(goal.id)
        } label: {
            HStack(spacing: 14) {
                icon("flag", Self.peach)
                VStack(alignment: .leading, spacing: 2) {
                    Text(goal.title)
                        .font(AppPalette.font(15, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                        .lineLimit(1)
                    Text("\(goal.eventName) · \(GoalFormat.dayShort(goal.date)) · \(GoalText.countdown(goal.date))")
                        .font(AppPalette.font(12.5))
                        .foregroundStyle(AppPalette.textSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 6)
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(AppPalette.textMuted)
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 60)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func archivedRow(_ goal: TrainingGoal) -> some View {
        let result = goal.result
        let color = result?.achieved == true ? AppPalette.gold : (result != nil ? Color(hex: "#C9CED6") : AppPalette.textMuted)
        return HStack(spacing: 14) {
            icon(result == nil ? "flag.slash" : "trophy.fill", color)
            VStack(alignment: .leading, spacing: 2) {
                Text(goal.title)
                    .font(AppPalette.font(15, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .lineLimit(1)
                Text(archiveSubtitle(goal))
                    .font(AppPalette.font(12.5))
                    .foregroundStyle(AppPalette.textSecondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 6)
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 60)
        .contentShape(Rectangle())
        .contextMenu {
            Button(role: .destructive) {
                withAnimation(.premium(0.4)) { goals.delete(goal.id) }
            } label: {
                Label("Aus dem Archiv löschen", systemImage: "trash")
            }
        }
    }

    /// "So, 6. Dez · 54:31 · Bestzeit" bzw. "So, 6. Dez · ohne Ergebnis".
    private func archiveSubtitle(_ goal: TrainingGoal) -> String {
        var parts = [goal.eventName, GoalFormat.dayShort(goal.result?.date ?? goal.date)]
        if let result = goal.result {
            parts.append(goal.formatted(result.value))
            if result.personalBest { parts.append(goal.kind == .run ? "Bestzeit" : "Bestwert") }
            if !result.achieved { parts.append("knapp verpasst") }
        } else {
            parts.append("ohne Ergebnis")
        }
        return parts.joined(separator: " · ")
    }

    private func icon(_ name: String, _ color: Color) -> some View {
        Image(systemName: name)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(color)
            .frame(width: 36, height: 36)
            .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
    }
}
