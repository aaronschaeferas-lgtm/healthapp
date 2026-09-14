import SwiftUI
import PhotosUI
import UIKit

/// "Kassenzettel"-Karte: Ein ausgewähltes Foto wird per Claude Vision (`ReceiptScanService`, Anthropic
/// Messages API) ausgelesen. Die erkannten Positionen lassen sich vor der Freigabe noch
/// prüfen/bearbeiten/entfernen. `PhotosPicker` statt `UIImagePickerController`/Kamera, da dafür
/// (anders als bei der Kamera) keine zusätzliche Info.plist-Berechtigung nötig ist.
struct ReceiptScanCard: View {
    @ObservedObject var store: BudgetStore
    @ObservedObject var apiKeySettings: APIKeySettingsStore
    @State private var photoItem: PhotosPickerItem?
    @State private var isScanning = false
    @State private var pendingReceipt: [PurchaseItem] = []
    @State private var scanErrorMessage: String?
    @State private var showingSettings = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Kassenzettel")
                    .font(AppPalette.display(20, weight: .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Spacer()
                Button { showingSettings = true } label: {
                    Image(systemName: "gearshape")
                        .font(AppPalette.body(15))
                        .foregroundStyle(AppPalette.textMuted)
                        .padding(6)
                }
                .buttonStyle(.plain)
                PhotosPicker(selection: $photoItem, matching: .images) {
                    Text("📷 Hinzufügen")
                        .font(AppPalette.body(12.5, weight: .semibold))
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
                        .font(AppPalette.body(13))
                        .foregroundStyle(AppPalette.textSecondary)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: AppPalette.radiusItem, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusItem, style: .continuous).stroke(AppPalette.ink, lineWidth: AppPalette.borderWidthItem))
            } else if !pendingReceipt.isEmpty {
                Text("ERKANNTE ARTIKEL — PRÜFEN UND FREIGEBEN")
                    .font(AppPalette.body(11))
                    .tracking(0.3)
                    .foregroundStyle(AppPalette.textMuted)

                VStack(spacing: 8) {
                    ForEach($pendingReceipt) { $item in
                        HStack(spacing: 8) {
                            TextField("Artikel", text: $item.name)
                                .font(AppPalette.body(13))
                                .foregroundStyle(AppPalette.textPrimary)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 8)
                                .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(AppPalette.border, lineWidth: AppPalette.borderWidthThin))

                            TextField("", value: $item.qty, format: .number)
                                .keyboardType(.numberPad)
                                .multilineTextAlignment(.center)
                                .font(AppPalette.body(13))
                                .foregroundStyle(AppPalette.textPrimary)
                                .frame(width: 40)
                                .padding(.vertical, 8)
                                .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(AppPalette.border, lineWidth: AppPalette.borderWidthThin))

                            TextField("", value: $item.price, format: .number.precision(.fractionLength(2)))
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.center)
                                .font(AppPalette.body(13))
                                .foregroundStyle(AppPalette.textPrimary)
                                .frame(width: 56)
                                .padding(.vertical, 8)
                                .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(AppPalette.border, lineWidth: AppPalette.borderWidthThin))

                            Button {
                                pendingReceipt.removeAll { $0.id == item.id }
                            } label: {
                                Image(systemName: "xmark")
                                    .font(AppPalette.body(11, weight: .semibold))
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
                        .font(AppPalette.body(14, weight: .semibold))
                        .foregroundStyle(AppPalette.bgApp)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(AppPalette.fillSuccess, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
            } else {
                Text("Noch kein Kassenzettel hochgeladen.")
                    .font(AppPalette.body(13))
                    .foregroundStyle(AppPalette.textMuted)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            }

            if let scanErrorMessage {
                Text(scanErrorMessage)
                    .font(AppPalette.body(12.5))
                    .foregroundStyle(AppPalette.danger)
            }
        }
        .playfulCard()
        .sheet(isPresented: $showingSettings) {
            APIKeySettingsSheet(settings: apiKeySettings)
        }
        .onChange(of: photoItem) { _, newValue in
            guard let newValue else { return }
            startScan(from: newValue)
        }
    }

    private func startScan(from item: PhotosPickerItem) {
        isScanning = true
        scanErrorMessage = nil
        Task {
            defer { photoItem = nil }
            do {
                guard let data = try await item.loadTransferable(type: Data.self),
                      let uiImage = UIImage(data: data),
                      let jpegData = uiImage.jpegData(compressionQuality: 0.85) else {
                    throw ReceiptScanError.invalidImage
                }
                let items = try await ReceiptScanService.scanReceipt(imageData: jpegData, apiKey: apiKeySettings.apiKey)
                pendingReceipt = items
                isScanning = false
            } catch {
                isScanning = false
                scanErrorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            }
        }
    }
}

#Preview {
    ReceiptScanCard(store: BudgetStore(), apiKeySettings: APIKeySettingsStore())
        .padding()
        .background(AppPalette.bgApp)
}
