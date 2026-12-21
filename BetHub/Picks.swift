import SwiftUI
import WebKit

struct PageMatch: Identifiable {
    var id: String { (home + "|" + away).lowercased() }
    var home: String, away: String
    var odds: [Double]
    var live: Bool
}
struct Runner { var name: String; var odd: Double }
struct Outright: Identifiable { var id: String { title }; var title: String; var runners: [Runner] }
struct ScanResult: Identifiable {
    let id = UUID()
    var matches: [PageMatch] = []
    var outrights: [Outright] = []
    var note = ""
}

private func has(_ s: String, _ p: String) -> Bool { s.range(of: p, options: [.regularExpression, .caseInsensitive]) != nil }
private func lines(_ t: String) -> [String] {
    t.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
}
private func odd(_ s: String) -> Double? {
    guard has(s, "^\\d{1,3}[.,]\\d{2}$"), let v = Double(s.replacingOccurrences(of: ",", with: ".")), v >= 1.01, v <= 200 else { return nil }
    return v
}
private func isName(_ s: String) -> Bool {
    s.count >= 2 && s.count <= 45 && s.filter(\.isLetter).count >= 2 && !s.contains("|") && !s.contains(" / ")
    && !has(s, "^(\\+\\s?\\d+|live|home|away|draw|over|under|more|all|see all|football|soccer|1x2|odds|bet|add|loading\\.*|ht|ft|(1st|2nd)\\s*half)$")
    && !has(s, "\\d{1,2}:\\d{2}|^(today|tomorrow|(mon|tue|wed|thu|fri|sat|sun)\\b)|^\\d{1,2}[ /.-](jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec|\\d)")
}

enum PageParser {
    static func matches(_ text: String, live: Bool) -> [PageMatch] {
        let l = lines(text).filter { !has($0, "^[1x2]$") }
        var res: [PageMatch] = []
        var i = 0, lastEnd = -1
        while i + 2 < l.count {
            if let a = odd(l[i]), let b = odd(l[i+1]), let c = odd(l[i+2]) {
                var names: [String] = []
                var pair: (String, String)?
                var j = i - 1
                while j > lastEnd && i - j <= 8 && names.count < 2 {
                    let parts = l[j].replacingOccurrences(of: "\\s+(vs\\.?|v\\.?|-|–|—)\\s+", with: "\n", options: [.regularExpression, .caseInsensitive]).components(separatedBy: "\n")
                    if parts.count == 2 && isName(parts[0]) && isName(parts[1]) { pair = (parts[0], parts[1]); break }
                    if isName(l[j]) { names.append(l[j]) }
                    j -= 1
                }
                if pair == nil && names.count == 2 { pair = (names[1], names[0]) }
                if let p = pair {
                    res.append(PageMatch(home: p.0, away: p.1, odds: [a, b, c], live: live))
                    lastEnd = i + 2
                    i += 3
                    continue
                }
            }
            i += 1
        }
        return res
    }

    static func outrights(_ text: String) -> [Outright] {
        var res: [Outright] = []
        var title = "Outright market"
        var run: [Runner] = []
        var name: String?
        func flush() {
            if run.count >= 3 { res.append(Outright(title: title, runners: run)) }
            run = []
        }
        for s in lines(text) {
            if has(s, "^(upcoming|popular|live|outrights|log in|join now|show more|show less|see all|more|all|football)$") { continue }
            if has(s, "^\\d{1,5}[.,]\\d{1,2}$"), let n = name, let v = Double(s.replacingOccurrences(of: ",", with: ".")), v > 1 {
                run.append(Runner(name: n, odd: v))
                name = nil
            } else {
                if let n = name { flush(); title = n }
                name = s
            }
        }
        flush()
        return res
    }
}

@MainActor
enum Scanner {
    private static func js(_ w: WKWebView, _ code: String) async -> String {
        (try? await w.evaluateJavaScript(code)) as? String ?? ""
    }
    private static let text = "document.body ? document.body.innerText : ''"
    private static let scroll = "(function(){window.scrollBy(0,Math.max(500,innerHeight*0.85));var s=Math.round(scrollY);document.querySelectorAll('*').forEach(function(e){if(e!==document.body&&e!==document.documentElement&&e.scrollHeight>e.clientHeight+60){var o=getComputedStyle(e).overflowY;if(o==='auto'||o==='scroll'){e.scrollTop+=Math.max(400,e.clientHeight*0.85);s+=Math.round(e.scrollTop);}}});return String(s);})()"

