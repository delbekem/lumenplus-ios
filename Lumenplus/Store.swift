import Foundation
import CryptoKit
import Security

enum TileType: String, Codable, CaseIterable {
    case off, web, app
}

/// Eén knop op het hoofdscherm. Elke knop is volledig apart instelbaar.
/// Het paswoord zit NIET in deze struct maar versleuteld in de iOS-sleutelhanger.
struct Tile: Codable, Identifiable, Equatable {
    var index: Int
    var type: TileType = .off
    var label: String = ""
    var url: String = ""
    var username: String = ""
    var autofill: Bool = true
    var autosubmit: Bool = false
    var allowSelfSigned: Bool = true
    var pinnedCert: String = ""
    var keepScreenOn: Bool = false
    /// iOS kan geen willekeurige app starten: enkel via een URL-scheme (bv. "sonos://").
    var appScheme: String = ""
    /// Reserve: App Store-link als de app niet geïnstalleerd is.
    var appStoreURL: String = ""

    var id: Int { index }

    init(index: Int) { self.index = index }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        index = try c.decode(Int.self, forKey: .index)
        type = (try? c.decode(TileType.self, forKey: .type)) ?? .off
        label = (try? c.decode(String.self, forKey: .label)) ?? ""
        url = (try? c.decode(String.self, forKey: .url)) ?? ""
        username = (try? c.decode(String.self, forKey: .username)) ?? ""
        autofill = (try? c.decode(Bool.self, forKey: .autofill)) ?? true
        autosubmit = (try? c.decode(Bool.self, forKey: .autosubmit)) ?? false
        allowSelfSigned = (try? c.decode(Bool.self, forKey: .allowSelfSigned)) ?? true
        pinnedCert = (try? c.decode(String.self, forKey: .pinnedCert)) ?? ""
        keepScreenOn = (try? c.decode(Bool.self, forKey: .keepScreenOn)) ?? false
        appScheme = (try? c.decode(String.self, forKey: .appScheme)) ?? ""
        appStoreURL = (try? c.decode(String.self, forKey: .appStoreURL)) ?? ""
    }

    var isUsable: Bool {
        switch type {
        case .off: return false
        case .web: return !url.trimmed.isEmpty
        case .app: return !appScheme.trimmed.isEmpty || !appStoreURL.trimmed.isEmpty
        }
    }

    var displayLabel: String { label.trimmed.isEmpty ? "Knop \(index + 1)" : label }

    /// URL met http:// ervoor als er geen schema opgegeven is.
    /// Ingebouwde demopagina (voor Apple-review en om klanten te tonen).
    static let demoURL = "lumenplus-demo"
    var isDemo: Bool { url.trimmed == Tile.demoURL }

    var resolvedURL: URL? {
        if isDemo { return Bundle.main.url(forResource: "demo", withExtension: "html") }
        var s = url.trimmed
        if s.isEmpty { return nil }
        if !s.contains("://") { s = "http://" + s }
        return URL(string: s)
    }

    var host: String? { isDemo ? "Demo" : resolvedURL?.host }

    var isLocal: Bool {
        guard let h = host else { return false }
        return h.hasPrefix("192.168.") || h.hasPrefix("10.") || h.hasSuffix(".local") ||
            h.range(of: #"^172\.(1[6-9]|2\d|3[01])\."#, options: .regularExpression) != nil
    }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}

enum Branding {
    static let name = "Lumen Plus · domotica & beveiliging"
    static let email = "info@lumenplus.be"
    static let privacyURL = "https://lumenplus.be/privacy-app.html"
    static let vat = "BE 0466.517.243"
    static let address = "Waregemstraat 22\n8540 Deerlijk"
    static let phone = "+32 476 39 37 68"
    static let aboutDefault = "Lumen Plus werd opgericht in 1999 met als doel zich te specialiseren in domotica. Daardoor hebben wij al ruime ervaring."
    /// Bewust zonder erkenningsnummers.
    static let regDefault = "Erkend door de FOD voor beveiligingssystemen, camera's en brand."
    static var version: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?"
        return "\(v) (\(b))"
    }
}

/// Alle instellingen. Knoppen in UserDefaults, paswoorden en pincode-hash in de sleutelhanger.
@MainActor
final class Store: ObservableObject {
    static let tileCount = 8
    private let d = UserDefaults.standard

    @Published private(set) var tiles: [Tile] = []
    @Published var aboutText: String { didSet { d.set(aboutText, forKey: "about.text") } }
    @Published var aboutReg: String { didSet { d.set(aboutReg, forKey: "about.reg") } }
    @Published var aboutVat: String { didSet { d.set(aboutVat, forKey: "about.vat") } }
    @Published var aboutAddress: String { didSet { d.set(aboutAddress, forKey: "about.address") } }
    @Published var aboutPhone: String { didSet { d.set(aboutPhone, forKey: "about.phone") } }
    @Published var biometricEnabled: Bool { didSet { d.set(biometricEnabled, forKey: "pin.bio") } }
    @Published private(set) var hasPin: Bool = false

