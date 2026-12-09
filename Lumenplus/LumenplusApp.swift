import SwiftUI

@main
struct LumenplusApp: App {
    @StateObject private var store = Store()

    var body: some Scene {
        WindowGroup {
            MainView()
                .environmentObject(store)
                .preferredColorScheme(.dark)
                .tint(Theme.accent)
        }
    }
}

enum Theme {
    static let bg = Color(red: 0x12 / 255, green: 0x14 / 255, blue: 0x17 / 255)
    static let tile = Color(red: 0x1E / 255, green: 0x22 / 255, blue: 0x28 / 255)
    static let accent = Color(red: 0xF5 / 255, green: 0xB3 / 255, blue: 0x01 / 255)
    static let dim = Color(red: 0x9A / 255, green: 0xA3 / 255, blue: 0xAD / 255)
}

enum Route: Hashable {
    case settings
    case edit(Int)
    case web(Int)
    case about
}