    static func visible(_ w: WKWebView) async -> ScanResult {
        var r = ScanResult()
        r.matches = PageParser.matches(await js(w, text), live: false)
        return r
    }

    static func allTabs(_ w: WKWebView, progress: (String) -> Void) async -> ScanResult {
        var found: [String: PageMatch] = [:]
        var outs: [String: Outright] = [:]
        var missing: [String] = []
        for tab in ["Upcoming", "Popular", "Live", "Outrights"] {
            progress("Reading \(tab)…")
            let click = "(function(){window.scrollTo(0,0);var els=document.querySelectorAll('a,button,li,div,span,[role=tab]');for(var i=0;i<els.length;i++){var e=els[i];if((e.innerText||'').trim().toUpperCase()!=='\(tab.uppercased())')continue;var r=e.getBoundingClientRect();if(r.width<5||r.height<5||r.top>300)continue;e.click();return 'ok';}return 'no';})()"
            if await js(w, click) != "ok" { missing.append(tab); continue }
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            var last = "", same = 0
            for _ in 0..<25 {
                let t = await js(w, text)
                if tab == "Outrights" {
                    for o in PageParser.outrights(t) where o.runners.count >= (outs[o.title]?.runners.count ?? 0) { outs[o.title] = o }
                } else {
                    for m in PageParser.matches(t, live: tab == "Live") { found[m.id] = m }
                }
                let sig = await js(w, scroll)
                same = sig == last ? same + 1 : 0
                last = sig
                if same >= 2 { break }
                try? await Task.sleep(nanoseconds: 700_000_000)
            }
        }
        var r = ScanResult()
        r.matches = found.values.sorted { ($0.live ? 0 : 1, $0.home) < ($1.live ? 0 : 1, $1.home) }
        r.outrights = outs.values.sorted { $0.title < $1.title }
        if !missing.isEmpty { r.note = "Tabs not found: " + missing.joined(separator: ", ") }
        return r
    }
}

struct Team { var words: [Set<String>]; var played, scored, conceded, leagueAvg: Double }

enum FootballData {
    private struct Response: Decodable { let standings: [Group] }
    private struct Group: Decodable { let type: String; let table: [Row] }
    private struct Row: Decodable { let team: Info; let playedGames, goalsFor, goalsAgainst: Int }
    private struct Info: Decodable { let name: String?; let shortName: String? }

    static func words(_ s: String) -> Set<String> {
        let alias = ["man": "manchester", "utd": "united", "spurs": "tottenham"]
        let skip: Set<String> = ["fc", "cf", "afc", "sc", "ac", "as", "ss", "cd", "ud", "club", "de"]
        let parts = s.folding(options: .diacriticInsensitive, locale: nil).lowercased().split { !$0.isLetter && !$0.isNumber }
        return Set(parts.map { alias[String($0)] ?? String($0) }.filter { !skip.contains($0) })
    }

    static func teams(token: String) async -> [Team] {
        var res: [Team] = []
        for code in ["PL", "PD", "SA", "BL1", "FL1", "DED", "PPL", "ELC", "CL"] {
            var req = URLRequest(url: URL(string: "https://api.football-data.org/v4/competitions/\(code)/standings")!)
            req.setValue(token, forHTTPHeaderField: "X-Auth-Token")
            guard let (d, _) = try? await URLSession.shared.data(for: req),
                  let r = try? JSONDecoder().decode(Response.self, from: d) else { continue }
            let rows = r.standings.filter { $0.type == "TOTAL" }.flatMap { $0.table }
            let games = rows.reduce(0) { $0 + $1.playedGames }
            let avg = games > 0 ? Double(rows.reduce(0) { $0 + $1.goalsFor }) / Double(games) : 1.35
            for row in rows {
                let names = [row.team.name, row.team.shortName].compactMap { $0 }.map { words($0) }
                res.append(Team(words: names, played: Double(row.playedGames), scored: Double(row.goalsFor), conceded: Double(row.goalsAgainst), leagueAvg: avg))
            }
        }
        return res
    }

    static func find(_ name: String, _ teams: [Team]) -> Team? {
        if has(name, "women|\\bu ?(19|20|21|23)\\b|reserve|\\(w\\)") { return nil }
        let q = words(name)
        if q.isEmpty { return nil }
        let exact = teams.filter { $0.words.contains(q) }
        if let t = exact.first { return t }
        let part = teams.filter { t in t.words.contains { q.isSubset(of: $0) } }
        // only accept a partial name when it points to one club
        return Set(part.map { $0.words.first ?? [] }).count == 1 ? part.first : nil
    }

