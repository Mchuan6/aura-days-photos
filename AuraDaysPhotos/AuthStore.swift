import Foundation
import Combine

@MainActor
final class AuthStore: ObservableObject {
    @Published private(set) var session: AuthSession?
    @Published private(set) var challenge: AuthChallenge?
    @Published private(set) var isWorking = false
    @Published private(set) var isRestoring = true
    @Published private(set) var isOffline = false
    private var restorationInFlight = false
    @Published private(set) var serverAddress: String
    @Published var email = ""
    @Published var code = ""
    @Published var message: String?
    @Published var logoutNotice: String?
    private var operation = UUID()
    private var client: any AuthClient
    private let sessionKey = "aura.auth.session.v5"
    var mode: AuthMode { serverAddress.isEmpty ? .demo : .server }

    init() {
        let configured = UserDefaults.standard.string(forKey: "aura.api.server.v5")
            ?? Bundle.main.object(forInfoDictionaryKey: "AuraAPIBaseURL") as? String ?? ""
        serverAddress = configured
        if let url = AuthValidation.serverURL(configured) { client = HTTPAuthClient(baseURL: url) }
        else { client = DemoAuthClient() }
        let stored = KeychainStore.shared.read(sessionKey)
        if let data = stored.data(using: .utf8), let value = try? JSONDecoder().decode(AuthSession.self, from: data) {
            if (configured.isEmpty && value.mode == .demo) || (value.mode == .server && value.serverURL == configured) { session = value }
        }
    }
    func restore() async {
        guard !restorationInFlight else { return }
        restorationInFlight = true
        let id = operation
        defer { isRestoring = false; restorationInFlight = false }
        guard let session, !session.isValid() else { return }
        do {
            let refreshed = try await client.refresh(session)
            guard operation == id else { return }
            try persist(refreshed)
            isOffline = false
        } catch {
            guard operation == id else { return }
            if AuthValidation.isOffline(error) {
                isOffline = true
                return
            }
            self.session = nil
            isOffline = false
            KeychainStore.shared.delete(sessionKey)
            message = "登录状态已过期，请重新验证邮箱。"
        }
    }
    func requestCode() async {
        guard !isWorking else { return }
        guard let normalized = AuthValidation.email(email) else { message = AuthFailure.invalidEmail.localizedDescription; return }
        guard serverAddress.isEmpty || AuthValidation.serverURL(serverAddress) != nil else { message = AuthFailure.invalidServer.localizedDescription; return }
        let id = UUID()
        operation = id
        isWorking = true
        message = nil
        defer { if operation == id { isWorking = false } }
        do {
            let result = try await client.requestCode(email: normalized)
            try Task.checkCancellation()
            guard operation == id else { return }
            email = normalized
            challenge = result
            code = ""
            Haptics.tap()
        } catch {
            if operation == id && !Task.isCancelled { message = error.localizedDescription }
        }
    }
    func verify() async {
        guard !isWorking, let challenge else { return }
        guard code.count == 6 else { message = AuthFailure.invalidCode.localizedDescription; return }
        let id = UUID()
        operation = id
        isWorking = true
        message = nil
        defer { if operation == id { isWorking = false } }
        do {
            let result = try await client.verify(challenge: challenge, code: code)
            try Task.checkCancellation()
            guard operation == id else { return }
            try persist(result)
            isOffline = false
            self.challenge = nil
            self.code = ""
            UserDefaults.standard.set(true, forKey: "aura.welcomed.v5")
            Haptics.success()
        } catch {
            if operation == id && !Task.isCancelled { message = error.localizedDescription }
        }
    }
    func resetFlow() {
        operation = UUID()
        isWorking = false
        challenge = nil
        code = ""
        message = nil
    }
    func configureServer(_ value: String) throws {
        let value = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard value.isEmpty || AuthValidation.serverURL(value) != nil else { throw AuthFailure.invalidServer }
        guard session == nil else { throw AuthFailure.noSession }
        resetFlow()
        serverAddress = value.isEmpty ? "" : AuthValidation.serverURL(value)!.absoluteString
        UserDefaults.standard.set(serverAddress, forKey: "aura.api.server.v5")
        if let url = AuthValidation.serverURL(serverAddress) { client = HTTPAuthClient(baseURL: url) }
        else { client = DemoAuthClient() }
    }
    func signOut() async {
        guard !isWorking else { return }
        let previous = session
        resetFlow()
        guard KeychainStore.shared.delete(sessionKey) else {
            logoutNotice = "退出未完成，请解锁设备后重试。"
            return
        }
        session = nil
        isOffline = false
        if let previous {
            do { try await client.revoke(previous) }
            catch { logoutNotice = "本机已退出，服务器尚未确认注销。你可以在服务器后台撤销该设备会话。" }
        }
    }
    func rename(_ value: String) throws {
        guard var valueSession = session else { throw AuthFailure.noSession }
        let name = String(value.trimmingCharacters(in: .whitespacesAndNewlines).prefix(30))
        guard !name.isEmpty else { return }
        valueSession.user.displayName = name
        UserDefaults.standard.set(name, forKey: "aura.nickname.v5." + valueSession.profileKey)
        try persist(valueSession)
    }
    private func persist(_ incoming: AuthSession) throws {
        var value = incoming
        if let name = UserDefaults.standard.string(forKey: "aura.nickname.v5." + value.profileKey) { value.user.displayName = name }
        let data = try JSONEncoder().encode(value)
        guard let text = String(data: data, encoding: .utf8), KeychainStore.shared.save(text, for: sessionKey) else {
            throw CocoaError(.fileWriteNoPermission)
        }
        session = value
    }
}
