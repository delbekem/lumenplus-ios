import SwiftUI

struct TileEditView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let index: Int
    @State private var t = Tile(index: 0)
    @State private var password = ""
    @State private var loaded = false
    @State private var showPicker = false

    var body: some View {
        Form {
            Section("Type") {
                Picker("Type", selection: $t.type) {
                    Text("Uit").tag(TileType.off)
                    Text("Webpagina").tag(TileType.web)
                    Text("App openen").tag(TileType.app)
                }
                .pickerStyle(.segmented)
                TextField("Naam op knop", text: $t.label)
            }

            if t.type == .web {
                Section {
                    TextField("Adres, bv. https://192.168.1.200", text: $t.url)
                        .keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                    TextField("Gebruikersnaam", text: $t.username)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                    SecureField("Paswoord", text: $password)
                } header: {
                    Text("Webpagina")
                } footer: {
                    Text("Het paswoord wordt versleuteld bewaard in de iOS-sleutelhanger van dit toestel.")
                }
                Section {
                    Toggle("Loginformulier automatisch invullen", isOn: $t.autofill)
                    Toggle("Automatisch aanmelden (formulier verzenden)", isOn: $t.autosubmit)
                    Toggle("Zelf-ondertekend certificaat toelaten (vastpinnen)", isOn: $t.allowSelfSigned)
                    Toggle("Scherm aan houden", isOn: $t.keepScreenOn)
                    if !t.pinnedCert.isEmpty {
                        Text("Vastgepind: \(String(t.pinnedCert.prefix(16)))…").font(.caption).foregroundColor(Theme.dim)
                        Button("Vastgepind certificaat wissen", role: .destructive) { t.pinnedCert = "" }
                    }
                }
            }

            if t.type == .app {
                Section {
                    Button {
                        showPicker = true
                    } label: {
                        Label(t.appScheme.trimmed.isEmpty ? "App kiezen uit lijst" : "Andere app kiezen uit lijst",
                              systemImage: "list.bullet")
                    }
                }
                Section {
                    TextField("URL-scheme, bv. sonos://", text: $t.appScheme)
                        .keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                    TextField("App Store-link (reserve)", text: $t.appStoreURL)
                        .keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                } header: {
                    Text("App openen")
                } footer: {
                    if let n = shortcutName(t.appScheme) {
                        Text("Deze app opent via de app Opdrachten. Maak daar eenmalig een opdracht met exact de naam \"\(n)\" en de actie \"Open app\" (kies de app). Bij het openen verschijnt Opdrachten heel even.")
                    } else {
                        Text("Ingevuld via de lijst, of manueel voor een andere app. Lukt openen niet (app niet geïnstalleerd), dan opent de App Store-link.")
                    }
                }
            }
        }
        .navigationTitle("Knop \(index + 1)")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Bewaren") { save() }.bold()
            }
        }
        .sheet(isPresented: $showPicker) {
            AppPickerSheet { p in
                t.appScheme = p.resolvedScheme
                t.appStoreURL = p.store
                if t.label.trimmed.isEmpty || t.label == "App" || AppPreset.all.contains(where: { $0.name == t.label }) {
                    t.label = p.name
                }
            }
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            t = store.tile(index)
            password = store.password(for: index)
        }
    }

    /// Naam van de opdracht als de knop via Opdrachten opent, anders nil.
    private func shortcutName(_ scheme: String) -> String? {
        guard scheme.hasPrefix("shortcuts://run-shortcut"),
              let c = URLComponents(string: scheme),
              let n = c.queryItems?.first(where: { $0.name == "name" })?.value else { return nil }
        return n
    }

    private func save() {
        var n = t
        n.label = n.label.trimmed
        n.url = n.url.trimmed
        if n.url != store.tile(index).url { n.pinnedCert = "" } // ander toestel: certificaat opnieuw pinnen
        store.save(n, password: password)
        dismiss()
    }
}

/// Bekende apps met hun URL-scheme. iOS geeft geen lijst van geïnstalleerde apps; via canOpenURL
/// kan wel nagegaan worden of een app uit deze lijst op het toestel staat (scheme moet ook in
/// LSApplicationQueriesSchemes in Info.plist staan). Andere apps: URL-scheme manueel invullen.
struct AppPreset: Identifiable {
    let name: String
    let scheme: String
    let store: String
    let icon: String
    /// true = app zonder (gekende) URL-scheme: openen via een opdracht "Open <naam>" in Opdrachten.
    var viaShortcut: Bool = false
    var id: String { name }

