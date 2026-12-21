import Foundation

struct Account: Codable {
    var username: String
    var salt: [UInt8]
    var hash: [UInt8]
}

struct Site: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var url: String
    var isStream: Bool
}

enum EntryKind: String, Codable {
    case stake
    case win
}

struct Entry: Codable, Identifiable {
    var id = UUID()
    var site: String
    var kind: EntryKind
    var amount: Double
    var date: Date
}

struct WatchedBet: Codable, Identifiable {
    var id = UUID()
    var home: String
    var away: String
    var pick: Int          // 0 = home wins, 1 = draw, 2 = away wins
    var odds: Double
    var stake: Double
    var site: String
    var homeGoals: Int = 0
    var awayGoals: Int = 0
    var minute: Int = 0
    var alerted: Bool = false
}

struct UserData: Codable {
    var sites: [Site]
    var entries: [Entry]
    var watched: [WatchedBet]
    var budget: Double
    var dailyLimit: Double
    var bankroll: Double
    var tgToken: String
    var tgChat: String
    var threshold: Double

    static func fresh() -> UserData {
        UserData(
            sites: [
                Site(name: "betPawa", url: "https://www.betpawa.ug", isStream: false),
                Site(name: "Fortebet", url: "https://www.fortebet.ug", isStream: false),
                Site(name: "1xBet", url: "https://1xbet.com", isStream: false),
                Site(name: "Live TV: Showmax (football)", url: "https://www.showmax.com/ug", isStream: true),
                Site(name: "Live scores: FotMob", url: "https://www.fotmob.com/", isStream: true)
            ],
            entries: [], watched: [],
            budget: 0, dailyLimit: 0, bankroll: 0,
            tgToken: "", tgChat: "", threshold: 25
        )
    }
}
