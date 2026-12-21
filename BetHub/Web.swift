import SwiftUI
import WebKit

/// Opens links and pop-ups that ask for a new window inside the same page.
final class WebDelegate: NSObject, WKUIDelegate {
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if navigationAction.targetFrame == nil {
            webView.load(navigationAction.request)
        }
        return nil
    }
}

final class WebState: ObservableObject {
    let webView: WKWebView
    let delegate = WebDelegate()
    @Published var canGoBack = false
    @Published var canGoForward = false
    @Published var address = ""
    @Published var progress: Double = 0
    private var observers: [NSKeyValueObservation] = []

    init(url: String) {
        let cfg = WKWebViewConfiguration()
        cfg.allowsInlineMediaPlayback = true
        cfg.mediaTypesRequiringUserActionForPlayback = []
        cfg.allowsPictureInPictureMediaPlayback = true
        webView = WKWebView(frame: .zero, configuration: cfg)
        webView.allowsBackForwardNavigationGestures = true
        webView.uiDelegate = delegate
        observers.append(webView.observe(\.canGoBack, options: [.new]) { [weak self] w, _ in
            DispatchQueue.main.async { self?.canGoBack = w.canGoBack }
        })
        observers.append(webView.observe(\.canGoForward, options: [.new]) { [weak self] w, _ in
            DispatchQueue.main.async { self?.canGoForward = w.canGoForward }
        })
        observers.append(webView.observe(\.url, options: [.new]) { [weak self] w, _ in
            DispatchQueue.main.async { self?.address = w.url?.absoluteString ?? "" }
        })
        observers.append(webView.observe(\.estimatedProgress, options: [.new]) { [weak self] w, _ in
            DispatchQueue.main.async { self?.progress = w.estimatedProgress }
        })
        go(url)
    }

    func go(_ text: String) {
        var t = text.trimmingCharacters(in: .whitespaces)
        if t.isEmpty { return }
        if !t.lowercased().hasPrefix("http") { t = "https://" + t }
        if let u = URL(string: t) { webView.load(URLRequest(url: u)) }
    }
}

/// Keeps one live web page per site, so several sites can stay open at once.
final class WebManager {
    static let shared = WebManager()
    private var states: [UUID: WebState] = [:]

    func state(for site: Site) -> WebState {
        if let s = states[site.id] { return s }
        let s = WebState(url: site.url)
        states[site.id] = s
        return s
    }

    func forget(_ id: UUID) { states.removeValue(forKey: id) }
}

struct WebContainer: UIViewRepresentable {
    let webView: WKWebView
    func makeUIView(context: Context) -> WKWebView { webView }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

struct BrowserScreen: View {
    let site: Site
    @ObservedObject var state: WebState
    @State private var typed = ""
    @State private var scan: ScanResult?
    @State private var busy = ""
    @Environment(\.openURL) private var openURL

