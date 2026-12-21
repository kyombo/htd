import Foundation

enum Telegram {
    static func send(token: String, chat: String, text: String) async -> String {
        guard !token.isEmpty, !chat.isEmpty,
              let url = URL(string: "https://api.telegram.org/bot\(token)/sendMessage") else {
            return "Add your bot token and chat ID in Settings first."
        }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try? JSONSerialization.data(withJSONObject: ["chat_id": chat, "text": text])
        do {
            let (d, r) = try await URLSession.shared.data(for: req)
            if (r as? HTTPURLResponse)?.statusCode == 200 { return "Sent" }
            return "Telegram said: " + (String(data: d, encoding: .utf8) ?? "error")
        } catch {
            return error.localizedDescription
        }
    }

    /// Reads the chat ID of the last message sent to the bot (press Start on the bot first).
    static func findChat(token: String) async -> String? {
        guard !token.isEmpty, let url = URL(string: "https://api.telegram.org/bot\(token)/getUpdates") else { return nil }
        guard let (d, _) = try? await URLSession.shared.data(from: url),
              let obj = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
              let result = obj["result"] as? [[String: Any]] else { return nil }
        for item in result.reversed() {
            if let msg = item["message"] as? [String: Any],
               let chat = msg["chat"] as? [String: Any],
               let id = chat["id"] {
                return "\(id)"
            }
        }
        return nil
    }
}
