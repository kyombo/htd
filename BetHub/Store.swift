import Foundation
import SwiftUI
import CommonCrypto

@MainActor
final class Store: ObservableObject {
    @Published var user: String? = nil
    @Published var data = UserData.fresh() { didSet { save() } }
    @Published var selectedTab = 0
    @Published var pendingStake: Double? = nil

    private var accounts: [Account] = []

    private var dir: URL { FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0] }
    private var accountsURL: URL { dir.appendingPathComponent("accounts.json") }
    private func dataURL(_ u: String) -> URL { dir.appendingPathComponent("data_\(u.lowercased()).json") }

    init() {
        if let d = try? Data(contentsOf: accountsURL),
           let a = try? JSONDecoder().decode([Account].self, from: d) {
            accounts = a
        }
    }

    // MARK: accounts
    private static func pbkdf2(_ password: String, salt: [UInt8]) -> [UInt8] {
        let keyLen = 32
        var derived = [UInt8](repeating: 0, count: keyLen)
        _ = CCKeyDerivationPBKDF(CCPBKDFAlgorithm(kCCPBKDF2), password, password.utf8.count,
                                 salt, salt.count,
                                 CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), 100_000,
                                 &derived, keyLen)
        return derived
    }

    func register(username: String, password: String) -> String? {
        let u = username.trimmingCharacters(in: .whitespaces)
        guard u.count >= 3, u.count <= 20,
              u.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "_" }) else {
            return "Username must be 3 to 20 letters, numbers or _."
        }
        guard password.count >= 6 else { return "Password must be at least 6 characters." }
        if accounts.contains(where: { $0.username.lowercased() == u.lowercased() }) {
            return "That username is taken."
        }
        var salt = [UInt8](repeating: 0, count: 16)
        _ = SecRandomCopyBytes(kSecRandomDefault, salt.count, &salt)
        accounts.append(Account(username: u, salt: salt, hash: Store.pbkdf2(password, salt: salt)))
        if let d = try? JSONEncoder().encode(accounts) { try? d.write(to: accountsURL) }
        open(u, fresh: true)
        return nil
    }

    func login(username: String, password: String) -> String? {
        let u = username.trimmingCharacters(in: .whitespaces)
        guard let acc = accounts.first(where: { $0.username.lowercased() == u.lowercased() }) else {
            return "No account with that username."
        }
        guard Store.pbkdf2(password, salt: acc.salt) == acc.hash else { return "Wrong password." }
        open(acc.username, fresh: false)
        return nil
    }

    private func open(_ u: String, fresh: Bool) {
        UserDefaults.standard.set(u, forKey: "lastUser")
        user = u
        if !fresh, let d = try? Data(contentsOf: dataURL(u)),
           let loaded = try? JSONDecoder().decode(UserData.self, from: d) {
            data = loaded
        } else {
            data = UserData.fresh()
        }
        selectedTab = 0
    }

    func logout() {
        user = nil
        data = UserData.fresh()
    }

    private func save() {
        guard let u = user, let d = try? JSONEncoder().encode(data) else { return }
        try? d.write(to: dataURL(u))
    }

    // MARK: money helpers
    var todayStart: Date { Calendar.current.startOfDay(for: Date()) }
    var monthStart: Date {
        let c = Calendar.current
        return c.date(from: c.dateComponents([.year, .month], from: Date())) ?? Date()
    }

    func total(_ kind: EntryKind, since start: Date, site: String? = nil) -> Double {
        data.entries
            .filter { $0.kind == kind && $0.date >= start && (site == nil || $0.site == site) }
            .reduce(0) { $0 + $1.amount }
    }

    /// Adds an entry and returns a warning text when a limit is passed.
    func log(site: String, kind: EntryKind, amount: Double) -> String? {
        data.entries.append(Entry(site: site, kind: kind, amount: amount, date: Date()))
        guard kind == .stake else { return nil }
        var warn: [String] = []
        if data.dailyLimit > 0, total(.stake, since: todayStart) > data.dailyLimit {
            warn.append("You passed your daily stake limit of \(money(data.dailyLimit)).")
        }
        if data.budget > 0, total(.stake, since: monthStart) > data.budget {
            warn.append("You passed your monthly betting budget of \(money(data.budget)).")
        }
        return warn.isEmpty ? nil : warn.joined(separator: "\n")
    }

    // MARK: live watch alerts
    func evaluate(_ id: UUID) {
        guard let i = data.watched.firstIndex(where: { $0.id == id }) else { return }
        let b = data.watched[i]
        let c = Calc.chance(pick: b.pick, homeGoals: b.homeGoals, awayGoals: b.awayGoals, minute: b.minute) * 100
        if c < data.threshold && !b.alerted {
            data.watched[i].alerted = true
            let text = "BetHub alert: your bet on \(b.home) vs \(b.away) (\(Calc.pickText(b.pick, home: b.home, away: b.away))) looks risky. Score \(b.homeGoals)-\(b.awayGoals) at \(b.minute)'. Estimated win chance \(Int(c.rounded()))%. Check cash-out on \(b.site.isEmpty ? "your betting site" : b.site). Estimate only."
            let token = data.tgToken, chat = data.tgChat
            Task { _ = await Telegram.send(token: token, chat: chat, text: text) }
        } else if c > data.threshold + 5 && b.alerted {
            data.watched[i].alerted = false
        }
    }
}
