import SwiftUI

/// Welche Liste der Planer-Einstellungen ein Eintrag betrifft.
enum PlannerListKind: Hashable {
    case always, rule, evening, supplement
}

/// Geöffneter Editor: bestehender Eintrag (`itemID`) oder neuer (`nil`).
struct PlannerEditorTarget: Identifiable {
    let kind: PlannerListKind
    let itemID: UUID?
    var id: String { "\(kind)-\(itemID?.uuidString ?? "new")" }
}

/// Bearbeitbare Felder eines Listeneintrags.
struct PlannerItemDraft: Equatable {
    var name = ""
    var subtitle = ""
    var icon = "tag"
    var condition: PackCondition = .training
    var morning = true
}

/// Sheet zum Anlegen/Bearbeiten eines Eintrags der Planer-Listen (Packliste, Regeln, Abendroutine,
/// Supplements): Name, optionale Details, Symbol, Bedingung bzw. Zeitpunkt – und Löschen.
struct PlannerItemEditor: View {
    let kind: PlannerListKind
    let isNew: Bool
    let initial: PlannerItemDraft
    var autoHint: String? = nil
    let onSave: (PlannerItemDraft) -> Void
    var onDelete: (() -> Void)? = nil

    @State private var draft = PlannerItemDraft()
    @State private var loaded = false
    @State private var confirmingDelete = false
    @FocusState private var nameFocused: Bool
    @Environment(\.dismiss) private var dismiss

    static let icons = [
        "key", "wallet.pass", "creditcard", "iphone", "headphones", "applewatch",
        "laptopcomputer", "powerplug", "bag", "backpack", "briefcase", "tshirt",
        "waterbottle", "cup.and.saucer", "fork.knife", "pills", "umbrella", "sunglasses",
        "eyeglasses", "book.closed", "airplane", "car", "bicycle", "figure.walk",
        "dumbbell", "alarm", "moon", "bed.double", "drop", "leaf",
        "house", "cart", "gift", "pawprint", "lightbulb", "checkmark.circle", "tag", "star",
    ]

    private var title: String {
        switch kind {
        case .always: return isNew ? "Neuer Gegenstand" : "Gegenstand bearbeiten"
        case .rule: return isNew ? "Neue Regel" : "Regel bearbeiten"
        case .evening: return isNew ? "Neuer Schritt" : "Schritt bearbeiten"
        case .supplement: return isNew ? "Neues Supplement" : "Supplement bearbeiten"
        }
    }

    private var namePlaceholder: String {
        switch kind {
        case .always: return "z. B. Schlüssel"
        case .rule: return "z. B. Sporttasche"
        case .evening: return "z. B. Kleidung rauslegen"
        case .supplement: return "z. B. Vitamin D"
        }
    }

