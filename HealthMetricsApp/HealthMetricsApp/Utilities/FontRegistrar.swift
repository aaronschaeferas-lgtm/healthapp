import CoreText
import Foundation

/// Registriert die eingebetteten Schriftarten (Bricolage Grotesque, Inter) programmatisch statt sich
/// allein auf `UIAppFonts` in der Info.plist zu verlassen. `UIAppFonts` registriert asynchronen/zu spät
/// relativ zum allerersten SwiftUI-Layout-Durchlauf – das führte zu "Geister"-Doppel-Text (Layout wird
/// zuerst mit der Systemschrift, dann erneut mit der gerade nachgeladenen Custom-Schrift berechnet, und
/// unter den vielen `withAnimation`-Übergängen in dieser App blieb der alte Textrahmen sichtbar stehen).
/// `CTFontManagerRegisterFontsForURL` registriert dagegen synchron, bevor die erste View überhaupt baut.
enum FontRegistrar {
    private static let fontFileNames = [
        "BricolageGrotesque-Medium", "BricolageGrotesque-SemiBold",
        "BricolageGrotesque-Bold", "BricolageGrotesque-ExtraBold",
        "Inter-Regular", "Inter-Medium", "Inter-SemiBold", "Inter-Bold",
    ]

    /// Muss vor dem ersten SwiftUI-Layout laufen, also im `init()` von `HealthMetricsAppApp`
    /// (bzw. am Start von `HealthWidgetsBundle` in der Extension), nicht in `.onAppear`.
    static func registerBundledFonts() {
        for name in fontFileNames {
            guard let url = Bundle.main.url(forResource: name, withExtension: "ttf") else { continue }
            var error: Unmanaged<CFError>?
            // .process statt .persistent: nur für die Laufzeit dieses Prozesses registriert, kein
            // Duplikat-Fehler bei mehrfachem App-Start und kein Leck in einen systemweiten Cache.
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, &error)
            // Ein bereits registrierter Font (z.B. durch UIAppFonts) liefert hier einen harmlosen
            // "already registered"-Fehler – bewusst ignoriert statt eine Warnung zu loggen.
        }
    }
}
