import SwiftUI
import LocalAuthentication

enum Biometrics {
    static var available: Bool {
        var err: NSError?
        return LAContext().canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &err)
    }

    static var label: String {
        let ctx = LAContext()
        var err: NSError?
        _ = ctx.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &err)
        switch ctx.biometryType {
        case .faceID: return "Face ID"
        case .touchID: return "Touch ID"
        default: return "Face ID / Touch ID"
        }
    }

    static func authenticate(_ done: @escaping (Bool) -> Void) {
        let ctx = LAContext()
        ctx.localizedFallbackTitle = "Pincode"
        ctx.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics,
                           localizedReason: "Instellingen ontgrendelen") { ok, _ in
            DispatchQueue.main.async { done(ok) }
        }
    }
}

/// Pincodescherm (reserve voor Face ID / Touch ID).
struct PinSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let onSuccess: () -> Void
    @State private var pin = ""
    @State private var wrong = false
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Image(systemName: "lock.fill").font(.system(size: 40)).foregroundColor(.accentColor)
                SecureField("Pincode", text: $pin)
                    .keyboardType(.numberPad)
                    .textContentType(.oneTimeCode)
                    .multilineTextAlignment(.center)
                    .font(.title2)
                    .padding()
                    .background(RoundedRectangle(cornerRadius: 12).fill(Theme.tile))
                    .focused($focused)
                    .onSubmit(check)
                if wrong { Text("Foute pincode").foregroundColor(.red) }
                Button(action: check) {
                    Text("OK").frame(maxWidth: .infinity).padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                if store.biometricEnabled && Biometrics.available {
                    Button {
                        Biometrics.authenticate { ok in if ok { succeed() } }
                    } label: {
                        Label(Biometrics.label, systemImage: "faceid")
                    }
                }
                Spacer()
            }
            .padding(24)
            .navigationTitle("Instellingen ontgrendelen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuleren") { dismiss() }
                }
            }
            .onAppear { focused = true }
        }
    }

    private func check() {
        if store.checkPin(pin) { succeed() } else { wrong = true; pin = "" }
    }

    private func succeed() {
        dismiss()
        // Even wachten tot het blad weg is, anders weigert de navigatie.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { onSuccess() }
    }
}
