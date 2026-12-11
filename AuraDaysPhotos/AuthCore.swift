import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

enum AuthMode: String, Codable, Sendable { case demo, server }

struct AuthUser: Codable, Equatable, Sendable {
    var id: String
    var email: String
    var displayName: String
    var createdAt: Date
}

struct AuthSession: Codable, Equatable, Sendable {
    var user: AuthUser
    var accessToken: String
    var refreshToken: String
    var expiresAt: Date
    var mode: AuthMode
    var serverURL: String?
    var profileKey: String {
        let origin = serverURL ?? "local-demo"
        return Data("\(origin)|\(user.id)".utf8).base64EncodedString()
    }
    func isValid(at date: Date = Date()) -> Bool { !accessToken.isEmpty && expiresAt > date.addingTimeInterval(15) }
}

struct AuthChallenge: Equatable, Sendable {
    var id: String
    var email: String
    var expiresAt: Date
    var resendAt: Date
    var demonstrationCode: String?
}

enum AuthValidation {
    static func isOffline(_ error: Error) -> Bool {
        guard let error = error as? URLError else { return false }
        return [.notConnectedToInternet, .timedOut, .networkConnectionLost, .cannotFindHost, .cannotConnectToHost].contains(error.code)
    }
    static func email(_ value: String) -> String? {
        let value = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard value.utf8.count <= 254, !value.contains(where: { $0.isWhitespace }),
              let separator = value.firstIndex(of: "@"), value[..<separator].count <= 64,
              value.range(of: #"^[A-Z0-9.!#$%&'*+/=?^_`{|}~-]+@[A-Z0-9](?:[A-Z0-9-]*[A-Z0-9])?(?:\.[A-Z0-9](?:[A-Z0-9-]*[A-Z0-9])?)+$"#, options: [.regularExpression, .caseInsensitive]) != nil else { return nil }
        return value
    }
    static func code(_ value: String) -> String { String(value.filter { $0.isASCII && $0.isNumber }.prefix(6)) }
    static func serverURL(_ value: String) -> URL? {
        guard let url = URL(string: value.trimmingCharacters(in: .whitespacesAndNewlines)),
              url.scheme?.lowercased() == "https", let host = url.host, !host.isEmpty,
              url.user == nil, url.password == nil, url.query == nil, url.fragment == nil else { return nil }
        return url
    }
}

enum AuthFailure: LocalizedError, Equatable {
    case invalidEmail, invalidCode, expiredCode, invalidServer, rateLimited, rejected, noSession, corruptResponse
    case http(Int)
    var errorDescription: String? {
        switch self {
        case .invalidEmail: return "请输入完整有效的邮箱地址。"
        case .invalidCode: return "请输入邮件中的 6 位数字验证码。"
        case .expiredCode: return "验证码已过期，请重新获取。"
        case .invalidServer: return "请输入有效的 HTTPS 服务器地址。"
        case .rateLimited: return "请求过于频繁，请稍后再试。"
        case .rejected: return "验证码不正确或已失效，请检查后重试。"
        case .noSession: return "登录已过期，请重新验证邮箱。"
        case .corruptResponse: return "服务器返回的数据不完整，请稍后重试。"
        case .http(let status): return "服务暂时不可用（\(status)），请稍后再试。"
        }
    }
}

protocol AuthClient: Sendable {
    func requestCode(email: String) async throws -> AuthChallenge
    func verify(challenge: AuthChallenge, code: String) async throws -> AuthSession
    func refresh(_ session: AuthSession) async throws -> AuthSession
    func revoke(_ session: AuthSession) async throws
}

/// Explicit local preview. These credentials are never sent to the HTTP client.
actor DemoAuthClient: AuthClient {
    private struct Pending {
        var challenge: AuthChallenge
        var code: String
        var attempts = 0
    }
    private var pending: [String: Pending] = [:]
    private let now: @Sendable () -> Date
    init(now: @escaping @Sendable () -> Date = { Date() }) { self.now = now }

    func requestCode(email: String) async throws -> AuthChallenge {
        guard let email = AuthValidation.email(email) else { throw AuthFailure.invalidEmail }
        if let previous = pending[email], previous.challenge.resendAt > now() { throw AuthFailure.rateLimited }
        let code = String(format: "%06d", Int.random(in: 0...999999))
        let challenge = AuthChallenge(id: UUID().uuidString, email: email,
            expiresAt: now().addingTimeInterval(300), resendAt: now().addingTimeInterval(60), demonstrationCode: code)
        pending[email] = Pending(challenge: challenge, code: code)
        return challenge
    }
    func verify(challenge: AuthChallenge, code: String) async throws -> AuthSession {
        guard var value = pending[challenge.email], value.challenge.id == challenge.id else { throw AuthFailure.rejected }
        guard value.challenge.expiresAt > now() else { pending.removeValue(forKey: challenge.email); throw AuthFailure.expiredCode }
        guard value.attempts < 5 else { throw AuthFailure.rateLimited }
        guard value.code == code else {
            value.attempts += 1
            pending[challenge.email] = value
            throw AuthFailure.rejected
        }
        pending.removeValue(forKey: challenge.email)
        let user = AuthUser(id: "demo-" + Data(challenge.email.utf8).base64EncodedString(), email: challenge.email,
                            displayName: String(challenge.email.split(separator: "@")[0]), createdAt: now())
        return AuthSession(user: user, accessToken: UUID().uuidString, refreshToken: UUID().uuidString,
                           expiresAt: now().addingTimeInterval(86400 * 30), mode: .demo, serverURL: nil)
    }
    func refresh(_ session: AuthSession) async throws -> AuthSession {
        guard session.mode == .demo else { throw AuthFailure.noSession }
        var value = session
        value.expiresAt = now().addingTimeInterval(86400 * 30)
        return value
    }
    func revoke(_ session: AuthSession) async throws { }
}

/// Stateless redirect policy prevents an authentication request from following a redirect to another host.
private final class AuthRedirectPolicy: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

actor HTTPAuthClient: AuthClient {
    private let baseURL: URL
    private let session: URLSession
    init(baseURL: URL, session: URLSession? = nil) {
        self.baseURL = baseURL
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieStorage = nil
        configuration.urlCache = nil
        self.session = session ?? URLSession(configuration: configuration, delegate: AuthRedirectPolicy(), delegateQueue: nil)
    }
    private struct EmailRequest: Encodable { let email: String }
    private struct CodeRequest: Encodable { let email: String; let challengeId: String; let code: String }
    private struct TokenRequest: Encodable { let refreshToken: String }
    private struct ChallengeReply: Decodable { let challengeId: String; let expiresAt: Date; let resendAfterSeconds: Int }
    private struct SessionReply: Decodable {
        let user: AuthUser
        let accessToken: String
        let refreshToken: String
        let expiresAt: Date
    }

    func requestCode(email: String) async throws -> AuthChallenge {
        guard let email = AuthValidation.email(email) else { throw AuthFailure.invalidEmail }
        let data = try await post("auth/code/request", body: EmailRequest(email: email))
        let reply: ChallengeReply = try decode(data)
        guard !reply.challengeId.isEmpty, reply.expiresAt > Date(), (0...3600).contains(reply.resendAfterSeconds) else { throw AuthFailure.corruptResponse }
        return AuthChallenge(id: reply.challengeId, email: email, expiresAt: reply.expiresAt,
            resendAt: Date().addingTimeInterval(Double(reply.resendAfterSeconds)), demonstrationCode: nil)
    }
    func verify(challenge: AuthChallenge, code: String) async throws -> AuthSession {
        guard code.count == 6, AuthValidation.code(code) == code else { throw AuthFailure.invalidCode }
        guard challenge.expiresAt > Date() else { throw AuthFailure.expiredCode }
        let data = try await post("auth/code/verify", body: CodeRequest(email: challenge.email, challengeId: challenge.id, code: code))
        return try sessionReply(data, expectedEmail: challenge.email)
    }
    func refresh(_ session: AuthSession) async throws -> AuthSession {
        guard session.mode == .server, session.serverURL == baseURL.absoluteString else { throw AuthFailure.noSession }
        return try sessionReply(await post("auth/refresh", body: TokenRequest(refreshToken: session.refreshToken)), expectedEmail: session.user.email)
    }
    func revoke(_ session: AuthSession) async throws {
        guard session.mode == .server, session.serverURL == baseURL.absoluteString else { throw AuthFailure.noSession }
        _ = try await post("auth/logout", body: TokenRequest(refreshToken: session.refreshToken))
    }
    private func sessionReply(_ data: Data, expectedEmail: String) throws -> AuthSession {
        let reply: SessionReply = try decode(data)
        guard !reply.user.id.isEmpty, AuthValidation.email(reply.user.email) == expectedEmail,
              !reply.accessToken.isEmpty, !reply.refreshToken.isEmpty, reply.expiresAt > Date().addingTimeInterval(15) else { throw AuthFailure.corruptResponse }
        return AuthSession(user: reply.user, accessToken: reply.accessToken, refreshToken: reply.refreshToken,
                           expiresAt: reply.expiresAt, mode: .server, serverURL: baseURL.absoluteString)
    }
    private func decode<T: Decodable>(_ data: Data) throws -> T {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let text = try container.decode(String.self)
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let date = formatter.date(from: text) { return date }
            formatter.formatOptions = [.withInternetDateTime]
            guard let date = formatter.date(from: text) else { throw AuthFailure.corruptResponse }
            return date
        }
        do { return try decoder.decode(T.self, from: data) }
        catch { throw AuthFailure.corruptResponse }
    }
    private func post<T: Encodable>(_ route: String, body: T) async throws -> Data {
        guard AuthValidation.serverURL(baseURL.absoluteString) != nil else { throw AuthFailure.invalidServer }
        var request = URLRequest(url: baseURL.appendingPathComponent(route))
        request.httpMethod = "POST"
        request.timeoutInterval = 25
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(body)
        let (data, response) = try await session.data(for: request)
        try Task.checkCancellation()
        guard let response = response as? HTTPURLResponse else { throw AuthFailure.corruptResponse }
        switch response.statusCode {
        case 200...299: return data
        case 401, 403: throw AuthFailure.rejected
        case 410: throw AuthFailure.expiredCode
        case 429: throw AuthFailure.rateLimited
        default: throw AuthFailure.http(response.statusCode)
        }
    }
}
