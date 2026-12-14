import SwiftUI
import WebKit
import CryptoKit

/// Webpagina van een knop: domotica (UWP3/UWP4) lokaal of extern, met onthouden login.
struct WebScreen: View {
    @StateObject private var model: WebModel
    @Environment(\.dismiss) private var dismiss
    private let title: String

    init(tile: Tile, password: String, store: Store) {
        _model = StateObject(wrappedValue: WebModel(tile: tile, password: password, store: store))
        title = tile.displayLabel
    }

    var body: some View {
        ZStack(alignment: .top) {
            WebViewHost(webView: model.webView)
            if model.progress < 1 {
                ProgressView(value: model.progress).tint(Theme.accent)
            }
            if let err = model.error {
                VStack(spacing: 20) {
                    Image(systemName: "wifi.exclamationmark").font(.system(size: 40)).foregroundColor(Theme.accent)
                    Text(err).multilineTextAlignment(.center)
                    Button("Opnieuw") { model.load() }.buttonStyle(.borderedProminent)
                }
                .padding(24)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Theme.bg)
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            // Altijd zichtbare knoppen (veeggebaren lukken niet altijd met een hoes).
            ToolbarItem(placement: .navigationBarLeading) {
                Button {
                    if model.error == nil && model.webView.canGoBack { model.webView.goBack() } else { dismiss() }
                } label: {
                    Label("Terug", systemImage: "chevron.backward").labelStyle(.titleAndIcon)
                }
            }
            ToolbarItemGroup(placement: .navigationBarTrailing) {
                Button {
                    if model.error != nil { model.load() } else { model.webView.reload() }
                } label: { Image(systemName: "arrow.clockwise") }
                .accessibilityLabel("Opnieuw laden")
                Button { dismiss() } label: { Image(systemName: "xmark") }
                    .accessibilityLabel("Sluiten")
            }
        }
        .onAppear {
            model.startIfNeeded()
            if model.tile.keepScreenOn { UIApplication.shared.isIdleTimerDisabled = true }
        }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }
}

struct WebViewHost: UIViewRepresentable {
    let webView: WKWebView
    func makeUIView(context: Context) -> WKWebView { webView }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

@MainActor
final class WebModel: NSObject, ObservableObject, WKNavigationDelegate, WKUIDelegate {
    let tile: Tile
    private var password: String
    private var username: String
    private let store: Store
    let webView: WKWebView

    @Published var progress: Double = 0
    @Published var error: String?

    private var started = false
    private var httpAuthAttempts = 0
    private var autoSubmitted = false
    private var pinnedCert: String
    private var progressObs: NSKeyValueObservation?

    init(tile: Tile, password: String, store: Store) {
        self.tile = tile
        self.password = password
        self.username = tile.username
        self.pinnedCert = tile.pinnedCert
        self.store = store
        let cfg = WKWebViewConfiguration()
        cfg.websiteDataStore = .default()          // cookies/sessie blijven bewaard
        cfg.allowsInlineMediaPlayback = true
        cfg.mediaTypesRequiringUserActionForPlayback = []
        webView = WKWebView(frame: .zero, configuration: cfg)
        super.init()
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        webView.isOpaque = false
        webView.backgroundColor = UIColor(red: 0x12 / 255, green: 0x14 / 255, blue: 0x17 / 255, alpha: 1)
        progressObs = webView.observe(\.estimatedProgress, options: [.new]) { [weak self] wv, _ in
            let p = wv.estimatedProgress
            Task { @MainActor in self?.progress = p }
        }
        // Meteen beginnen met laden (niet wachten op onAppear: bij programmatische navigatie komt die soms niet)
        DispatchQueue.main.async { [weak self] in self?.startIfNeeded() }
    }

    func startIfNeeded() {
        guard !started else { return }
        started = true
        load()
    }

    func load() {
        error = nil
        httpAuthAttempts = 0
        if tile.isDemo {
            guard let f = Bundle.main.url(forResource: "demo", withExtension: "html"),
                  let html = try? String(contentsOf: f, encoding: .utf8) else {
                error = "Demopagina niet gevonden in de app."; return
            }
            webView.loadHTMLString(html, baseURL: URL(string: "https://demo.lumenplus.be/"))
            return
        }
        guard let url = tile.resolvedURL else { error = "Geen geldig adres ingesteld."; return }
        if url.isFileURL {
            webView.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        } else {
            webView.load(URLRequest(url: url))
        }
    }

