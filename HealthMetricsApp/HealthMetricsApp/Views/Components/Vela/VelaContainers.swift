import SwiftUI

// MARK: - Karte

/// Karte (DESIGN.md §3): Radius 22, Padding 16 (kompakt 14), Ebene 1. Mit `action` ist die ganze Karte tippbar
/// (Pressed: Raised + 0,98, 100 ms). Selected: 1,5-pt-Chalk-Rand + Check-Badge. Keine Karten in Karten.
struct VelaCard<Content: View>: View {
    var compact = false
    var selected = false
    var accessibilityHint: String?
    var action: (() -> Void)?
    let content: () -> Content

    init(compact: Bool = false, selected: Bool = false, accessibilityHint: String? = nil, action: (() -> Void)? = nil,
         @ViewBuilder content: @escaping () -> Content) {
        self.compact = compact
        self.selected = selected
        self.accessibilityHint = accessibilityHint
        self.action = action
        self.content = content
    }

    var body: some View {
        if let action {
            Button(action: action) {
                content().frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(VelaCardButtonStyle(compact: compact, selected: selected))
            .accessibilityHint(accessibilityHint ?? "")
        } else {
            content()
                .frame(maxWidth: .infinity, alignment: .leading)
                .modifier(VelaCardChrome(compact: compact, selected: selected, pressed: false))
        }
    }
}

/// Button-Stil für tippbare Karten (auch für eigene Kartenlayouts nutzbar).
struct VelaCardButtonStyle: ButtonStyle {
    var compact = false
    var selected = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .modifier(VelaCardChrome(compact: compact, selected: selected, pressed: configuration.isPressed))
    }
}

/// Fläche, Linie, Auswahl und Pressed-Zustand einer Karte.
struct VelaCardChrome: ViewModifier {
    let compact: Bool
    let selected: Bool
    let pressed: Bool

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous)
        content
            .padding(compact ? 14 : VelaSpace.s4)
            .background(pressed ? VelaColor.bgRaised : VelaColor.bgSurface, in: shape)
            .overlay(shape.strokeBorder(selected ? VelaColor.textPrimary : VelaColor.borderSubtle, lineWidth: selected ? 1.5 : 1))
            .overlay(alignment: .topTrailing) {
                if selected {
                    VelaIcon(name: .check, size: 14)
                        .foregroundStyle(VelaColor.textInverse)
                        .frame(width: 22, height: 22)
                        .background(VelaColor.actionPrimary, in: Circle())
                        .padding(compact ? 12 : 14)
                }
            }
            .contentShape(shape)
            .scaleEffect(pressed ? VelaMotion.pressedScale : 1)
            .animation(.easeOut(duration: VelaMotion.instant), value: pressed)
            .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

// MARK: - Liste

/// Zubehör rechts in einer Listenzeile.
enum VelaListAccessory {
    case none
    /// Navigation: Chevron (nur dann).
    case chevron
    case toggle(Binding<Bool>)
}

/// Listenzeile (DESIGN.md §3): 56 (einzeilig) / 68 (zweizeilig), Wert rechts secondary, Chevron nur bei
/// Navigation. In einer `VelaListGroup` mit eingerückter Trennlinie ab Textbeginn.
struct VelaListRow: View {
    let title: String
    var subtitle: String?
    var icon: VelaIconName?
    var iconColor: Color?
    var value: String?
    var accessory: VelaListAccessory = .none
    var action: (() -> Void)?

    @Environment(\.isEnabled) private var isEnabled

    init(_ title: String, subtitle: String? = nil, icon: VelaIconName? = nil, iconColor: Color? = nil, value: String? = nil,
         accessory: VelaListAccessory = .none, action: (() -> Void)? = nil) {
        self.title = title
        self.subtitle = subtitle
        self.icon = icon
        self.iconColor = iconColor
        self.value = value
        self.accessory = accessory
        self.action = action
    }

    var body: some View {
        if let action {
            Button(action: action) { row }
                .buttonStyle(VelaRowPressStyle())
        } else {
            row
        }
    }

