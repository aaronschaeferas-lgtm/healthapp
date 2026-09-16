import SwiftUI
import PhotosUI
import UIKit

/// "Kühlschrank"-Karte: Bestandsliste mit 3-stufigem Status (Voll/Wenig/Leer). Enthält jetzt auch den
/// Kassenzettel-Scan (früher eigene Karte) – ein Foto wird per Claude Vision (`ReceiptScanService`)
/// ausgelesen, die erkannten Positionen lassen sich vor der Freigabe prüfen/bearbeiten/entfernen und
/// landen direkt hier im Kühlschrank. Der API-Schlüssel kommt jetzt aus den zentralen Einstellungen
/// (siehe `DashboardView`), nicht mehr aus einem eigenen Zahnrad auf dieser Karte.
struct FridgeCard: View {
    @ObservedObject var store: BudgetStore
    @ObservedObject var apiKeySettings: APIKeySettingsStore

    @State private var photoItem: PhotosPickerItem?
    @State private var isScanning = false
    @State private var pendingReceipt: [PurchaseItem] = []
    @State private var scanErrorMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Kühlschrank")
                    .font(AppPalette.display(20, weight: .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Spacer()
                PhotosPicker(selection: $photoItem, matching: .images) {
                    Text("📷 Kassenzettel")
                        .font(AppPalette.body(12.5, weight: .semibold))
                        .foregroundStyle(AppPalette.accentBlue)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(AppPalette.ink, lineWidth: AppPalette.borderWidthItem))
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
                                withAnimation(.playful) {
                                    pendingReceipt.removeAll { $0.id == item.id }
                                }
                            } label: {
                                Image(systemName: "xmark")
                                    .font(AppPalette.body(11, weight: .semibold))
                                    .foregroundStyle(AppPalette.textMuted)
                            }
                            .buttonStyle(PlayfulPressStyle())
                        }
                        .transition(.scale(scale: 0.85).combined(with: .opacity))
                    }
                }

                Button {
                    withAnimation(.playful) {
                        store.confirmReceipt(pendingReceipt)
                        pendingReceipt = []
                    }
                } label: {
                    Text("Freigeben · in den Kühlschrank")
                        .font(AppPalette.body(14, weight: .semibold))
                        .foregroundStyle(AppPalette.bgApp)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(AppPalette.fillSuccess, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(PlayfulPressStyle())

                DashedDivider()
                    .padding(.vertical, 2)
            }

            if let scanErrorMessage {
                Text(scanErrorMessage)
                    .font(AppPalette.body(12.5))
                    .foregroundStyle(AppPalette.danger)
            }

            if store.fridge.isEmpty {
                Text("Noch keine Artikel im Kühlschrank erfasst.")
                    .font(AppPalette.body(13))
                    .foregroundStyle(AppPalette.textMuted)
            } else {
                VStack(spacing: 8) {
                    ForEach(store.fridge) { item in
                        FridgeRow(store: store, item: item)
                            .transition(.scale(scale: 0.9).combined(with: .opacity))
                    }
                }
            }
        }
        // Ohne dieses .frame zieht sich die Karte im Leerzustand auf die Breite des Hinweistextes
        // zusammen (die Titel-Zeile allein erzwingt keine volle Breite, anders als z.B. bei
        // ShoppingListsCard, deren Header-HStack per Spacer immer auf volle Breite kommt) und wirkt
        // dadurch schmaler als die übrigen Karten.
        .frame(maxWidth: .infinity, alignment: .leading)
        .playfulCard()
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

private struct FridgeRow: View {
    @ObservedObject var store: BudgetStore
    let item: FridgeItem

    private static let statuses: [FridgeStatus] = [.voll, .wenig, .leer]

    private func color(for status: FridgeStatus) -> Color {
        switch status {
        case .voll: return AppPalette.fillSuccess
        case .wenig: return AppPalette.gold
        case .leer: return AppPalette.accentCoral
        }
    }

    private func label(for status: FridgeStatus) -> String {
        switch status {
        case .voll: return "Voll"
        case .wenig: return "Wenig"
        case .leer: return "Leer"
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Circle()
                    .fill(color(for: item.status))
                    .frame(width: 8, height: 8)
                Text(item.name)
                    .font(AppPalette.body(14))
                    .foregroundStyle(AppPalette.textPrimary)
                Spacer()
                HStack(spacing: 3) {
                    ForEach(Self.statuses, id: \.self) { status in
                        Button {
                            withAnimation(.playful) {
                                store.setFridgeStatus(item, to: status)
                            }
                        } label: {
                            Text(label(for: status))
                                .font(AppPalette.body(10.5, weight: .semibold))
                                .foregroundStyle(item.status == status ? AppPalette.bgApp : AppPalette.textMuted)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 5)
                                .background(item.status == status ? color(for: status) : .clear, in: Capsule())
                        }
                        .buttonStyle(PlayfulPressStyle())
                    }
                }
                .padding(2)
                .background(AppPalette.surface, in: Capsule())
            }

            if item.status == .leer {
                HStack(spacing: 8) {
                    Button {
                        withAnimation(.playful) { store.requeueFridgeItem(item) }
                    } label: {
                        Text("Auf Liste setzen")
                            .font(AppPalette.body(12, weight: .semibold))
                            .foregroundStyle(AppPalette.fillSuccess)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(AppPalette.fillSuccess, lineWidth: 1))
                    }
                    .buttonStyle(PlayfulPressStyle())

                    Button {
                        withAnimation(.playful) { store.deleteFridgeItem(item) }
                    } label: {
                        Text("Löschen")
                            .font(AppPalette.body(12, weight: .semibold))
                            .foregroundStyle(AppPalette.textMuted)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(AppPalette.borderAccent, lineWidth: 1))
                    }
                    .buttonStyle(PlayfulPressStyle())
                }
                .padding(.top, 10)
                .overlay(alignment: .top) {
                    DashedDivider()
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(12)
        .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: AppPalette.radiusItem, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusItem, style: .continuous).stroke(AppPalette.ink, lineWidth: AppPalette.borderWidthItem))
    }
}

#Preview {
    FridgeCard(store: BudgetStore(), apiKeySettings: APIKeySettingsStore())
        .padding()
        .background(AppPalette.bgApp)
}
