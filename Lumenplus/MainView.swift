import SwiftUI

struct MainView: View {
    @EnvironmentObject var store: Store
    @Environment(\.openURL) private var openURL
    @State private var path: [Route] = []
    @State private var showPin = false
    @State private var pendingRoute: Route?
    @State private var appMissing: Tile?

    var body: some View {
        NavigationStack(path: $path) {
            GeometryReader { geo in
                VStack(spacing: 12) {
                    header
                    let tiles = store.tiles.filter { $0.type != .off }
                    if tiles.isEmpty {
                        VStack(spacing: 20) {
                            Spacer()
                            Text("Nog geen knoppen ingesteld.\nUw installateur stelt de app voor u in.")
                                .font(.body).foregroundColor(Theme.dim)
                                .multilineTextAlignment(.center)
                            Button { unlock(.settings) } label: {
                                Label("Knoppen instellen", systemImage: "gearshape").frame(maxWidth: 320)
                            }
                            .buttonStyle(.borderedProminent)
                            Button { store.loadDemo() } label: {
                                Label("Demo bekijken", systemImage: "play.rectangle").frame(maxWidth: 320)
                            }
                            .buttonStyle(.bordered)
                            Spacer()
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        grid(tiles, wide: geo.size.width >= 600 || geo.size.width > geo.size.height)
                    }
                    footer
                }
                .padding(16)
            }
            .background(Theme.bg.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .settings: SettingsView(path: $path)
                case .edit(let i): TileEditView(index: i)
                case .web(let i): WebScreen(tile: store.tile(i), password: store.password(for: i), store: store)
                case .about: AboutView()
                }
            }
        }
        .onAppear(perform: screenshotRoute)
        .sheet(isPresented: $showPin) {
            PinSheet { if let r = pendingRoute { path.append(r) }; pendingRoute = nil }
                .environmentObject(store)
        }
        .alert("App niet gevonden", isPresented: Binding(get: { appMissing != nil }, set: { if !$0 { appMissing = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Deze app kon niet geopend worden en er is geen App Store-link ingesteld.")
        }
    }

    // MARK: onderdelen

    private var header: some View {
        HStack {
            Text("lumen+")
                .font(.system(size: 30, weight: .bold))
                .foregroundColor(Theme.accent)
                .onLongPressGesture { unlock(.settings) }
            Spacer()
            Button { unlock(.settings) } label: {
                Image(systemName: "gearshape.fill").font(.system(size: 24)).foregroundColor(Theme.dim)
                    .frame(width: 48, height: 48)
            }
            .accessibilityLabel("Instellingen")
        }
    }

    private var footer: some View {
        Button { path.append(.about) } label: {
            VStack(spacing: 2) {
                Text(Branding.name).font(.footnote.bold()).foregroundColor(Theme.accent)
                Text(Branding.email + "  ·  meer info ›").font(.caption).foregroundColor(Theme.dim)
            }
            .frame(maxWidth: .infinity)
            .padding(8)
        }
    }

    /// Smalle gsm: 1 kolom tot 3 knoppen, daarna 2. Breed scherm (iPad, liggend): tot 4 kolommen.
    private func columns(_ n: Int, wide: Bool) -> Int {
        if !wide { return n <= 3 ? 1 : 2 }
        switch n {
        case ...2: return n
        case ...4: return 2
        case ...6: return 3
        default: return 4
        }
    }

    private func grid(_ tiles: [Tile], wide: Bool) -> some View {
        let cols = columns(tiles.count, wide: wide)
        let rows = stride(from: 0, to: tiles.count, by: cols).map { Array(tiles[$0..<min($0 + cols, tiles.count)]) }
        let compact = rows.count >= 3
        return VStack(spacing: 10) {
            ForEach(rows.indices, id: \.self) { r in
                HStack(spacing: 10) {
                    ForEach(rows[r]) { t in
                        TileButton(tile: t, compact: compact) { open(t) }
                    }
                    ForEach(0..<(cols - rows[r].count), id: \.self) { _ in
                        Color.clear.frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
            }
        }
    }

    // MARK: acties

    /// Enkel in de simulator: rechtstreeks naar een scherm springen voor App Store-screenshots.
    private func screenshotRoute() {
        #if targetEnvironment(simulator)
        guard path.isEmpty, let s = UserDefaults.standard.string(forKey: "LPScreen") else { return }
        switch s {
        case "web": path = [.web(0)]
        case "about": path = [.about]
        case "settings": path = [.settings]
        case "edit": path = [.settings, .edit(0)]
        default: break
        }
        #endif
    }

    private func open(_ t: Tile) {
        guard t.isUsable else { unlock(.edit(t.index)); return }
        switch t.type {
        case .web: path.append(.web(t.index))
        case .app: launchApp(t)
        case .off: break
        }
    }

    /// iOS: app openen via URL-scheme; lukt dat niet, dan de App Store-link.
    private func launchApp(_ t: Tile) {
        let fallback = URL(string: t.appStoreURL.trimmed)
        guard let scheme = URL(string: t.appScheme.trimmed), !t.appScheme.trimmed.isEmpty else {
            if let s = fallback { openURL(s) } else { appMissing = t }
            return
        }
        UIApplication.shared.open(scheme, options: [:]) { ok in
            if !ok {
                if let s = fallback { UIApplication.shared.open(s) } else { appMissing = t }
            }
        }
    }

    private func unlock(_ route: Route) {
        guard store.hasPin else { path.append(route); return }
        if store.biometricEnabled && Biometrics.available {
            Biometrics.authenticate { ok in
                if ok { path.append(route) } else { pendingRoute = route; showPin = true }
            }
        } else {
            pendingRoute = route
            showPin = true
        }
    }
}

struct TileButton: View {
    let tile: Tile
    let compact: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: compact ? 6 : 10) {
                TileIcon(tile: tile, size: compact ? 40 : 56)
                Text(tile.displayLabel)
                    .font(.system(size: compact ? 16 : 20, weight: .medium))
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                Text(subtitle)
                    .font(.system(size: compact ? 11 : 13))
                    .foregroundColor(Theme.dim)
                    .lineLimit(1)
            }
            .padding(compact ? 8 : 16)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(RoundedRectangle(cornerRadius: 16).fill(Theme.tile))
        }
        .buttonStyle(.plain)
    }

    private var subtitle: String {
        switch tile.type {
        case .web: return tile.host ?? "Niet ingesteld"
        case .app: return tile.appScheme.trimmed.isEmpty ? (tile.appStoreURL.isEmpty ? "Geen app gekozen" : "App Store") : "App"
        case .off: return ""
        }
    }
}

/// Knop 1 (web): systeemlogo. Knop 2 (web): logo met kleine wereldbol (= extern).
/// Andere webknoppen: huis (lokaal) of wereldbol. Appknoppen: app-symbool
/// (iOS geeft geen toegang tot iconen van andere apps).
struct TileIcon: View {
    let tile: Tile
    let size: CGFloat

    var body: some View {
        Group {
            if tile.type == .app {
                symbol(tile.label.lowercased().contains("sonos") ? "hifispeaker.2.fill" : "arrow.up.forward.app.fill")
            } else if tile.index == 0 {
                systemLogo
            } else if tile.index == 1 {
                systemLogo.overlay(alignment: .bottomTrailing) {
                    Image(systemName: "globe")
                        .resizable().scaledToFit()
                        .foregroundColor(Theme.accent)
                        .padding(2)
                        .background(Circle().fill(Theme.tile))
                        .frame(width: size * 0.46, height: size * 0.46)
                        .offset(x: size * 0.1, y: size * 0.1)
                }
            } else {
                symbol(tile.isLocal ? "house.fill" : "globe")
            }
        }
        .frame(width: size, height: size)
    }

    /// TIJDELIJK: wordt vervangen door het officiële logo (zelfde als Android).
    private var systemLogo: some View { symbol("house.fill") }

    private func symbol(_ name: String) -> some View {
        Image(systemName: name).resizable().scaledToFit().foregroundColor(Theme.accent)
    }
}
