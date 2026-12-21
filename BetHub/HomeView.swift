import SwiftUI

struct HomeView: View {
    @EnvironmentObject var store: Store
    @State private var siteName = ""
    @State private var amount = ""
    @State private var warning: String?

    private var bettingSites: [Site] { store.data.sites.filter { !$0.isStream } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    header
                    summary
                    budgetCard
                    quickLog
                    perSite
                    NavigationLink {
                        HistoryView()
                    } label: {
                        HStack {
                            Image(systemName: "clock.arrow.circlepath")
                            Text("Bets history").fontWeight(.semibold)
                            Spacer()
                            Image(systemName: "chevron.right").foregroundStyle(.secondary)
                        }
                        .padding(16)
                        .background(Color(.secondarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
                .padding(16)
            }
            .background(Color(.systemGroupedBackground).ignoresSafeArea())
            .navigationTitle("Overview")
            .onAppear {
                if siteName.isEmpty { siteName = bettingSites.first?.name ?? "" }
                if let p = store.pendingStake { amount = String(Int(p.rounded())); store.pendingStake = nil }
            }
            .onChange(of: store.pendingStake) { p in
                if let p = p { amount = String(Int(p.rounded())); store.pendingStake = nil }
            }
            .alert("Limit warning", isPresented: Binding(get: { warning != nil }, set: { if !$0 { warning = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(warning ?? "")
            }
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Hello, \(store.user ?? "")").font(.title2.weight(.bold))
                Text("Here is where your money stands.").font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer()
        }
    }

    private var summary: some View {
        let ts = store.total(.stake, since: store.todayStart)
        let tw = store.total(.win, since: store.todayStart)
        let ms = store.total(.stake, since: store.monthStart)
        let mw = store.total(.win, since: store.monthStart)
        let net = mw - ms
        return VStack(spacing: 10) {
            HStack(spacing: 10) {
                StatTile(title: "Staked today", value: money(ts))
                StatTile(title: "Won today", value: money(tw), color: Theme.emerald)
            }
            HStack(spacing: 10) {
                StatTile(title: "Staked this month", value: money(ms))
                StatTile(title: "Won this month", value: money(mw), color: Theme.emerald)
            }
            StatTile(title: "Net this month", value: (net >= 0 ? "+" : "") + money(net),
                     color: net >= 0 ? Theme.emerald : Theme.danger)
        }
    }

    private var budgetCard: some View {
        let ms = store.total(.stake, since: store.monthStart)
        let ts = store.total(.stake, since: store.todayStart)
        return Card {
            VStack(alignment: .leading, spacing: 10) {
                Text("Limits").font(.headline)
                if store.data.budget > 0 {
                    let f = min(1, ms / store.data.budget)
                    ProgressView(value: f).tint(f >= 1 ? Theme.danger : Theme.emerald)
                    Text("Monthly budget: \(money(ms)) of \(money(store.data.budget))")
                        .font(.caption).foregroundStyle(.secondary)
                }
                if store.data.dailyLimit > 0 {
                    let f = min(1, ts / store.data.dailyLimit)
                    ProgressView(value: f).tint(f >= 1 ? Theme.danger : Theme.gold)
                    Text("Daily stake limit: \(money(ts)) of \(money(store.data.dailyLimit))")
                        .font(.caption).foregroundStyle(.secondary)
                }
                if store.data.budget <= 0 && store.data.dailyLimit <= 0 {
                    Text("Set a monthly budget and a daily stake limit in Settings. BetHub warns you when you pass them.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }

    private var quickLog: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Text("Quick log").font(.headline)
                Picker("Site", selection: $siteName) {
                    ForEach(bettingSites) { s in Text(s.name).tag(s.name) }
                }
                .pickerStyle(.menu)
                .tint(Theme.emerald)
                TextField("Amount", text: $amount)
                    .keyboardType(.decimalPad)
                    .padding(12)
                    .background(Color(.tertiarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                HStack(spacing: 10) {
                    Button("Log stake") { add(.stake) }
                        .buttonStyle(PrimaryButton(colors: [Theme.gold, Color.orange]))
                    Button("Log win") { add(.win) }
                        .buttonStyle(PrimaryButton())
                }
            }
        }
    }

    private var perSite: some View {
        let names = bettingSites.map { $0.name }
        return Card {
            VStack(alignment: .leading, spacing: 10) {
                Text("This month by site").font(.headline)
                ForEach(names, id: \.self) { n in
                    let s = store.total(.stake, since: store.monthStart, site: n)
                    let w = store.total(.win, since: store.monthStart, site: n)
                    HStack {
                        Text(n).fontWeight(.medium)
                        Spacer()
                        VStack(alignment: .trailing, spacing: 2) {
                            Text("Net \(w - s >= 0 ? "+" : "")\(money(w - s))")
                                .font(.subheadline.weight(.semibold))
                                .foregroundColor(w - s >= 0 ? Theme.emerald : Theme.danger)
                            Text("Staked \(money(s)) · Won \(money(w))")
                                .font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                    Divider()
                }
            }
        }
    }

    private func add(_ kind: EntryKind) {
        let v = Double(amount.replacingOccurrences(of: ",", with: "")) ?? 0
        guard v > 0, !siteName.isEmpty else { return }
        warning = store.log(site: siteName, kind: kind, amount: v)
        amount = ""
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }
}

struct HistoryView: View {
    @EnvironmentObject var store: Store
    @State private var month = Date()

    private var entries: [Entry] {
        let cal = Calendar.current
        return store.data.entries
            .filter { cal.isDate($0.date, equalTo: month, toGranularity: .month) }
            .sorted { $0.date > $1.date }
    }

    private var monthTitle: String {
        let f = DateFormatter()
        f.dateFormat = "LLLL yyyy"
        return f.string(from: month)
    }

    var body: some View {
        List {
            Section {
                HStack {
                    Button { month = Calendar.current.date(byAdding: .month, value: -1, to: month) ?? month } label: {
                        Image(systemName: "chevron.left")
                    }
                    Spacer()
                    Text(monthTitle).font(.headline)
                    Spacer()
                    Button { month = Calendar.current.date(byAdding: .month, value: 1, to: month) ?? month } label: {
                        Image(systemName: "chevron.right")
                    }
                }
                .buttonStyle(.borderless)
            }
            Section {
                if entries.isEmpty {
                    Text("Nothing logged this month.").foregroundStyle(.secondary)
                }
                ForEach(entries) { e in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(e.site).fontWeight(.medium)
                            Text(e.date.formatted(date: .abbreviated, time: .shortened))
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text((e.kind == .win ? "+" : "-") + money(e.amount))
                            .fontWeight(.semibold)
                            .foregroundColor(e.kind == .win ? Theme.emerald : Theme.danger)
                    }
                }
                .onDelete { idx in
                    let ids = idx.map { entries[$0].id }
                    store.data.entries.removeAll { ids.contains($0.id) }
                }
            }
        }
        .navigationTitle("Bets history")
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                if let url = csvURL() {
                    ShareLink(item: url) { Image(systemName: "square.and.arrow.up") }
                }
            }
        }
    }

    private func csvURL() -> URL? {
        var csv = "date,site,type,amount\n"
        let iso = ISO8601DateFormatter()
        for e in entries.reversed() {
            let site = e.site.replacingOccurrences(of: ",", with: " ")
            csv += "\(iso.string(from: e.date)),\(site),\(e.kind.rawValue),\(e.amount)\n"
        }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("BetHub-\(monthTitle).csv")
        do { try csv.write(to: url, atomically: true, encoding: .utf8); return url } catch { return nil }
    }
}