    private var row: some View {
        HStack(spacing: VelaSpace.s3) {
            if let icon {
                VelaIcon(name: icon, size: 20)
                    .foregroundStyle(isEnabled ? (iconColor ?? VelaColor.textSecondary) : VelaColor.textDisabled)
                    .frame(width: 24)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(VelaFont.bodyL)
                    .foregroundStyle(isEnabled ? VelaColor.textPrimary : VelaColor.textDisabled)
                if let subtitle {
                    Text(subtitle)
                        .font(VelaFont.caption)
                        .foregroundStyle(isEnabled ? VelaColor.textSecondary : VelaColor.textDisabled)
                }
            }
            Spacer(minLength: VelaSpace.s2)
            if let value {
                Text(value)
                    .font(VelaFont.bodyM)
                    .monospacedDigit()
                    .foregroundStyle(isEnabled ? VelaColor.textSecondary : VelaColor.textDisabled)
                    .multilineTextAlignment(.trailing)
            }
            switch accessory {
            case .none:
                EmptyView()
            case .chevron:
                VelaIcon(name: .chevronRight, size: 20).foregroundStyle(VelaColor.textTertiary)
            case .toggle(let binding):
                Toggle("", isOn: binding).labelsHidden().toggleStyle(VelaToggleStyle()).fixedSize()
            }
        }
        .padding(.horizontal, VelaSpace.s4)
        .frame(minHeight: subtitle == nil ? 56 : 68)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

private struct VelaRowPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? VelaColor.bgRaised : .clear)
            .animation(.easeOut(duration: VelaMotion.instant), value: configuration.isPressed)
    }
}

/// Gruppiert Zeilen in einer Karte (Ebene 1). Zwischen die Zeilen kommt `VelaListDivider`. Optionaler
/// Abschnittstitel darüber.
struct VelaListGroup<Content: View>: View {
    var title: String?
    var trailing: String?
    var trailingAction: (() -> Void)?
    let content: () -> Content

    init(title: String? = nil, trailing: String? = nil, trailingAction: (() -> Void)? = nil,
         @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.trailing = trailing
        self.trailingAction = trailingAction
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: VelaSpace.s2) {
            if title != nil || trailing != nil {
                VelaSectionTitle(title: title ?? "", trailing: trailing, trailingAction: trailingAction)
            }
            VStack(spacing: 0) { content() }
                .background(VelaColor.bgSurface, in: RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous)
                    .strokeBorder(VelaColor.borderSubtle, lineWidth: 1))
                .clipShape(RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous))
        }
    }
}

/// Eingerückte Haarlinie zwischen zwei Zeilen einer `VelaListGroup` (ab Textbeginn: 16 ohne, 52 mit Icon).
struct VelaListDivider: View {
    var inset: CGFloat = VelaSpace.s4

    var body: some View {
        Rectangle()
            .fill(VelaColor.borderSubtle)
            .frame(height: 1)
            .padding(.leading, inset)
            .accessibilityHidden(true)
    }
}

/// Abschnittstitel über Karten und Listen (body.m secondary), optional mit Textaktion rechts.
struct VelaSectionTitle: View {
    let title: String
    var trailing: String?
    var trailingAction: (() -> Void)?

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(VelaFont.bodyM)
                .foregroundStyle(VelaColor.textSecondary)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: VelaSpace.s2)
            if let trailing {
                if let trailingAction {
                    Button(trailing, action: trailingAction)
                        .font(VelaFont.bodyM)
                        .foregroundStyle(VelaColor.textSecondary)
                        .frame(minHeight: 44)
                } else {
                    Text(trailing).font(VelaFont.bodyM).foregroundStyle(VelaColor.textSecondary)
                }
            }
        }
    }
}

// MARK: - Sheet

extension View {
    /// Vela-Sheet (DESIGN.md §3): Radius 30 oben, Grabber sichtbar, Ebene 3, Detents mittel/groß. Sheets werden nie
    /// gestapelt – aus einem Sheet heraus wird nur ersetzt.
    func velaSheet<SheetContent: View>(isPresented: Binding<Bool>, detents: Set<PresentationDetent> = [.medium, .large],
                                       onDismiss: (() -> Void)? = nil,
                                       @ViewBuilder content: @escaping () -> SheetContent) -> some View {
        sheet(isPresented: isPresented, onDismiss: onDismiss) {
            content().velaSheetStyle(detents: detents)
        }
    }

    /// Wie `velaSheet(isPresented:)`, aber für ein optionales Element (ein Sheet-Zustand für mehrere Inhalte).
    func velaSheet<Item: Identifiable, SheetContent: View>(item: Binding<Item?>, detents: Set<PresentationDetent> = [.medium, .large],
                                                          onDismiss: (() -> Void)? = nil,
                                                          @ViewBuilder content: @escaping (Item) -> SheetContent) -> some View {
        sheet(item: item, onDismiss: onDismiss) { value in
            content(value).velaSheetStyle(detents: detents)
        }
    }

    /// Darstellung eines Sheet-Inhalts im Vela-Stil.
    func velaSheetStyle(detents: Set<PresentationDetent> = [.medium, .large]) -> some View {
        self
            .presentationDetents(detents)
            .presentationDragIndicator(.visible)
            .presentationCornerRadius(VelaRadius.xxl)
            .presentationBackground(VelaColor.bgOverlay)
            .preferredColorScheme(.dark)
    }
}

