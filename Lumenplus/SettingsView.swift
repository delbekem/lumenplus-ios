import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var store: Store
    @Binding var path: [Route]
    @State private var showNewPin = false
    @State private var confirmClear = false
    @State private var confirmDemo = false

    var body: some View {
        Form {
            Section("Knoppen") {
                ForEach(store.tiles) { t in
                    NavigationLink(value: Route.edit(t.index)) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Knop \(t.index + 1)  ·  \(t.label)")
                            Text(summary(t)).font(.caption).foregroundColor(Theme.dim).lineLimit(1)
                        }
                    }
                }
            }

            Section {
                VStack(alignment: .leading) {
                    Text("Tekst (wat wij uitvoeren)").font(.caption).foregroundColor(Theme.dim)
                    TextEditor(text: $store.aboutText).frame(minHeight: 100)
                }
                VStack(alignment: .leading) {
                    Text("Erkenningen").font(.caption).foregroundColor(Theme.dim)
                    TextEditor(text: $store.aboutReg).frame(minHeight: 60)
                }
                TextField("Btw-nummer", text: $store.aboutVat)
                VStack(alignment: .leading) {
                    Text("Adres").font(.caption).foregroundColor(Theme.dim)
                    TextEditor(text: $store.aboutAddress).frame(minHeight: 50)
                }
                TextField("Gsm", text: $store.aboutPhone).keyboardType(.phonePad)
            } header: {
                Text("Over Lumen Plus")
            } footer: {
                Text("Wijzigingen worden meteen bewaard.")
            }

            Section("Pincode instellingen") {
                Text(store.hasPin ? "●●●●" : "Geen pincode ingesteld")
                    .foregroundColor(store.hasPin ? .white : Theme.dim)
                Button(store.hasPin ? "Pincode wijzigen" : "Pincode instellen") { showNewPin = true }
                if store.hasPin {
                    Button("Pincode wissen", role: .destructive) { confirmClear = true }
                }
                Toggle("Ontgrendelen met \(Biometrics.label) (pincode blijft reserve)", isOn: $store.biometricEnabled)
                    .disabled(!Biometrics.available)
                if !Biometrics.available {
                    Text("Geen Face ID of Touch ID ingesteld op dit toestel").font(.caption).foregroundColor(Theme.dim)
                }
            }

            Section {
                Button("Demo-configuratie laden") { confirmDemo = true }
            } header: {
                Text("Demo")
            } footer: {
                Text("Vervangt alle knoppen door een voorbeeld met een ingebouwde demo-bediening.")
            }

            Section {
                Link("Privacybeleid", destination: URL(string: Branding.privacyURL)!)
                Text("lumenplus \(Branding.version) · Lumen Plus, Deerlijk")
                    .font(.caption).foregroundColor(Theme.dim)
                    .frame(maxWidth: .infinity)
            }
        }
        .navigationTitle("Instellingen")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showNewPin) { NewPinSheet().environmentObject(store) }
        .confirmationDialog("Pincode wissen? De instellingen zijn dan voor iedereen toegankelijk.",
                            isPresented: $confirmClear, titleVisibility: .visible) {
            Button("Pincode wissen", role: .destructive) { store.setPin("") }
        }
        .confirmationDialog("Alle knoppen vervangen door de demo-configuratie?",
                            isPresented: $confirmDemo, titleVisibility: .visible) {
            Button("Demo laden", role: .destructive) { store.loadDemo() }
        }
    }

    private func summary(_ t: Tile) -> String {
        switch t.type {
        case .off: return "Uit (verborgen)"
        case .web: return "Webpagina: " + (t.url.isEmpty ? "–" : t.url)
        case .app: return "App openen: " + (t.appScheme.isEmpty ? (t.appStoreURL.isEmpty ? "–" : "App Store") : t.appScheme)
        }
    }
}

/// Nieuwe pincode: 2x ingeven, minstens 4 cijfers.
struct NewPinSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var p1 = ""
    @State private var p2 = ""
    @State private var msg: String?

    var body: some View {
        NavigationStack {
            Form {
                SecureField("Nieuwe pincode (min. 4 cijfers)", text: $p1).keyboardType(.numberPad)
                SecureField("Herhaal pincode", text: $p2).keyboardType(.numberPad)
                if let m = msg { Text(m).foregroundColor(.red) }
            }
            .navigationTitle("Pincode")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuleren") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Bewaren") {
                        if p1.count < 4 || !p1.allSatisfy(\.isNumber) { msg = "Minstens 4 cijfers" }
                        else if p1 != p2 { msg = "Pincodes komen niet overeen" }
                        else { store.setPin(p1); dismiss() }
                    }
                }
            }
        }
    }
}
