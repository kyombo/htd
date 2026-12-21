import SwiftUI

struct LoginView: View {
    @EnvironmentObject var store: Store
    @State private var creating = false
    @State private var username = UserDefaults.standard.string(forKey: "lastUser") ?? ""
    @State private var password = ""
    @State private var confirm = ""
    @State private var showPw = false
    @State private var error: String?
    @State private var drift = false

    var body: some View {
        ZStack {
            LinearGradient(colors: [Theme.navy, Theme.deep, Theme.emerald.opacity(0.85)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
                .ignoresSafeArea()
            Circle().fill(Theme.emerald.opacity(0.28)).frame(width: 320, height: 320)
                .blur(radius: 60).offset(x: drift ? 110 : -110, y: -250)
            Circle().fill(Theme.gold.opacity(0.20)).frame(width: 260, height: 260)
                .blur(radius: 60).offset(x: drift ? -120 : 120, y: 290)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 26) {
                    logo
                    VStack(spacing: 8) {
                        Text("BetHub")
                            .font(.system(size: 40, weight: .heavy, design: .rounded))
                            .foregroundColor(.white)
                        Text("All your betting sites.\nOne smart, safe place.")
                            .font(.system(size: 17, weight: .medium, design: .rounded))
                            .multilineTextAlignment(.center)
                            .foregroundColor(.white.opacity(0.75))
                    }
                    card
                    Text("18+ only. Bet only what you can afford to lose.\nBetHub never places bets for you.")
                        .font(.footnote)
                        .multilineTextAlignment(.center)
                        .foregroundColor(.white.opacity(0.55))
                        .padding(.bottom, 30)
                }
                .padding(.horizontal, 22)
                .padding(.top, 56)
            }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            withAnimation(.easeInOut(duration: 7).repeatForever(autoreverses: true)) { drift = true }
        }
    }

    private var logo: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(LinearGradient(colors: [Theme.emerald, Theme.teal], startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 92, height: 92)
                .shadow(color: Theme.emerald.opacity(0.5), radius: 20, x: 0, y: 10)
            Image(systemName: "chart.line.uptrend.xyaxis")
                .font(.system(size: 42, weight: .bold))
                .foregroundColor(.white)
        }
    }

    private var card: some View {
        VStack(spacing: 16) {
            HStack(spacing: 0) {
                tab("Sign in", active: !creating) { creating = false; error = nil }
                tab("Create account", active: creating) { creating = true; error = nil }
            }
            .padding(4)
            .background(Color.white.opacity(0.08))
            .clipShape(Capsule())

            field(icon: "person.fill") {
                TextField("", text: $username, prompt: Text("Username").foregroundColor(.white.opacity(0.45)))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)
            }

            field(icon: "lock.fill") {
                Group {
                    if showPw {
                        TextField("", text: $password, prompt: Text("Password").foregroundColor(.white.opacity(0.45)))
                    } else {
                        SecureField("", text: $password, prompt: Text("Password").foregroundColor(.white.opacity(0.45)))
                    }
                }
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled(true)
                Button { showPw.toggle() } label: {
                    Image(systemName: showPw ? "eye.slash.fill" : "eye.fill").foregroundColor(.white.opacity(0.55))
                }
            }

            if creating {
                field(icon: "checkmark.shield.fill") {
                    SecureField("", text: $confirm, prompt: Text("Repeat password").foregroundColor(.white.opacity(0.45)))
                        .textInputAutocapitalization(.never)
                }
            }

            if let error = error {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.circle.fill")
                    Text(error).font(.footnote)
                    Spacer(minLength: 0)
                }
                .foregroundColor(Color(red: 1, green: 0.55, blue: 0.55))
            }

            Button(action: submit) {
                Text(creating ? "Create my account" : "Sign in")
            }
            .buttonStyle(PrimaryButton())
            .padding(.top, 4)

            Text(creating ? "Your data stays on this iPhone. Every account has its own private data."
                          : "Welcome back. Your sites, bets and limits are waiting.")
                .font(.footnote)
                .multilineTextAlignment(.center)
                .foregroundColor(.white.opacity(0.6))
        }
        .padding(20)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).stroke(Color.white.opacity(0.15), lineWidth: 1))
    }

    private func tab(_ title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(active ? .white : .white.opacity(0.6))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(active ? AnyView(LinearGradient(colors: [Theme.emerald, Theme.teal], startPoint: .leading, endPoint: .trailing)) : AnyView(Color.clear))
                .clipShape(Capsule())
        }
    }

    private func field<C: View>(icon: String, @ViewBuilder content: () -> C) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon).foregroundColor(Theme.emerald).frame(width: 22)
            content().foregroundColor(.white)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 14)
        .background(Color.white.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func submit() {
        error = nil
        let generator = UINotificationFeedbackGenerator()
        if creating {
            guard password == confirm else {
                error = "The two passwords do not match."
                generator.notificationOccurred(.error)
                return
            }
            error = store.register(username: username, password: password)
        } else {
            error = store.login(username: username, password: password)
        }
        generator.notificationOccurred(error == nil ? .success : .error)
    }
}
