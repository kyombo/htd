import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var store: Store
    @State private var status = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Account") {
                    HStack {
                        Text("Signed in as")
                        Spacer()
                        Text(store.user ?? "").foregroundStyle(.secondary)
                    }
                    Button("Sign out", role: .destructive) { store.logout() }
                }
                Section {
                    numberRow("Monthly betting budget", $store.data.budget)
                    numberRow("Daily stake limit", $store.data.dailyLimit)
                    numberRow("Bankroll (for stakes)", $store.data.bankroll)
                } header: {
                    Text("Limits")
                } footer: {
                    Text("Use 0 for no limit. BetHub warns you when you pass a limit.")
                }
                Section {
                    SecureField("Bot token (from @BotFather)", text: $store.data.tgToken)
                        .textInputAutocapitalization(.never).autocorrectionDisabled(true)
                    TextField("Chat ID", text: $store.data.tgChat)
                        .textInputAutocapitalization(.never).keyboardType(.numbersAndPunctuation)
                    Button("Find my chat ID") {
                        Task {
                            if let id = await Telegram.findChat(token: store.data.tgToken) {
                                store.data.tgChat = id
                                status = "Chat ID found."
                            } else {
                                status = "Not found. Open your bot in Telegram, press Start, send it any message, then try again."
                            }
                        }
                    }
                    Button("Send test message") {
                        Task {
                            status = await Telegram.send(token: store.data.tgToken, chat: store.data.tgChat,
                                                         text: "BetHub test message.")
                        }
                    }
                    if !status.isEmpty { Text(status).font(.footnote).foregroundStyle(.secondary) }
                } header: {
                    Text("Telegram alerts")
                } footer: {
                    Text("Create a bot with @BotFather, paste its token, press Start on your bot, then tap Find my chat ID.")
                }
                Section("About") {
                    Text("BetHub keeps your records on this iPhone. It does not place bets for you. 18+ only. Bet only what you can afford to lose.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Settings")
        }
    }

    private func numberRow(_ title: String, _ value: Binding<Double>) -> some View {
        HStack {
            Text(title)
            Spacer()
            TextField("0", value: value, format: .number)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: 140)
        }
    }
}
