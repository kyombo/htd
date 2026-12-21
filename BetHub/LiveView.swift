import SwiftUI

struct LiveView: View {
    @EnvironmentObject var store: Store
    @State private var streamID: UUID?
    @State private var openSite: Site?
    @State private var showAddStream = false
    @State private var home = ""
    @State private var away = ""
    @State private var pick = 0
    @State private var odds: Double = 2
    @State private var stake: Double = 0
    @State private var siteName = ""
    @State private var tgStatus = ""

    private var streams: [Site] { store.data.sites.filter { $0.isStream } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    watchCard
                    addBetCard
                    alertsCard
                    watchedList
                    Text("Estimates only: BetHub cannot see red cards, injuries or who is pushing for a goal, and cash-out offers already include the bookmaker's margin. BetHub never places or cashes out a bet. 18+ only.")
                        .font(.caption2).foregroundStyle(.secondary)
                }
                .padding(16)
            }
            .background(Color(.systemGroupedBackground).ignoresSafeArea())
            .navigationTitle("Live watch")
            .onAppear { if streamID == nil { streamID = streams.first?.id } }
            .fullScreenCover(item: $openSite) { site in
                NavigationStack {
                    BrowserScreen(site: site)
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button("Close") { openSite = nil }
                            }
                        }
                }
                .tint(Theme.emerald)
            }
            .sheet(isPresented: $showAddStream) { AddSiteSheet(defaultStream: true) }
        }
    }

    private var watchCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Label("1  Watch live games here", systemImage: "play.tv.fill").font(.headline)
                if streams.isEmpty {
                    Text("No live TV site yet. Add one, for example SelectSport, with its web address.")
                        .font(.footnote).foregroundStyle(.secondary)
                } else {
                    Picker("Site", selection: $streamID) {
                        ForEach(streams) { s in Text(s.name).tag(Optional(s.id)) }
                    }
                    .pickerStyle(.menu).tint(Theme.emerald)
                }
                HStack(spacing: 10) {
                    Button("Watch here") {
                        if let s = streams.first(where: { $0.id == streamID }) { openSite = s }
                    }
                    .buttonStyle(PrimaryButton())
                    .disabled(streams.isEmpty)
                    Button("Add stream site") { showAddStream = true }
                        .buttonStyle(SoftButton())
                }
                Text("The site opens inside BetHub. Log in with your own account on the site. Use only sites that are legal to stream from where you are.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private var addBetCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Label("2  Add the bet you placed", systemImage: "ticket.fill").font(.headline)
                LabeledText(title: "Home team", text: $home)
                LabeledText(title: "Away team", text: $away)
                Picker("My bet", selection: $pick) {
                    Text("Home (1)").tag(0)
                    Text("Draw (X)").tag(1)
                    Text("Away (2)").tag(2)
                }
                .pickerStyle(.segmented)
                HStack(spacing: 10) {
                    NumField(title: "Odds I took", value: $odds)
                    NumField(title: "Stake (amount)", value: $stake)
                }
                LabeledText(title: "Site (optional)", text: $siteName)
                Button("Add bet") { addBet() }
                    .buttonStyle(PrimaryButton())
                    .disabled(home.trimmingCharacters(in: .whitespaces).isEmpty || away.trimmingCharacters(in: .whitespaces).isEmpty || odds <= 1)
            }
        }
    }

    private var alertsCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Label("3  Telegram alerts", systemImage: "bell.badge.fill").font(.headline)
                Text("Alert me when my win chance falls below \(Int(store.data.threshold))%")
                    .font(.subheadline)
                Slider(value: $store.data.threshold, in: 5...60, step: 1).tint(Theme.emerald)
                Button("Send test alert") {
                    Task {
                        tgStatus = await Telegram.send(token: store.data.tgToken, chat: store.data.tgChat,
                                                       text: "BetHub test alert. Your Telegram link works.")
                    }
                }
                .buttonStyle(SoftButton())
                if !tgStatus.isEmpty { Text(tgStatus).font(.caption).foregroundStyle(.secondary) }
                Text("Set your bot token and chat ID in Settings. While a match is on, update its score and minute below. BetHub re-estimates the chance and messages you when it drops under your line.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private var watchedList: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("My watched bets").font(.headline)
            if store.data.watched.isEmpty {
                Text("Add a bet, then keep its score and minute up to date.")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            ForEach($store.data.watched) { $bet in
                WatchedRow(bet: $bet, threshold: store.data.threshold,
                           onChange: { store.evaluate(bet.id) },
                           onRemove: { store.data.watched.removeAll { $0.id == bet.id } })
            }
        }
    }

    private func addBet() {
        store.data.watched.append(WatchedBet(home: home.trimmingCharacters(in: .whitespaces),
                                             away: away.trimmingCharacters(in: .whitespaces),
                                             pick: pick, odds: odds, stake: stake, site: siteName))
        home = ""; away = ""; stake = 0; siteName = ""
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
}

struct WatchedRow: View {
    @Binding var bet: WatchedBet
    let threshold: Double
    let onChange: () -> Void
    let onRemove: () -> Void

    var body: some View {
        let c = Calc.chance(pick: bet.pick, homeGoals: bet.homeGoals, awayGoals: bet.awayGoals, minute: bet.minute) * 100
        let low = c < threshold
        Card {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("\(bet.home) vs \(bet.away)").font(.headline)
                    Spacer()
                    Button(role: .destructive) { onRemove() } label: { Image(systemName: "trash") }
                        .buttonStyle(.borderless)
                }
                Text("\(Calc.pickText(bet.pick, home: bet.home, away: bet.away)) @ \(String(format: "%.2f", bet.odds)) · stake \(money(bet.stake))")
                    .font(.caption).foregroundStyle(.secondary)
                Stepper("\(bet.home): \(bet.homeGoals)", value: $bet.homeGoals, in: 0...20)
                    .onChange(of: bet.homeGoals) { _ in onChange() }
                Stepper("\(bet.away): \(bet.awayGoals)", value: $bet.awayGoals, in: 0...20)
                    .onChange(of: bet.awayGoals) { _ in onChange() }
                Stepper("Minute: \(bet.minute)'", value: $bet.minute, in: 0...90, step: 5)
                    .onChange(of: bet.minute) { _ in onChange() }
                HStack {
                    VStack(alignment: .leading) {
                        Text("Chance my bet wins").font(.caption).foregroundStyle(.secondary)
                        Text("\(Int(c.rounded()))%").font(.title2.weight(.bold))
                            .foregroundColor(low ? Theme.danger : Theme.emerald)
                    }
                    Spacer()
                    VStack(alignment: .trailing) {
                        Text("Rough fair value").font(.caption).foregroundStyle(.secondary)
                        Text(money(c / 100 * bet.odds * bet.stake)).font(.title3.weight(.semibold))
                    }
                }
                Text(low ? "Looks like losing. If your site offers cash-out, compare its offer with the fair value."
                         : "Still in a decent position.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
    }
}