    static func predict(_ h: Team, _ a: Team) -> (p: [Double], score: String) {
        let avg = (h.leagueAvg + a.leagueAvg) / 2
        func ratio(_ g: Double, _ n: Double, _ ref: Double) -> Double { n > 0 ? (g / ref + 4) / (n + 4) : 1 }
        let lh = min(4.5, max(0.2, avg * 1.12 * ratio(h.scored, h.played, h.leagueAvg) * ratio(a.conceded, a.played, a.leagueAvg)))
        let la = min(4.5, max(0.2, avg * 0.88 * ratio(a.scored, a.played, a.leagueAvg) * ratio(h.conceded, h.played, h.leagueAvg)))
        func row(_ l: Double) -> [Double] {
            var p = [exp(-l)]
            for i in 1...8 { p.append(p[i-1] * l / Double(i)) }
            return p
        }
        let ph = row(lh), pa = row(la)
        var p = [0.0, 0.0, 0.0], best = 0.0, score = "0-0"
        for i in 0...8 {
            for j in 0...8 {
                let v = ph[i] * pa[j]
                p[i > j ? 0 : (i == j ? 1 : 2)] += v
                if v > best { best = v; score = "\(i)-\(j)" }
            }
        }
        let mass = p.reduce(0, +)
        return (p.map { $0 / mass }, score)
    }
}

struct PicksView: View {
    let result: ScanResult
    @Environment(\.dismiss) private var dismiss
    @AppStorage("footballDataKey") private var key = ""
    init(result: ScanResult) { self.result = result }

    @State private var teams: [Team] = []
    @State private var status = ""

    var body: some View {
        NavigationStack {
            List {
                Section {
                    SecureField("football-data.org token (free)", text: $key)
                        .textInputAutocapitalization(.never).autocorrectionDisabled(true)
                    Button("Predict") { Task { await load() } }.disabled(key.isEmpty)
                    if !status.isEmpty { Text(status).font(.footnote).foregroundStyle(.secondary) }
                    if !result.note.isEmpty { Text(result.note).font(.footnote).foregroundStyle(.secondary) }
                }
                Section("Matches (\(result.matches.count))") {
                    if result.matches.isEmpty { Text("No 1 / X / 2 odds found. Scroll until matches show, then try again.") }
                    ForEach(result.matches) { row($0) }
                }
                ForEach(result.outrights) { o in
                    let sum = o.runners.reduce(0) { $0 + 1 / $1.odd }
                    Section("\(o.title) · margin \(Int(((sum - 1) * 100).rounded()))%") {
                        ForEach(Array(o.runners.sorted { $0.odd < $1.odd }.prefix(5).enumerated()), id: \.offset) { _, r in
                            HStack { Text(r.name); Spacer(); Text(String(format: "%.2f · %.0f%%", r.odd, 100 / r.odd / sum)) }
                        }
                    }
                }
            }
            .navigationTitle("AI picks")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .task { if !key.isEmpty { await load() } }
        }
    }

    private func load() async {
        status = "Loading league tables…"
        teams = await FootballData.teams(token: key.trimmingCharacters(in: .whitespaces))
        status = teams.isEmpty ? "No tables loaded. Check the token, or wait a minute and try again." : "Estimates only. No model can beat the bookmaker reliably."
    }

    @ViewBuilder private func row(_ m: PageMatch) -> some View {
        let fair = m.odds.map { 1 / $0 }
        let total = fair.reduce(0, +)
        VStack(alignment: .leading, spacing: 4) {
            Text((m.live ? "LIVE · " : "") + "\(m.home) v \(m.away)").fontWeight(.semibold)
            Text("Odds " + m.odds.map { String(format: "%.2f", $0) }.joined(separator: " / ")).font(.caption)
            if let h = FootballData.find(m.home, teams), let a = FootballData.find(m.away, teams) {
                let r = FootballData.predict(h, a)
                Text("Model 1/X/2 " + r.p.map { "\(Int(($0 * 100).rounded()))%" }.joined(separator: " / ") + " · likely \(r.score)").font(.caption)
                if m.live {
                    Text("Pre-match estimate, ignores the current score").font(.caption).foregroundColor(Theme.gold)
                } else if let i = (0..<3).max(by: { r.p[$0] * m.odds[$0] < r.p[$1] * m.odds[$1] }), r.p[i] * m.odds[i] > 1.05 {
                    Text("Model sees value: \(["Home", "Draw", "Away"][i])").font(.caption).foregroundColor(Theme.emerald)
                }
            } else {
                Text("Site chances " + fair.map { "\(Int(($0 / total * 100).rounded()))%" }.joined(separator: " / ")).font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}
