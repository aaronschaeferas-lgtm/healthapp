import SwiftUI

/// Zentrales Einstellungs-Sheet: oben das App-Design (siehe `ThemeStore`/`AppTheme`), darunter der
/// Anthropic-API-Schlüssel für Kassenzettel-Scan (Claude Vision, `ReceiptScanService`) und
/// Fitness-Briefing (`FitnessBriefingService`) – daher hier oben im Dashboard-Header statt je Karte.
/// Der Schlüssel wird im Schlüsselbund gespeichert (`APIKeySettingsStore`), das Design in UserDefaults.
struct APIKeySettingsSheet: View {
    @ObservedObject var settings: APIKeySettingsStore
    @ObservedObject var themeStore: ThemeStore
    @Environment(\.dismiss) private var dismiss
    @State private var draft: String = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                HStack {
                    Text("Einstellungen")
                        .font(AppPalette.display(18, weight: .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                    Spacer()
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                            .font(AppPalette.display(15, weight: .semibold))
                            .foregroundStyle(AppPalette.textMuted)
                    }
                    .buttonStyle(PlayfulPressStyle())
                }

                designSection

                DashedDivider()

                aiSection
            }
            .padding(24)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .background(AppPalette.bgApp.ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .onAppear { draft = settings.apiKey }
    }

    private var designSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("DESIGN")
                .font(AppPalette.body(11, weight: .semibold))
                .tracking(0.3)
                .foregroundStyle(AppPalette.textMuted)

            VStack(spacing: 8) {
                ForEach(AppTheme.allCases) { theme in
                    Button {
                        guard themeStore.current != theme else { return }
                        withAnimation(.easeInOut(duration: 0.5)) {
                            themeStore.current = theme
                        }
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: theme.icon)
                                .font(AppPalette.body(15, weight: .semibold))
                                .foregroundStyle(themeStore.current == theme ? AppPalette.fillSuccess : AppPalette.textMuted)
                                .frame(width: 26)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(theme.label)
                                    .font(AppPalette.body(14, weight: .semibold))
                                    .foregroundStyle(AppPalette.textPrimary)
                                Text(theme.subtitle)
                                    .font(AppPalette.body(11.5))
                                    .foregroundStyle(AppPalette.textMuted)
                            }
                            Spacer()
                            if themeStore.current == theme {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(AppPalette.body(17))
                                    .foregroundStyle(AppPalette.fillSuccess)
                                    .transition(.playfulPop)
                            }
                        }
                        .padding(12)
                        .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: AppPalette.radiusItem, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: AppPalette.radiusItem, style: .continuous)
                                .stroke(
                                    themeStore.current == theme ? AppPalette.fillSuccess : AppPalette.ink,
                                    lineWidth: themeStore.current == theme ? AppPalette.borderWidthItem : AppPalette.borderWidthThin
                                )
                        )
                    }
                    .buttonStyle(PlayfulPressStyle())
                }
            }
        }
    }

    private var aiSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("KI")
                .font(AppPalette.body(11, weight: .semibold))
                .tracking(0.3)
                .foregroundStyle(AppPalette.textMuted)

            Text("Für den Kassenzettel-Scan im Kühlschrank und das Fitness-Briefing wird ein Anthropic-API-Schlüssel benötigt (console.anthropic.com). Er wird ausschließlich lokal im Schlüsselbund dieses Geräts gespeichert.")
                .font(AppPalette.body(12.5))
                .foregroundStyle(AppPalette.textSecondary)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)

            SecureField("sk-ant-…", text: $draft)
                .font(AppPalette.body(14))
                .foregroundStyle(AppPalette.textPrimary)
                .padding(.horizontal, 12)
                .padding(.vertical, 11)
                .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()

            Button {
                settings.apiKey = draft.trimmingCharacters(in: .whitespacesAndNewlines)
                dismiss()
            } label: {
                Text("Speichern")
                    .font(AppPalette.body(14, weight: .semibold))
                    .foregroundStyle(AppPalette.bgApp)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(AppPalette.fillSuccess, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(PlayfulPressStyle())
        }
    }
}

#Preview {
    APIKeySettingsSheet(settings: APIKeySettingsStore(), themeStore: ThemeStore())
}
