import SwiftUI
import PhotosUI

/// "Kassenzettel"-Karte: Ein ausgewähltes Foto löst eine SIMULIERTE Erkennung aus (`BudgetStore.simulatedScan`)
/// – es gibt keine echte Texterkennung, das Foto selbst dient nur als Auslöser, analog zum Mockup. Die
/// "erkannten" Positionen lassen sich vor der Freigabe noch prüfen/bearbeiten/entfernen. `PhotosPicker`
/// statt `UIImagePickerController`/Kamera, da dafür (anders als bei der Kamera) keine zusätzliche
/// Info.plist-Berechtigung nötig ist.
struct ReceiptScanCard: View {
    @ObservedObject var store: BudgetStore
    @State private var photoItem: PhotosPickerItem?
    @State private var isScanning = false
    @State private var pendingReceipt: [PurchaseItem] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Kassenzettel")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Spacer()
                PhotosPicker(selection: $photoItem, matching: .images) {
                    Text("📷 Hinzufügen")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(AppPalette.accentBlue)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }

            if isScanning {
                HStack(spacing: 10) {
                    ProgressView()
                        .tint(AppPalette.accentBlue)
                    Text("Kassenzettel wird gescannt…")
                        .font(.system(size: 13))
                        .foregroundStyle(AppPalette.textSecondary)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: AppPalette.radiusItem, style: .continuous))
            } else if !pendingReceipt.isEmpty {
                Text("ERKANNTE ARTIKEL — PRÜFEN UND FREIGEBEN")
                    .font(.system(size: 11))
                    .tracking(0.3)
                    .foregroundStyle(AppPalette.textMuted)

                VStack(spacing: 8) {
                    ForEach($pendingReceipt) { $item in
                        HStack(spacing: 8) {
                            TextField("Artikel", text: $item.name)
                                .font(.system(size: 13))
                                .foregroundStyle(AppPalette.textPrimary)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 8)
                                .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                            TextField("", value: $item.qty, format: .number)
                                .keyboardType(.numberPad)
                                .multilineTextAlignment(.center)
                                .font(.system(size: 13))
                                .foregroundStyle(AppPalette.textPrimary)
                                .frame(width: 40)
                                .padding(.vertical, 8)
                                .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                            TextField("", value: $item.price, format: .number.precision(.fractionLength(2)))
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.center)
                                .font(.system(size: 13))
                                .foregroundStyle(AppPalette.textPrimary)
                                .frame(width: 56)
                                .padding(.vertical, 8)
                                .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                            Button {
                                pendingReceipt.removeAll { $0.id == item.id }
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(AppPalette.textMuted)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                Button {
                    store.confirmReceipt(pendingReceipt)
                    pendingReceipt = []
                } label: {
                    Text("Freigeben · in den Kühlschrank")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(AppPalette.bgApp)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(AppPalette.fillSuccess, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
            } else {
                Text("Noch kein Kassenzettel hochgeladen.")
                    .font(.system(size: 13))
                    .foregroundStyle(AppPalette.textMuted)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            }
        }
        .padding(24)
        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
        .onChange(of: photoItem) { _, newValue in
            guard newValue != nil else { return }
            startScan()
        }
    }

    private func startScan() {
        isScanning = true
        Task {
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            pendingReceipt = store.simulatedScan()
            isScanning = false
            photoItem = nil
        }
    }
}

#Preview {
    ReceiptScanCard(store: BudgetStore())
        .padding()
        .background(AppPalette.bgApp)
}