    private var canSave: Bool { !draft.name.trimmed.isEmpty }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button("Abbrechen") { dismiss() }
                    .font(VelaFont.bodyM)
                    .foregroundStyle(VelaColor.textSecondary)
                    .frame(minHeight: 44)
                Spacer()
                Text(title)
                    .font(VelaFont.bodyM)
                    .foregroundStyle(VelaColor.textPrimary)
                Spacer()
                Button(isNew ? "Hinzufügen" : "Sichern") { onSave(draft) }
                    .font(VelaFont.bodyM)
                    .foregroundStyle(canSave ? VelaColor.actionPrimary : VelaColor.textTertiary)
                    .disabled(!canSave)
                    .frame(minHeight: 44)
            }
            .padding(.horizontal, 20)
            .padding(.top, 14)

            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    preview

                    field(title: "Name") {
                        TextField(namePlaceholder, text: $draft.name)
                            .focused($nameFocused)
                            .submitLabel(.done)
                            .onSubmit { if canSave { onSave(draft) } }
                    }

                    if kind == .always || kind == .rule {
                        field(title: "Details (optional)") {
                            TextField("z. B. Schuhe, Handtuch, Shirt", text: $draft.subtitle)
                        }
                    }

                    if kind == .rule { conditionPicker }

                    if kind == .supplement {
                        VStack(alignment: .leading, spacing: 8) {
                            PremiumLabel(text: "Zeitpunkt")
                            PillSegmented(
                                options: [
                                    PillSegmented<Bool>.Option(value: true, label: "Morgens", icon: "sun.max"),
                                    PillSegmented<Bool>.Option(value: false, label: "Abends", icon: "moon"),
                                ],
                                selection: $draft.morning
                            )
                        }
                    }

                    if let autoHint {
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: "sparkles")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(VelaColor.accentRecovery)
                            Text(autoHint)
                                .font(VelaFont.labelRegular)
                                .foregroundStyle(VelaColor.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .subTile(padding: 14)
                    }

                    if kind != .supplement { iconGrid }

                    if onDelete != nil {
                        Button { confirmingDelete = true } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "trash").font(.subheadline.weight(.semibold))
                                Text("Eintrag löschen").font(VelaFont.bodyM)
                            }
                            .foregroundStyle(VelaColor.statusCritical)
                            .frame(maxWidth: .infinity)
                            .frame(height: 52)
                            .background(VelaColor.statusCritical.opacity(0.1), in: RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous))
                        }
                        .buttonStyle(VelaPlainPressStyle())
                    }
                }
                .padding(20)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
        }
        .background(VelaColor.bgSurface.ignoresSafeArea())
        .confirmationDialog("„\(draft.name.trimmed)“ löschen?", isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button("Löschen", role: .destructive) { onDelete?() }
            Button("Abbrechen", role: .cancel) {}
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            draft = initial
            if isNew { nameFocused = true }
        }
    }

    /// Vorschau, wie der Eintrag im Planer aussieht.
    private var preview: some View {
        HStack(spacing: 14) {
            Image(systemName: kind == .supplement ? "pills" : draft.icon)
                .font(.body.weight(.medium))
                .foregroundStyle(VelaColor.textPrimary)
                .frame(width: 44, height: 44)
                .background(VelaColor.bgOverlay, in: RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(draft.name.trimmed.isEmpty ? namePlaceholder : draft.name)
                    .font(VelaFont.bodyM)
                    .foregroundStyle(draft.name.trimmed.isEmpty ? VelaColor.textTertiary : VelaColor.textPrimary)
                    .lineLimit(1)
                if let subtitle = previewSubtitle {
                    Text(subtitle)
                        .font(VelaFont.labelRegular)
                        .foregroundStyle(VelaColor.textSecondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
        }
        .subTile(padding: 14)
        .animation(.premium(0.25), value: draft)
    }

    private var previewSubtitle: String? {
        switch kind {
        case .always: return draft.subtitle.trimmed.isEmpty ? "immer dabei" : draft.subtitle.trimmed
        case .rule: return draft.subtitle.trimmed.isEmpty ? draft.condition.label : "\(draft.subtitle.trimmed) · \(draft.condition.shortLabel)"
        case .evening: return "Abendroutine"
        case .supplement: return draft.morning ? "morgens" : "abends"
        }
    }

    private func field<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            PremiumLabel(text: title)
            content()
                .font(VelaFont.bodyM)
                .foregroundStyle(VelaColor.textPrimary)
                .padding(.horizontal, 16)
                .frame(height: 50)
                .background(VelaColor.bgOverlay, in: RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous).strokeBorder(VelaColor.borderDefault, lineWidth: 1))
        }
    }

    private var conditionPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            PremiumLabel(text: "Automatisch einpacken")
            GroupList {
                ForEach(Array(PackCondition.allCases.enumerated()), id: \.element) { index, condition in
                    if index > 0 { GroupDivider(inset: 16) }
                    Button {
                        let previousDefault = RoutinesScreen.ruleIcon(draft.condition)
                        withAnimation(.premium(0.25)) {
                            // Symbol mitziehen, solange noch das Standardsymbol der alten Bedingung gesetzt ist.
                            if draft.icon == previousDefault { draft.icon = RoutinesScreen.ruleIcon(condition) }
                            draft.condition = condition
                        }
                    } label: {
                        HStack {
                            Text(String(condition.label.prefix(1).uppercased() + condition.label.dropFirst()))
                                .font(VelaFont.bodyM)
                                .foregroundStyle(VelaColor.textPrimary)
                            Spacer()
                            if draft.condition == condition {
                                Image(systemName: "checkmark")
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(VelaColor.actionPrimary)
                            }
                        }
                        .padding(.horizontal, 16)
                        .frame(minHeight: 50)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var iconGrid: some View {
        VStack(alignment: .leading, spacing: 8) {
            PremiumLabel(text: "Symbol")
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 6), spacing: 8) {
                ForEach(Self.icons, id: \.self) { icon in
                    let selected = draft.icon == icon
                    Button {
                        withAnimation(.premium(0.2)) { draft.icon = icon }
                    } label: {
                        Image(systemName: icon)
                            .font(.body.weight(.medium))
                            .foregroundStyle(selected ? VelaColor.actionPrimary : VelaColor.textSecondary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .background(selected ? VelaColor.actionPrimary.opacity(0.14) : VelaColor.bgRaised, in: RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous).strokeBorder(selected ? VelaColor.actionPrimary.opacity(0.5) : VelaColor.bgOverlay, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(icon)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
        }
    }
}