    // MARK: navigatie

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        error = nil
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        if tile.autofill && !password.isEmpty {
            // Ook voor pagina's die het loginformulier pas na laden via JS opbouwen
            for delay in [0.0, 0.6, 1.5, 3.5] {
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in self?.injectLogin() }
            }
        }
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        handle(error)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        handle(error)
    }

    private func handle(_ err: Error) {
        let ns = err as NSError
        if ns.domain == NSURLErrorDomain && ns.code == NSURLErrorCancelled { return }
        if ns.domain == "WebKitErrorDomain" && ns.code == 102 { return } // frame load interrupted
        error = "Kan \(tile.host ?? tile.url) niet bereiken.\n\n\(ns.localizedDescription)"
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = navigationAction.request.url, let scheme = url.scheme?.lowercased() else {
            decisionHandler(.allow); return
        }
        if ["http", "https", "about", "blob", "data", "javascript"].contains(scheme) {
            decisionHandler(.allow); return
        }
        // tel:, mailto:, andere apps ... naar het systeem
        UIApplication.shared.open(url)
        decisionHandler(.cancel)
    }

    /// target="_blank": in hetzelfde venster openen.
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if navigationAction.targetFrame == nil { webView.load(navigationAction.request) }
        return nil
    }

    // MARK: HTTP-authenticatie en certificaten

    func webView(_ webView: WKWebView, didReceive challenge: URLAuthenticationChallenge,
                 completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        let method = challenge.protectionSpace.authenticationMethod
        switch method {
        case NSURLAuthenticationMethodServerTrust:
            handleTrust(challenge, completionHandler)
        case NSURLAuthenticationMethodHTTPBasic, NSURLAuthenticationMethodHTTPDigest, NSURLAuthenticationMethodNTLM:
            if !username.isEmpty && httpAuthAttempts < 2 {
                httpAuthAttempts += 1
                completionHandler(.useCredential, URLCredential(user: username, password: password, persistence: .forSession))
            } else {
                askCredentials(host: challenge.protectionSpace.host, completionHandler)
            }
        default:
            completionHandler(.performDefaultHandling, nil)
        }
    }

    private func handleTrust(_ challenge: URLAuthenticationChallenge,
                             _ completion: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        guard let trust = challenge.protectionSpace.serverTrust else {
            completion(.performDefaultHandling, nil); return
        }
        if SecTrustEvaluateWithError(trust, nil) {   // geldig certificaat: normaal verder
            completion(.performDefaultHandling, nil); return
        }
        let untrusted = "Onveilig certificaat. Zet bij deze knop \"Zelf-ondertekend certificaat toelaten\" aan om te verbinden."
        guard tile.allowSelfSigned, let fp = Self.fingerprint(trust) else {
            completion(.cancelAuthenticationChallenge, nil)
            error = untrusted
            return
        }
        if pinnedCert.isEmpty {                       // eerste verbinding: vastpinnen
            pin(fp)
            completion(.useCredential, URLCredential(trust: trust))
        } else if pinnedCert == fp {
            completion(.useCredential, URLCredential(trust: trust))
        } else {
            let pretty = stride(from: 0, to: fp.count, by: 2).map {
                let s = fp.index(fp.startIndex, offsetBy: $0)
                return String(fp[s..<fp.index(s, offsetBy: 2)])
            }.joined(separator: ":")
            let a = UIAlertController(
                title: "Certificaat gewijzigd",
                message: "Het certificaat van dit toestel is veranderd sinds de vorige verbinding. Dit kan wijzen op een vervangen controller of op een onveilige verbinding.\n\nNieuwe SHA-256:\n\(pretty)\n\nNieuw certificaat vertrouwen?",
                preferredStyle: .alert)
            a.addAction(UIAlertAction(title: "Annuleren", style: .cancel) { _ in
                completion(.cancelAuthenticationChallenge, nil)
            })
            a.addAction(UIAlertAction(title: "Vertrouwen", style: .default) { [weak self] _ in
                self?.pin(fp)
                completion(.useCredential, URLCredential(trust: trust))
            })
            present(a) { completion(.cancelAuthenticationChallenge, nil) }
        }
    }

    private func pin(_ fp: String) {
        pinnedCert = fp
        store.setPinnedCert(tile.index, fp)
    }

    private static func fingerprint(_ trust: SecTrust) -> String? {
        guard let chain = SecTrustCopyCertificateChain(trust) as? [SecCertificate], let leaf = chain.first else { return nil }
        let der = SecCertificateCopyData(leaf) as Data
        return Array(SHA256.hash(data: der)).hex
    }

    private func askCredentials(host: String,
                                _ completion: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        let a = UIAlertController(title: host, message: "Aanmelden", preferredStyle: .alert)
        let currentUser = username
        a.addTextField { f in
            f.placeholder = "Gebruikersnaam"; f.text = currentUser
            f.autocapitalizationType = .none; f.autocorrectionType = .no
        }
        a.addTextField { f in f.placeholder = "Paswoord"; f.isSecureTextEntry = true }
        a.addAction(UIAlertAction(title: "Annuleren", style: .cancel) { _ in
            completion(.cancelAuthenticationChallenge, nil)
        })
        a.addAction(UIAlertAction(title: "OK (onthouden)", style: .default) { [weak self, weak a] _ in
            guard let self else { completion(.cancelAuthenticationChallenge, nil); return }
            let u = a?.textFields?[0].text ?? ""
            let p = a?.textFields?[1].text ?? ""
            self.username = u
            self.password = p
            var t = self.store.tile(self.tile.index)
            t.username = u
            self.store.save(t, password: p)
            self.httpAuthAttempts = 1
            completion(.useCredential, URLCredential(user: u, password: p, persistence: .forSession))
        })
        present(a) { completion(.cancelAuthenticationChallenge, nil) }
    }

    // MARK: JavaScript-dialogen van de webinterface

    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
        let a = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler() })
        present(a) { completionHandler() }
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        let a = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "Annuleren", style: .cancel) { _ in completionHandler(false) })
        a.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler(true) })
        present(a) { completionHandler(false) }
    }

    private func present(_ alert: UIAlertController, otherwise: () -> Void) {
        guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first,
              var top = scene.windows.first(where: { $0.isKeyWindow })?.rootViewController ?? scene.windows.first?.rootViewController
        else { otherwise(); return }
        while let p = top.presentedViewController { top = p }
        top.present(alert, animated: true)
    }

    // MARK: loginformulier invullen (bv. UWP-webinterface)

    private func injectLogin() {
        let submit = tile.autosubmit && !autoSubmitted
        let js = Self.loginJS
            .replacingOccurrences(of: "__U__", with: Self.jsString(username))
            .replacingOccurrences(of: "__P__", with: Self.jsString(password))
            .replacingOccurrences(of: "__S__", with: submit ? "true" : "false")
        webView.evaluateJavaScript(js) { [weak self] result, _ in
            if submit, (result as? String) == "filled" {
                Task { @MainActor in self?.autoSubmitted = true }
            }
        }
    }

    private static func jsString(_ s: String) -> String {
        guard let d = try? JSONEncoder().encode(s), let str = String(data: d, encoding: .utf8) else { return "\"\"" }
        return str
    }

    private static let loginJS = """
    (function(u, p, submit) {
      function visible(e) { return !!(e.offsetWidth || e.offsetHeight || e.getClientRects().length); }
      var pws = Array.prototype.filter.call(document.querySelectorAll('input[type=password]'), visible);
      if (!pws.length) return 'nopw';
      var pf = pws[0];
      if (pf.getAttribute('data-lumen') === '1') return 'done';
      function set(el, v) {
        var d = Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, 'value');
        d.set.call(el, v);
        el.dispatchEvent(new Event('input', { bubbles: true }));
        el.dispatchEvent(new Event('change', { bubbles: true }));
      }
      var scope = pf.form || document;
      var texts = Array.prototype.filter.call(scope.querySelectorAll('input'), function(e) {
        var t = (e.getAttribute('type') || 'text').toLowerCase();
        return (t === 'text' || t === 'email' || t === 'tel') && visible(e);
      });
      var uf = null;
      for (var i = 0; i < texts.length; i++) {
        if (texts[i].compareDocumentPosition(pf) & Node.DOCUMENT_POSITION_FOLLOWING) uf = texts[i];
      }
      if (uf && u) set(uf, u);
      set(pf, p);
      pf.setAttribute('data-lumen', '1');
      if (submit) {
        setTimeout(function() {
          var f = pf.form;
          var b = (f || document).querySelector('[type=submit], button:not([type=button])');
          if (b) b.click(); else if (f) f.submit();
        }, 300);
      }
      return 'filled';
    })(__U__, __P__, __S__);
    """
}
