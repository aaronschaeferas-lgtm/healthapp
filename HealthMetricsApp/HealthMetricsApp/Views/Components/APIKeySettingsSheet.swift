import SwiftUI

/// Zentrales Einstellungs-Sheet für den Anthropic-API-Schlüssel – wird sowohl vom Kassenzettel-Scan
/// (Claude Vision, `ReceiptScanService`) als auch vom Fitness-Briefing (`FitnessBriefingService`)
/// genutzt, daher hier oben im Dashboard-Header statt je Karte. Persistiert im Schlüsselbund über
/// `APIKeySettingsStore`.
struct APIKeySettingsSheet: View {
    @ObservedObject var settings: APIKeySettingsStore
    @Environment(\.dismiss) private var dismiss
    @State private var draft: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("KI-Einstellungen")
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

            Spacer(minLength: 0)
        }
        .padding(24)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(AppPalette.bgApp.ignoresSafeArea())
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
        .onAppear { draft = settings.apiKey }
    }
}

#Preview {
    APIKeySettingsSheet(settings: APIKeySettingsStore())
}
