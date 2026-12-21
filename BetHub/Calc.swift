import Foundation

enum Strategy: String, CaseIterable {
    case flat = "Flat"
    case fixedPct = "Fixed %"
    case kelly = "Quarter Kelly"
    case martingale = "Martingale"
    case dalembert = "D'Alembert"
    case fibonacci = "Fibonacci"
}

struct SimResult: Identifiable {
    var id: String { name }
    let name: String
    let avgFinal: Double
    let ruinPct: Double
    let profitPct: Double
}

enum Calc {
    private static let fact: [Double] = {
        var f: [Double] = [1]
        for i in 1...12 { f.append(f[i - 1] * Double(i)) }
        return f
    }()

    private static func poisson(_ k: Int, _ lambda: Double) -> Double {
        return exp(-lambda) * pow(lambda, Double(k)) / fact[k]
    }

    /// Chance (0...1) that the picked result (0 home, 1 draw, 2 away) is the final result.
    static func chance(pick: Int, homeGoals: Int, awayGoals: Int, minute: Int) -> Double {
        let rem = Double(max(0, 90 - minute)) / 90.0
        let lh = 1.45 * rem
        let la = 1.15 * rem
        var p = 0.0
        for i in 0...10 {
            for j in 0...10 {
                let pr = poisson(i, lh) * poisson(j, la)
                let h = homeGoals + i
                let a = awayGoals + j
                let r = h > a ? 0 : (h == a ? 1 : 2)
                if r == pick { p += pr }
            }
        }
        return min(1, max(0, p))
    }

    static func pickText(_ pick: Int, home: String, away: String) -> String {
        switch pick {
        case 0: return "\(home) win"
        case 1: return "Draw"
        default: return "\(away) win"
        }
    }

    /// Quarter Kelly capped at 3% of bankroll. Returns (edge %, stake).
    static func suggest(bankroll: Double, odds: Double, chance: Double) -> (edge: Double, stake: Double) {
        guard odds > 1, bankroll > 0 else { return (0, 0) }
        let edge = chance * odds - 1
        guard edge > 0 else { return (edge * 100, 0) }
        let k = edge / (odds - 1)
        let frac = min(k * 0.25, 0.03)
        return (edge * 100, bankroll * frac)
    }

    static func simulate(_ s: Strategy, bankroll: Double, odds: Double, p: Double,
                         bets: Int = 100, runs: Int = 400) -> SimResult {
        var total = 0.0
        var ruined = 0
        var profitable = 0
        let unit = bankroll * 0.01
        for _ in 0..<runs {
            var b = bankroll
            var mult = 1.0
            var dal = 1.0
            var fibA = 1.0
            var fibB = 1.0
            for _ in 0..<bets {
                if b < unit { break }
                var stake: Double
                switch s {
                case .flat: stake = unit * 2
                case .fixedPct: stake = b * 0.02
                case .kelly:
                    let k = (p * odds - 1) / (odds - 1)
                    stake = k > 0 ? b * min(k * 0.25, 0.03) : 0
                case .martingale: stake = unit * mult
                case .dalembert: stake = unit * dal
                case .fibonacci: stake = unit * fibA
                }
                stake = min(stake, b)
                if stake <= 0 { continue }
                if Double.random(in: 0..<1) < p {
                    b += stake * (odds - 1)
                    mult = 1; dal = max(1, dal - 1); fibA = 1; fibB = 1
                } else {
                    b -= stake
                    mult *= 2; dal += 1
                    let n = fibA + fibB
                    fibA = fibB
                    fibB = n
                }
            }
            total += b
            if b < unit { ruined += 1 }
            if b > bankroll { profitable += 1 }
        }
        return SimResult(name: s.rawValue,
                         avgFinal: total / Double(runs),
                         ruinPct: Double(ruined) / Double(runs) * 100,
                         profitPct: Double(profitable) / Double(runs) * 100)
    }
}