/// Kopf eines Sheets: Titel (title.m) und Schließen-Knopf.
struct VelaSheetHeader: View {
    let title: String
    var subtitle: String?
    var onClose: (() -> Void)?

    var body: some View {
        HStack(alignment: .top, spacing: VelaSpace.s3) {
            VStack(alignment: .leading, spacing: VelaSpace.s1) {
                Text(title)
                    .font(VelaFont.titleM)
                    .foregroundStyle(VelaColor.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                if let subtitle {
                    Text(subtitle).font(VelaFont.bodyM).foregroundStyle(VelaColor.textSecondary)
                }
            }
            Spacer(minLength: 0)
            if let onClose {
                Button(action: onClose) {
                    VelaIcon(name: .close, size: 16)
                        .foregroundStyle(VelaColor.textSecondary)
                        .frame(width: 30, height: 30)
                        .background(VelaColor.bgPressed, in: Circle())
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Schließen")
            }
        }
        .padding(.top, VelaSpace.s5)
    }
}

// MARK: - Dialog

/// Inhalt eines Bestätigungsdialogs: Folge konkret benennen, sichere Option unten. Kein „Bist du sicher?“.
struct VelaDialogContent {
    let title: String
    let message: String
    let confirmTitle: String
    var isDestructive = true
    var cancelTitle = "Abbrechen"
    let onConfirm: () -> Void
}

extension View {
    /// Vela-Dialog (DESIGN.md §3): 300 breit, Radius 22, Ebene 3, Scrim 50 % in 240 ms.
    func velaDialog(_ dialog: Binding<VelaDialogContent?>) -> some View {
        overlay {
            VelaDialogHost(dialog: dialog)
        }
    }
}

private struct VelaDialogHost: View {
    @Binding var dialog: VelaDialogContent?

    var body: some View {
        ZStack {
            if let content = dialog {
                Color.black.opacity(0.5)
                    .ignoresSafeArea()
                    .onTapGesture { dialog = nil }
                    .transition(.opacity)
                VStack(alignment: .leading, spacing: VelaSpace.s2) {
                    Text(content.title)
                        .font(VelaFont.titleS)
                        .foregroundStyle(VelaColor.textPrimary)
                    Text(content.message)
                        .font(VelaFont.bodyM)
                        .foregroundStyle(VelaColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    VStack(spacing: VelaSpace.s2) {
                        Button(content.confirmTitle) {
                            let confirm = content.onConfirm
                            dialog = nil
                            confirm()
                        }
                        .buttonStyle(VelaButtonStyle(content.isDestructive ? .destructive : .primary, size: .medium, fullWidth: true))
                        Button(content.cancelTitle) { dialog = nil }
                            .buttonStyle(VelaButtonStyle(.tertiary, size: .medium, fullWidth: true))
                    }
                    .padding(.top, VelaSpace.s3)
                }
                .padding(VelaSpace.s5)
                .frame(width: 300)
                .velaSurface(.overlay, radius: VelaRadius.xl)
                .transition(.opacity.combined(with: .scale(scale: 0.96)))
                .accessibilityAddTraits(.isModal)
            }
        }
        .animation(VelaMotion.standard, value: dialog != nil)
    }
}

// MARK: - Toast

/// Kurze Bestätigung (DESIGN.md §3): oben unter der Safe Area, 48 hoch, Radius 16, Ebene 3, 4 s sichtbar, nach oben
/// wegwischen; optional eine Aktion. Fehler, die eine Entscheidung brauchen, gehören inline.
struct VelaToastData: Equatable, Identifiable {
    let id = UUID()
    var icon: VelaIconName = .check
    let message: String
    var isError = false
    var actionTitle: String?
    var action: (() -> Void)?

    static func == (lhs: VelaToastData, rhs: VelaToastData) -> Bool { lhs.id == rhs.id }
}

struct VelaToast: View {
    let data: VelaToastData
    var onAction: (() -> Void)?

    var body: some View {
        HStack(spacing: VelaSpace.s3) {
            VelaIcon(name: data.isError ? .warning : data.icon, size: 18)
                .foregroundStyle(data.isError ? VelaColor.statusCritical : VelaColor.textPrimary)
            Text(data.message)
                .font(VelaFont.bodyM)
                .foregroundStyle(VelaColor.textPrimary)
                .lineLimit(2)
            Spacer(minLength: VelaSpace.s2)
            if let title = data.actionTitle {
                Button(title) { onAction?() }
                    .buttonStyle(VelaButtonStyle(.secondary, size: .small))
            }
        }
        .padding(.leading, VelaSpace.s4)
        .padding(.trailing, data.actionTitle == nil ? VelaSpace.s4 : 6)
        .frame(minHeight: 48)
        .velaSurface(.overlay, radius: 16)
        .accessibilityElement(children: .combine)
    }
}

extension View {
    /// Zeigt `toast` oben an; verschwindet nach 4 s oder beim Wischen nach oben.
    func velaToast(_ toast: Binding<VelaToastData?>) -> some View {
        overlay(alignment: .top) {
            VelaToastHost(toast: toast)
        }
    }
}

private struct VelaToastHost: View {
    @Binding var toast: VelaToastData?
    @State private var drag: CGFloat = 0

    var body: some View {
        ZStack {
            if let data = toast {
                VelaToast(data: data) {
                    let action = data.action
                    toast = nil
                    action?()
                }
                .padding(.horizontal, VelaLayout.margin)
                .padding(.top, VelaSpace.s2)
                .offset(y: min(drag, 0))
                .gesture(
                    DragGesture()
                        .onChanged { drag = $0.translation.height }
                        .onEnded { value in
                            if value.translation.height < -20 { toast = nil }
                            drag = 0
                        }
                )
                .transition(.move(edge: .top).combined(with: .opacity))
                .task(id: data.id) {
                    try? await Task.sleep(nanoseconds: 4_000_000_000)
                    if toast?.id == data.id { toast = nil }
                }
            }
        }
        .animation(VelaMotion.standard, value: toast)
    }
}

#Preview("Inhalt") {
    struct Demo: View {
        @State private var on = true
        @State private var sheet = false
        @State private var dialog: VelaDialogContent?
        @State private var toast: VelaToastData?

        var body: some View {
            ScrollView {
                VStack(alignment: .leading, spacing: VelaSpace.s5) {
                    HStack(spacing: VelaLayout.gutter) {
                        VelaCard(action: {}) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Ruhepuls").font(VelaFont.label).foregroundStyle(VelaColor.textSecondary)
                                VelaValue(value: "48", unit: "bpm")
                            }
                        }
                        VelaCard(selected: true, action: {}) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("10 km laufen").font(VelaFont.titleS).foregroundStyle(VelaColor.textPrimary)
                                Text("Wettkampf oder Bestzeit").font(VelaFont.caption).foregroundStyle(VelaColor.textSecondary)
                            }
                        }
                    }
                    VelaListGroup(title: "Liste") {
                        VelaListRow("Herzfrequenzzonen", icon: .heart, iconColor: VelaColor.accentStrain, value: "Max 191",
                                    accessory: .chevron) {}
                        VelaListDivider(inset: 52)
                        VelaListRow("Ziel-Event", subtitle: "10 km · 22. November · noch 35 Tage", icon: .goal, accessory: .chevron) {}
                        VelaListDivider(inset: 52)
                        VelaListRow("Abend-Karte", icon: .sleep, accessory: .toggle($on))
                        VelaListDivider(inset: 52)
                        VelaListRow("Hauttemperatur", icon: .temp, value: "Sensor fehlt").disabled(true)
                    }
                    Button("Sheet öffnen") { sheet = true }.buttonStyle(VelaButtonStyle(.secondary, fullWidth: true))
                    Button("Dialog") {
                        dialog = VelaDialogContent(title: "Training verwerfen?",
                                                   message: "23 Minuten und 5,62 km werden nicht gespeichert.",
                                                   confirmTitle: "Verwerfen", cancelTitle: "Weiter trainieren", onConfirm: {})
                    }
                    .buttonStyle(VelaButtonStyle(.secondary, fullWidth: true))
                    Button("Toast") {
                        toast = VelaToastData(icon: .share, message: "Upload fehlgeschlagen", isError: true, actionTitle: "Erneut")
                    }
                    .buttonStyle(VelaButtonStyle(.secondary, fullWidth: true))
                }
                .padding(VelaLayout.margin)
            }
            .background(VelaColor.bgBase)
            .velaSheet(isPresented: $sheet, detents: [.medium]) {
                VStack(alignment: .leading, spacing: VelaSpace.s4) {
                    VelaSheetHeader(title: "Tagesziel Belastung", onClose: { sheet = false })
                    Text("AyriAI empfiehlt 12–15 bei hoher Erholung.").font(VelaFont.bodyM).foregroundStyle(VelaColor.textSecondary)
                    Text("12–15").font(VelaFont.displayL).foregroundStyle(VelaColor.textPrimary)
                    Spacer()
                    Button("Übernehmen") { sheet = false }.buttonStyle(VelaButtonStyle(.primary, fullWidth: true))
                }
                .padding(.horizontal, VelaLayout.margin)
                .padding(.bottom, VelaSpace.s4)
            }
            .velaDialog($dialog)
            .velaToast($toast)
        }
    }
    return Demo()
}
