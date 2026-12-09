import SwiftUI

struct TileEditView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let index: Int
    @State private var t = Tile(index: 0)
    @State private var password = ""
    @State private var loaded = false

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
                    TextField("URL-scheme, bv. sonos://", text: $t.appScheme)
                        .keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                    TextField("App Store-link (reserve)", text: $t.appStoreURL)
                        .keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                } header: {
                    Text("App openen")
                } footer: {
                    Text("iOS laat niet toe om een lijst van geïnstalleerde apps op te vragen. Een app openen kan enkel via de URL-scheme van die app. Lukt dat niet (app niet geïnstalleerd of geen scheme), dan opent de App Store-link.")
                }
                Section("Snel invullen") {
                    ForEach(AppPreset.all) { p in
                        Button(p.name) {
                            t.appScheme = p.scheme
                            t.appStoreURL = p.store
                            if t.label.trimmed.isEmpty || t.label == "App" { t.label = p.name }
                        }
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
        .onAppear {
            guard !loaded else { return }
            loaded = true
            t = store.tile(index)
            password = store.password(for: index)
        }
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

/// Voorbeeld-apps. De scheme moet per app getest worden; de App Store-link is altijd de reserve.
struct AppPreset: Identifiable {
    let name: String
    let scheme: String
    let store: String
    var id: String { name }

    static let all: [AppPreset] = [
        AppPreset(name: "Sonos", scheme: "sonos://", store: "https://apps.apple.com/app/id1488977981"),
    ]
}
