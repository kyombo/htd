import SwiftUI

struct StakesView: View {
    @EnvironmentObject var store: Store
    @State private var bankroll: Double = 0
    @State private var odds: Double = 2
    @State private var chancePct: Double = 50
    @State private var results: [SimResult] = []

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    inputs
                    suggestion
                    sims
                    Text("No staking system can beat the bookmaker's margin; it only manages risk. The win chance is YOUR estimate, so the suggestion is only as good as that number.")
                        .font(.caption2).foregroundStyle(.secondary)
                }
                .padding(16)
            }
            .background(Color(.systemGroupedBackground).ignoresSafeArea())
            .navigationTitle("AI stakes")
            .onAppear { if bankroll == 0 { bankroll = store.data.bankroll } }
        }
    }

    private var inputs: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Text("Your numbers").font(.headline)
                NumField(title: "Bankroll", value: $bankroll)
                HStack(spacing: 10) {
                    NumField(title: "Odds", value: $odds)
                    NumField(title: "My win chance %", value: $chancePct)
                }
            }
        }
    }

    private var suggestion: some View {
        let p = min(max(chancePct / 100, 0), 1)
        var s = Calc.suggest(bankroll: bankroll, odds: odds, chance: p)
        var note = ""
        if s.stake > 0 {
            if store.data.dailyLimit > 0 {
                let left = max(0, store.data.dailyLimit - store.total(.stake, since: store.todayStart))
                if s.stake > left { s.stake = left; note += " Capped by your daily limit." }
            }
            if store.data.budget > 0 {
                let left = max(0, store.data.budget - store.total(.stake, since: store.monthStart))
                if s.stake > left { s.stake = left; note += " Capped by your monthly budget." }
            }
        }
        return Card {
            VStack(alignment: .leading, spacing: 10) {
                Text("Suggested stake").font(.headline)
                if s.stake > 0 {
                    Text(money(s.stake)).font(.system(size: 34, weight: .heavy, design: .rounded)).foregroundColor(Theme.emerald)
                    Text("Edge: \(String(format: "%.1f", s.edge))%. Quarter Kelly, capped at 3% of bankroll.\(note)")
                        .font(.footnote).foregroundStyle(.secondary)
                    Button("Use stake in Quick log") {
                        store.pendingStake = s.stake
                        store.selectedTab = 0
                    }
                    .buttonStyle(PrimaryButton())
                } else {
                    Text("0").font(.system(size: 34, weight: .heavy, design: .rounded)).foregroundColor(Theme.danger)
                    Text(bankroll <= 0 || odds <= 1 ? "Enter your bankroll and odds."
                         : "No edge: odds times your chance is not above 1, so the safest stake is 0.\(note)")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
        }
    }

    private var sims: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                Text("Staking systems compared").font(.headline)
                Text("100 bets, 400 simulated runs each, using your odds and chance.")
                    .font(.caption).foregroundStyle(.secondary)
                Button("Run simulation") {
                    let p = min(max(chancePct / 100, 0.001), 0.999)
                    guard bankroll > 0, odds > 1 else { return }
                    results = Strategy.allCases.map { Calc.simulate($0, bankroll: bankroll, odds: odds, p: p) }
                }
                .buttonStyle(SoftButton())
                ForEach(results) { r in
                    HStack {
                        Text(r.name).fontWeight(.medium)
                        Spacer()
                        VStack(alignment: .trailing, spacing: 2) {
                            Text("Avg end: \(money(r.avgFinal))").font(.subheadline.weight(.semibold))
                            Text("Ruined \(Int(r.ruinPct.rounded()))% · In profit \(Int(r.profitPct.rounded()))%")
                                .font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                    Divider()
                }
            }
        }
    }
}