    init() {
        aboutText = d.string(forKey: "about.text") ?? Branding.aboutDefault
        aboutReg = d.string(forKey: "about.reg") ?? Branding.regDefault
        aboutVat = d.string(forKey: "about.vat") ?? Branding.vat
        aboutAddress = d.string(forKey: "about.address") ?? Branding.address
        aboutPhone = d.string(forKey: "about.phone") ?? Branding.phone
        biometricEnabled = d.object(forKey: "pin.bio") as? Bool ?? true
        hasPin = !Keychain.get("pin.hash").isEmpty
        tiles = (0..<Self.tileCount).map { load($0) }
        #if targetEnvironment(simulator)
        if d.bool(forKey: "LPDemo") { loadDemo() }   // screenshots in de simulator
        #endif
    }

    /// Demo-configuratie: ingebouwde demo-bediening, website Lumen Plus en Sonos.
    func loadDemo() {
        for i in 0..<Self.tileCount {
            var t = Tile(index: i)
            switch i {
            case 0:
                t.type = .web; t.label = "Domotica (demo)"; t.url = Tile.demoURL; t.autofill = false
            case 1:
                t.type = .web; t.label = "Lumen Plus"; t.url = "https://www.lumenplus.be"; t.autofill = false
            case 2:
                t = defaultTile(2); t.type = .app
            default:
                t = defaultTile(i)
            }
            save(t, password: "")
        }
    }

    /// Standaard: 1 lokaal, 2 extern, 3 Sonos, 4-8 vrij.
    private func defaultTile(_ i: Int) -> Tile {
        var t = Tile(index: i)
        switch i {
        case 0: t.label = "Domotica thuis"
        case 1: t.label = "Domotica extern"
        case 2:
            t.label = "Sonos"
            t.appScheme = "sonos://"
            t.appStoreURL = "https://apps.apple.com/app/id1488977981"
        default: t.label = "App"
        }
        return t
    }

    private func load(_ i: Int) -> Tile {
        if let data = d.data(forKey: "tile.\(i)"), let t = try? JSONDecoder().decode(Tile.self, from: data) {
            return t
        }
        return defaultTile(i)
    }

    func tile(_ i: Int) -> Tile { tiles[i] }

    func password(for i: Int) -> String { Keychain.get("tile.\(i).pass") }

    func save(_ t: Tile, password: String? = nil) {
        if let data = try? JSONEncoder().encode(t) { d.set(data, forKey: "tile.\(t.index)") }
        if let p = password { Keychain.set(p, for: "tile.\(t.index).pass") }
        tiles[t.index] = t
    }

    func setPinnedCert(_ i: Int, _ fp: String) {
        var t = tiles[i]
        t.pinnedCert = fp
        save(t)
    }

    // MARK: Pincode (gezouten SHA-256, nooit in klare tekst)

    func setPin(_ pin: String) {
        if pin.isEmpty {
            Keychain.set("", for: "pin.hash")
            Keychain.set("", for: "pin.salt")
        } else {
            var bytes = [UInt8](repeating: 0, count: 16)
            _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
            let salt = bytes.hex
            Keychain.set(salt, for: "pin.salt")
            Keychain.set(Self.hash(salt, pin), for: "pin.hash")
        }
        hasPin = !pin.isEmpty
    }

    func checkPin(_ pin: String) -> Bool {
        let h = Keychain.get("pin.hash")
        if h.isEmpty { return true }
        return h == Self.hash(Keychain.get("pin.salt"), pin)
    }

    private static func hash(_ salt: String, _ pin: String) -> String {
        Array(SHA256.hash(data: Data((salt + pin).utf8))).hex
    }
}

extension Array where Element == UInt8 {
    var hex: String { map { String(format: "%02x", $0) }.joined() }
}

/// Kleine wrapper rond de iOS-sleutelhanger (enkel op dit toestel, niet in iCloud-back-up).
enum Keychain {
    private static let service = "be.lumenplus.app"

    private static func base(_ key: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: key]
    }

    static func set(_ value: String, for key: String) {
        SecItemDelete(base(key) as CFDictionary)
        guard !value.isEmpty else { return }
        var q = base(key)
        q[kSecValueData as String] = Data(value.utf8)
        q[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(q as CFDictionary, nil)
    }

    static func get(_ key: String) -> String {
        var q = base(key)
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var out: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess,
              let data = out as? Data else { return "" }
        return String(decoding: data, as: UTF8.self)
    }
}
