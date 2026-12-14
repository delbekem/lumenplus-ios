import SwiftUI

/// "Over Lumen Plus": vrije tekst, erkenningen en contactknoppen.
struct AboutView: View {
    @EnvironmentObject var store: Store
    @Environment(\.openURL) private var openURL

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("lumen+").font(.system(size: 34, weight: .bold)).foregroundColor(Theme.accent)
                Text(Branding.name).font(.subheadline).foregroundColor(Theme.dim)
                Text(store.aboutText).font(.body).textSelection(.enabled).padding(.top, 8)
                if !store.aboutReg.trimmed.isEmpty {
                    Text(store.aboutReg)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Theme.tile))
                }
                row("Btw-nummer", store.aboutVat)
                row("Adres", store.aboutAddress)
                row("Gsm", store.aboutPhone)

                VStack(spacing: 10) {
                    action("Mail: " + Branding.email, "envelope.fill") {
                        open("mailto:" + Branding.email)
                    }
                    if !store.aboutPhone.trimmed.isEmpty {
                        action("Bel: " + store.aboutPhone, "phone.fill") {
                            open("tel:" + store.aboutPhone.filter { $0.isNumber || $0 == "+" })
                        }
                    }
                    if !store.aboutAddress.trimmed.isEmpty {
                        action("Route", "map.fill") {
                            let q = store.aboutAddress.replacingOccurrences(of: "\n", with: " ")
                                .addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
                            open("https://maps.apple.com/?q=" + q)
                        }
                    }
                    action("Privacybeleid", "hand.raised.fill") {
                        open(Branding.privacyURL)
                    }
                }
                .padding(.top, 12)

                Text("lumenplus \(Branding.version)")
                    .font(.caption).foregroundColor(Theme.dim)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 16)
            }
            .padding(20)
        }
        .background(Theme.bg.ignoresSafeArea())
        .navigationTitle("Over Lumen Plus")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder private func row(_ title: String, _ value: String) -> some View {
        if !value.trimmed.isEmpty {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.caption).foregroundColor(Theme.dim)
                Text(value).textSelection(.enabled)
            }
        }
    }

    private func action(_ title: String, _ icon: String, _ run: @escaping () -> Void) -> some View {
        Button(action: run) {
            Label(title, systemImage: icon).frame(maxWidth: .infinity).padding(.vertical, 6)
        }
        .buttonStyle(.bordered)
    }

    private func open(_ s: String) {
        if let u = URL(string: s) { openURL(u) }
    }
}