    static func shortcutURL(_ name: String) -> String {
        let enc = name.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed)?
            .replacingOccurrences(of: "&", with: "%26") ?? name
        return "shortcuts://run-shortcut?name=" + enc
    }

    /// Wat er in de knop komt.
    var resolvedScheme: String { viaShortcut ? Self.shortcutURL("Open " + name) : scheme }

    static let all: [AppPreset] = [
        AppPreset(name: "Sonos", scheme: "sonos://", store: "https://apps.apple.com/app/id1488977981", icon: "hifispeaker.2.fill"),
        AppPreset(name: "Spotify", scheme: "spotify://", store: "", icon: "music.note"),
        AppPreset(name: "Apple Music", scheme: "music://", store: "", icon: "music.note.list"),
        AppPreset(name: "YouTube", scheme: "youtube://", store: "", icon: "play.rectangle.fill"),
        AppPreset(name: "Netflix", scheme: "nflx://", store: "", icon: "tv.fill"),
        AppPreset(name: "Woning (Apple Home)", scheme: "com.apple.home://", store: "", icon: "house.fill"),
        AppPreset(name: "Home Assistant", scheme: "homeassistant://", store: "", icon: "house.circle.fill"),
        AppPreset(name: "WhatsApp", scheme: "whatsapp://", store: "", icon: "message.fill"),
        AppPreset(name: "Google Maps", scheme: "comgooglemaps://", store: "", icon: "map.fill"),
        AppPreset(name: "Google Home", scheme: "googlehome://", store: "", icon: "homekit"),
        // Geen gedocumenteerde URL-scheme gevonden (dec 2026) -> via Opdrachten; App Store-link als reserve
        AppPreset(name: "BlueEye", scheme: "", store: "https://apps.apple.com/app/id1563699013", icon: "shield.lefthalf.filled", viaShortcut: true),
        AppPreset(name: "DMSS", scheme: "", store: "https://apps.apple.com/app/id1493268178", icon: "video.fill", viaShortcut: true),
        AppPreset(name: "Shelly", scheme: "", store: "https://apps.apple.com/app/id1660045967", icon: "switch.2", viaShortcut: true),
        AppPreset(name: "HEOS", scheme: "", store: "https://apps.apple.com/app/id843129434", icon: "hifispeaker.fill", viaShortcut: true),
        AppPreset(name: "HomeWizard Energy", scheme: "", store: "https://apps.apple.com/app/id1492427207", icon: "bolt.fill", viaShortcut: true),
    ]
}

/// Lijst om een app te kiezen; geïnstalleerde apps bovenaan met een vinkje.
struct AppPickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    let onPick: (AppPreset) -> Void
    @State private var installed: Set<String> = []
    @State private var shortcutName = ""

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(sorted) { p in
                        Button {
                            onPick(p)
                            dismiss()
                        } label: {
                            HStack(spacing: 14) {
                                Image(systemName: p.icon).foregroundColor(Theme.accent).frame(width: 28)
                                Text(p.name).foregroundColor(.white)
                                Spacer()
                                if p.viaShortcut {
                                    Text("via Opdrachten").font(.caption).foregroundColor(Theme.dim)
                                } else if installed.contains(p.scheme) {
                                    Label("Geïnstalleerd", systemImage: "checkmark.circle.fill")
                                        .labelStyle(.iconOnly).foregroundColor(.green)
                                } else {
                                    Text("niet gevonden").font(.caption).foregroundColor(Theme.dim)
                                }
                            }
                        }
                    }
                } footer: {
                    Text("iOS laat apps niet toe om alle geïnstalleerde apps op te vragen. Deze lijst bevat apps die de app kan herkennen.")
                }

                Section {
                    TextField("Naam van de opdracht, bv. Open Ring", text: $shortcutName)
                        .autocorrectionDisabled()
                    Button("Deze opdracht gebruiken") {
                        let n = shortcutName.trimmed
                        onPick(AppPreset(name: n, scheme: AppPreset.shortcutURL(n),
                                         store: "", icon: "square.stack.3d.up.fill"))
                        dismiss()
                    }
                    .disabled(shortcutName.trimmed.isEmpty)
                } header: {
                    Text("Elke andere app (via Opdrachten)")
                } footer: {
                    Text("Voor apps die niet in de lijst staan (camera's, alarm, Shelly…): maak in de app Opdrachten een opdracht met de actie \"Open app\" en kies de app. Vul hier exact dezelfde naam in. Bij het openen verschijnt heel even de app Opdrachten.")
                }
            }
            .navigationTitle("App kiezen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuleren") { dismiss() } }
            }
            .onAppear {
                installed = Set(AppPreset.all.compactMap { p in
                    guard !p.viaShortcut, let u = URL(string: p.scheme), UIApplication.shared.canOpenURL(u) else { return nil }
                    return p.scheme
                })
            }
        }
    }

    private var sorted: [AppPreset] {
        AppPreset.all.sorted { a, b in
            let ia = installed.contains(a.scheme), ib = installed.contains(b.scheme)
            return ia != ib ? ia : a.name < b.name
        }
    }
}
