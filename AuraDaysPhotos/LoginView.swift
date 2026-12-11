import SwiftUI

struct LoginView: View {
    @EnvironmentObject private var account: AuthStore
    @Environment(\.dismiss) private var dismiss
    var allowsGuest = false
    @State private var showServer = false
    @FocusState private var focus: Field?
    private enum Field: Hashable { case email, code }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                HStack {
                    Text("奥拉时光").font(.headline)
                    Spacer()
                    Button { showServer = true } label: { Image(systemName: "gearshape").frame(width: 44, height: 44) }
                        .accessibilityLabel("连接服务器")
                    if !allowsGuest { GlassIconButton(systemImage: "xmark", label: "关闭登录") { dismiss() } }
                }
                ZStack(alignment: .bottomLeading) {
                    Image("StationStory").resizable().scaledToFill()
                        .frame(height: 190).clipped()
                    LinearGradient(colors: [.clear, .black.opacity(0.5)], startPoint: .top, endPoint: .bottom)
                    Text("让值得记住的日子\n慢慢成为回忆").font(.title2.weight(.medium)).foregroundStyle(.white).padding(23)
                }.frame(height: 190).clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
                if let challenge = account.challenge { verification(challenge) }
                else { emailEntry }
                if let message = account.message {
                    Label(message, systemImage: "exclamationmark.circle").font(.subheadline).foregroundStyle(.red)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if allowsGuest {
                    Button("先在本机逛逛") {
                        UserDefaults.standard.set(true, forKey: "aura.welcomed.v5")
                        dismiss()
                    }.font(.subheadline).foregroundStyle(Aura.secondary).frame(maxWidth: .infinity).padding(.vertical, 10)
                }
                Text("首次验证邮箱将自动创建账号。当前照片与日子保存在本机，服务器接入后再提供跨设备功能。")
                    .font(.caption).foregroundStyle(Aura.secondary).lineSpacing(4)
            }.auraPage().padding(.vertical, 16)
        }
        .background(Color.white).preferredColorScheme(.light)
        .scrollDismissesKeyboard(.interactively)
        .onDisappear { account.resetFlow() }
        .onChange(of: account.session?.profileKey) { _, value in if value != nil { dismiss() } }
        .sheet(isPresented: $showServer) { ServerConnectionView() }
    }
    private var emailEntry: some View {
        VStack(alignment: .leading, spacing: 17) {
            Text("用邮箱，开启你的时光").font(.title2.bold())
            TextField("你的邮箱地址", text: $account.email)
                .keyboardType(.emailAddress).textContentType(.emailAddress)
                .textInputAutocapitalization(.never).autocorrectionDisabled().focused($focus, equals: .email)
                .padding(17).background(Aura.mist, in: RoundedRectangle(cornerRadius: 20))
            if account.mode == .demo {
                Label("本机体验模式 · 不会发送邮件", systemImage: "iphone").font(.caption).foregroundStyle(Aura.sea)
            }
            PrimaryButton(title: account.isWorking ? "正在获取…" : "获取验证码", icon: "envelope") {
                focus = nil
                Task { await account.requestCode() }
            }.disabled(account.isWorking || AuthValidation.email(account.email) == nil)
        }
    }
    private func verification(_ challenge: AuthChallenge) -> some View {
        VStack(alignment: .leading, spacing: 17) {
            Text("验证你的邮箱").font(.title2.bold())
            Text(challenge.email).font(.subheadline).foregroundStyle(Aura.secondary).textSelection(.enabled)
            TextField("6 位数字验证码", text: $account.code)
                .keyboardType(.numberPad).textContentType(.oneTimeCode).focused($focus, equals: .code)
                .font(.title2.monospacedDigit())
                .onChange(of: account.code) { _, value in account.code = AuthValidation.code(value) }
                .padding(17).background(Aura.mist, in: RoundedRectangle(cornerRadius: 20))
            if let code = challenge.demonstrationCode, account.mode == .demo {
                Button {
                    account.code = code
                    Haptics.tap()
                } label: {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("演示验证码 \(code)").font(.subheadline.weight(.semibold))
                        Text("点击填入。本机演示，不代表邮箱已经验证。").font(.caption)
                    }.foregroundStyle(Aura.sea).padding(14).frame(maxWidth: .infinity, alignment: .leading)
                        .background(Aura.sea.opacity(0.06), in: RoundedRectangle(cornerRadius: 18))
                }.buttonStyle(BounceButtonStyle())
            }
            PrimaryButton(title: account.isWorking ? "正在验证…" : "验证并继续", icon: "arrow.right") {
                focus = nil
                Task { await account.verify() }
            }.disabled(account.isWorking || account.code.count != 6)
            TimelineView(.periodic(from: .now, by: 1)) { context in
                let remaining = max(0, Int(ceil(challenge.resendAt.timeIntervalSince(context.date))))
                HStack {
                    Button("更换邮箱") { account.resetFlow(); focus = .email }
                    Spacer()
                    Button(remaining > 0 ? "\(remaining) 秒后重发" : "重新获取") { Task { await account.requestCode() } }
                        .disabled(remaining > 0 || account.isWorking)
                }.font(.subheadline).tint(Aura.sea)
            }
        }
    }
}

struct ServerConnectionView: View {
    @EnvironmentObject private var account: AuthStore
    @Environment(\.dismiss) private var dismiss
    @State private var address = ""
    @State private var error: String?
    var body: some View {
        NavigationStack {
            Form {
                Section("服务器地址") {
                    TextField("https://api.example.com/v1", text: $address)
                        .keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                    Text("填写服务器后，验证码请求会发往该地址。留空使用明确标注的本机演示流程。")
                        .font(.caption).foregroundStyle(Aura.secondary)
                }
                Section {
                    Text("服务器需实现邮箱验证码、会话刷新和注销接口。请求使用 HTTPS，生产模式不会自动退回演示登录。")
                        .font(.subheadline).foregroundStyle(Aura.secondary)
                }
                if let error { Text(error).foregroundStyle(.red) }
            }
            .scrollContentBackground(.hidden).background(Color.white).navigationTitle("连接服务器").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        do { try account.configureServer(address); dismiss() }
                        catch { self.error = error.localizedDescription }
                    }
                }
            }
            .onAppear { address = account.serverAddress }
        }
    }
}
