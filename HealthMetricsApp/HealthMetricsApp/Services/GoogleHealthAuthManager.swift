import AuthenticationServices
import CryptoKit
import Foundation
import UIKit

/// OAuth-2.0-Login gegen Google (PKCE-Ablauf, ohne Client-Secret, da der Google-Client vom Typ "iOS"
/// ist) über `ASWebAuthenticationSession` – die Systembrowser-Variante, die Apple für diesen Zweck
/// vorsieht (kein eingebettetes WKWebView, damit bestehende Google-Logins/Passkeys im System-Browser
/// mitgenutzt werden können). Tokens werden über `KeychainStore` gespeichert (gleiches Muster wie der
/// Anthropic-API-Schlüssel), nicht in UserDefaults.
@MainActor
final class GoogleHealthAuthManager: NSObject, ObservableObject {
    @Published private(set) var isConnected: Bool
    @Published var errorMessage: String?

    private static let accessTokenKey = "google_health_access_token"
    private static let refreshTokenKey = "google_health_refresh_token"
    private static let expiryKey = "google_health_token_expiry"

    /// Während eines laufenden Logins gehalten, damit der Callback-Handler des `ASWebAuthenticationSession`
    /// (siehe `startLogin`) den passenden PKCE-`code_verifier` für den Token-Tausch wiederfindet.
    private var pendingCodeVerifier: String?
    private var authSession: ASWebAuthenticationSession?

    override init() {
        isConnected = KeychainStore.get(forKey: Self.refreshTokenKey) != nil
        super.init()
    }

    // MARK: - Login

    func startLogin() {
        errorMessage = nil
        let verifier = Self.makeCodeVerifier()
        pendingCodeVerifier = verifier
        let challenge = Self.codeChallenge(forVerifier: verifier)

        var components = URLComponents(string: GoogleHealthConfig.authorizationEndpoint)!
        components.queryItems = [
            URLQueryItem(name: "client_id", value: GoogleHealthConfig.clientID),
            URLQueryItem(name: "redirect_uri", value: GoogleHealthConfig.redirectURI),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "access_type", value: "offline"),
            URLQueryItem(name: "prompt", value: "consent"),
            URLQueryItem(name: "scope", value: GoogleHealthConfig.scopes.joined(separator: " ")),
            URLQueryItem(name: "code_challenge", value: challenge),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
        ]
        guard let authURL = components.url else {
            errorMessage = "Ungültige Autorisierungs-URL."
            return
        }

        // Nur das Schema (ohne "://") wird hier erwartet.
        let callbackScheme = GoogleHealthConfig.urlScheme