    init(site: Site) {
        self.site = site
        _state = ObservedObject(wrappedValue: WebManager.shared.state(for: site))
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Button { state.webView.goBack() } label: { Image(systemName: "chevron.left") }
                    .disabled(!state.canGoBack)
                Button { state.webView.goForward() } label: { Image(systemName: "chevron.right") }
                    .disabled(!state.canGoForward)
                TextField("Web address", text: $typed)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)
                    .keyboardType(.URL)
                    .submitLabel(.go)
                    .onSubmit { state.go(typed) }
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .background(Color(.tertiarySystemGroupedBackground))
                    .clipShape(Capsule())
                Button { state.webView.reload() } label: { Image(systemName: "arrow.clockwise") }
                Button {
                    if let u = state.webView.url { openURL(u) }
                } label: { Image(systemName: "safari") }
            }
            .padding(.horizontal, 12).padding(.vertical, 8)
            .tint(Theme.emerald)
            if state.progress < 1 {
                ProgressView(value: state.progress).tint(Theme.emerald)
            }
            if !site.isStream {
                HStack(spacing: 8) {
                    scanButton("Send matches to AI picks", Theme.emerald) { await Scanner.visible(state.webView) }
                    scanButton("Analyse all tabs", Theme.navy) { await Scanner.allTabs(state.webView) { busy = $0 } }
                }
                .padding(.horizontal, 12).padding(.bottom, 8)
                if !busy.isEmpty { Text(busy).font(.footnote).padding(.bottom, 6) }
            }
            WebContainer(webView: state.webView)
                .allowsHitTesting(busy.isEmpty)
        }
        .navigationTitle(site.name)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { typed = state.address }
        .onChange(of: state.address) { typed = $0 }
        .sheet(item: $scan) { PicksView(result: $0) }
    }

    private func scanButton(_ title: String, _ color: Color, _ run: @escaping @MainActor () async -> ScanResult) -> some View {
        Button {
            busy = "Reading page…"
            Task { @MainActor in
                let r = await run()
                busy = ""
                scan = r
            }
        } label: {
            Text(title).font(.footnote.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity).padding(.vertical, 10)
                .background(color).foregroundColor(.white).clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .disabled(!busy.isEmpty)
    }
}

struct SitesView: View {
    @EnvironmentObject var store: Store
    @State private var showAdd = false

    var body: some View {
        NavigationStack {
            List {
                Section("Betting sites") {
                    ForEach(store.data.sites.filter { !$0.isStream }) { s in row(s) }
                        .onDelete { remove($0, stream: false) }
                }
                Section("Live TV and scores") {
                    ForEach(store.data.sites.filter { $0.isStream }) { s in row(s) }
                        .onDelete { remove($0, stream: true) }
                }
                Section {
                    Text("Sites open inside BetHub and stay open while you switch between them. You log in on the site's own page, so BetHub never sees your betting password.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Sites")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { showAdd = true } label: { Image(systemName: "plus.circle.fill") }
                }
            }
            .sheet(isPresented: $showAdd) { AddSiteSheet(defaultStream: false) }
        }
    }

    private func row(_ s: Site) -> some View {
        NavigationLink {
            BrowserScreen(site: s)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: s.isStream ? "play.tv.fill" : "dollarsign.circle.fill")
                    .foregroundColor(s.isStream ? Theme.teal : Theme.emerald)
                    .font(.title3)
                VStack(alignment: .leading, spacing: 2) {
                    Text(s.name).fontWeight(.medium)
                    Text(s.url).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
            }
        }
    }

    private func remove(_ idx: IndexSet, stream: Bool) {
        let list = store.data.sites.filter { $0.isStream == stream }
        let ids = idx.map { list[$0].id }
        store.data.sites.removeAll { ids.contains($0.id) }
        ids.forEach { WebManager.shared.forget($0) }
    }
}

struct AddSiteSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let defaultStream: Bool
    @State private var name = ""
    @State private var url = "https://"
    @State private var isStream = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name (e.g. betPawa)", text: $name)
                    TextField("Web address", text: $url)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled(true)
                        .keyboardType(.URL)
                }
                Section {
                    Toggle("This is a live TV / score site", isOn: $isStream)
                        .tint(Theme.emerald)
                } footer: {
                    Text("Live TV sites show up in the Live tab so you can watch matches inside BetHub.")
                }
            }
            .navigationTitle(isStream ? "Add live TV site" : "Add site")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || url.count < 4)
                }
            }
            .onAppear {
                isStream = defaultStream
                if defaultStream && name.isEmpty { name = "Live TV: " }
            }
        }
        .presentationDetents([.medium])
    }

    private func save() {
        var n = name.trimmingCharacters(in: .whitespaces)
        if isStream && !n.lowercased().hasPrefix("live") { n = "Live TV: " + n }
        store.data.sites.append(Site(name: n, url: url.trimmingCharacters(in: .whitespaces), isStream: isStream))
        dismiss()
    }
}