        let session = ASWebAuthenticationSession(url: authURL, callbackURLScheme: callbackScheme) { [weak self] callbackURL, error in
            Task { @MainActor in
                self?.handleCallback(callbackURL: callbackURL, error: error)
            }
        }
        session.presentationContextProvider = self
        session.prefersEphemeralWebBrowserSession = false
        authSession = session
        session.start()
    }

    func disconnect() {
        KeychainStore.delete(forKey: Self.accessTokenKey)
        KeychainStore.delete(forKey: Self.refreshTokenKey)
        KeychainStore.delete(forKey: Self.expiryKey)
        isConnected = false
    }

    private func handleCallback(callbackURL: URL?, error: Error?) {
        if let error {
            // Der Nutzer hat den Login-Dialog abgebrochen – kein echter Fehler, den wir anzeigen müssen.
            if (error as? ASWebAuthenticationSessionError)?.code == .canceledLogin { return }
            errorMessage = "Anmeldung fehlgeschlagen: \(error.localizedDescription)"
            return
        }
        guard let callbackURL,
              let components = URLComponents(url: callbackURL, resolvingAgainstBaseURL: true),
              let code = components.queryItems?.first(where: { $0.name == "code" })?.value else {
            errorMessage = "Kein Autorisierungscode erhalten."
            return
        }
        guard let verifier = pendingCodeVerifier else {
            errorMessage = "Interner Fehler beim Login (fehlender PKCE-Verifier)."
            return
        }
        pendingCodeVerifier = nil

        Task {
            do {
                try await exchangeCodeForTokens(code: code, verifier: verifier)
                await MainActor.run { self.isConnected = true }
            } catch {
                await MainActor.run {
                    self.errorMessage = "Token-Austausch fehlgeschlagen: \(error.localizedDescription)"
                }
            }
        }
    }

    // MARK: - Token exchange / refresh

    private func exchangeCodeForTokens(code: String, verifier: String) async throws {
        let body = [
            "code": code,
            "client_id": GoogleHealthConfig.clientID,
            "redirect_uri": GoogleHealthConfig.redirectURI,
            "grant_type": "authorization_code",
            "code_verifier": verifier,
        ]
        let json = try await postForm(body)
        try storeTokenResponse(json, fallbackRefreshToken: nil)
    }

    /// Liefert ein gültiges Access-Token, erneuert es bei Bedarf über das Refresh-Token. Wird von
    /// `GoogleHealthService` vor jedem API-Aufruf aufgerufen.
    func validAccessToken() async throws -> String {
        if let expiry = Self.storedExpiry(), expiry > Date().addingTimeInterval(60),
           let token = KeychainStore.get(forKey: Self.accessTokenKey) {
            return token
        }
        guard let refreshToken = KeychainStore.get(forKey: Self.refreshTokenKey) else {
            throw GoogleHealthError.notConnected
        }
        let body = [
            "refresh_token": refreshToken,
            "client_id": GoogleHealthConfig.clientID,
            "grant_type": "refresh_token",
        ]
        let json = try await postForm(body)
        try storeTokenResponse(json, fallbackRefreshToken: refreshToken)
        guard let token = KeychainStore.get(forKey: Self.accessTokenKey) else {
            throw GoogleHealthError.tokenRefreshFailed
        }
        return token
    }

    private func postForm(_ parameters: [String: String]) async throws -> [String: Any] {
        var request = URLRequest(url: URL(string: GoogleHealthConfig.tokenEndpoint)!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 15
        request.httpBody = parameters
            .map { key, value in
                "\(key)=\(value.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? value)"
            }
            .joined(separator: "&")
            .data(using: .utf8)
        #if DEBUG
        print("[GoogleHealth] POST token (\(parameters["grant_type"] ?? "?"))")
        #endif

        let (data, response) = try await URLSession.shared.data(for: request)
        let statusCode = (response as? HTTPURLResponse)?.statusCode ?? -1
        #if DEBUG
        print("[GoogleHealth] POST token -> HTTP \(statusCode)\(statusCode >= 300 ? ": " + (String(data: data, encoding: .utf8) ?? "") : "")")
        #endif
        guard statusCode >= 200 && statusCode < 300 else {
            throw GoogleHealthError.tokenRefreshFailed
        }
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw GoogleHealthError.tokenRefreshFailed
        }
        return json
    }

    private func storeTokenResponse(_ json: [String: Any], fallbackRefreshToken: String?) throws {
        guard let accessToken = json["access_token"] as? String else {
            throw GoogleHealthError.tokenRefreshFailed
        }
        let expiresIn = (json["expires_in"] as? Double) ?? (json["expires_in"] as? Int).map(Double.init) ?? 3600
        KeychainStore.set(accessToken, forKey: Self.accessTokenKey)
        KeychainStore.set(String(Date().addingTimeInterval(expiresIn).timeIntervalSince1970), forKey: Self.expiryKey)
        // Google liefert ein refresh_token i.d.R. nur beim allerersten Login (siehe `prompt=consent`,
        // das erzwingt, dass wir trotzdem bei jedem Login eins bekommen).
        if let refreshToken = json["refresh_token"] as? String {
            KeychainStore.set(refreshToken, forKey: Self.refreshTokenKey)
        } else if let fallbackRefreshToken {
            KeychainStore.set(fallbackRefreshToken, forKey: Self.refreshTokenKey)
        }
    }

    private static func storedExpiry() -> Date? {
        guard let raw = KeychainStore.get(forKey: expiryKey), let interval = Double(raw) else { return nil }
        return Date(timeIntervalSince1970: interval)
    }

    // MARK: - PKCE

    private static func makeCodeVerifier() -> String {
        var bytes = [UInt8](repeating: 0, count: 64)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        return Data(bytes).base64URLEncodedString()
    }

    private static func codeChallenge(forVerifier verifier: String) -> String {
        let digest = SHA256.hash(data: Data(verifier.utf8))
        return Data(digest).base64URLEncodedString()
    }
}

extension GoogleHealthAuthManager: ASWebAuthenticationPresentationContextProviding {
    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first(where: \.isKeyWindow) ?? ASPresentationAnchor()
    }
}

enum GoogleHealthError: LocalizedError {
    case notConnected
    case tokenRefreshFailed
    case requestFailed(Int, String?)

    var errorDescription: String? {
        switch self {
        case .notConnected: return "Nicht mit Google Health verbunden."
        case .tokenRefreshFailed: return "Anmeldung bei Google konnte nicht erneuert werden – bitte neu verbinden."
        case .requestFailed(let code, let message):
            if let message { return "Google-Health-Anfrage fehlgeschlagen (Status \(code)): \(message)" }
            return "Google-Health-Anfrage fehlgeschlagen (Status \(code))."
        }
    }
}

private extension Data {
    func base64URLEncodedString() -> String {
        base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
