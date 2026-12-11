import XCTest
@testable import AuraCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

// All mutations are protected by the lock; this test clock is shared by a synchronous @Sendable closure.
private final class ManualClock: @unchecked Sendable {
    private let lock = NSLock()
    private var value = Date()
    func now() -> Date { lock.lock(); defer { lock.unlock() }; return value }
    func advance(_ interval: TimeInterval) { lock.lock(); defer { lock.unlock() }; value.addTimeInterval(interval) }
}

final class AuthTests: XCTestCase {
    func testOnlyTransportFailuresPermitOfflineLocalBrowsing() {
        XCTAssertTrue(AuthValidation.isOffline(URLError(.notConnectedToInternet)))
        XCTAssertFalse(AuthValidation.isOffline(AuthFailure.rejected))
        XCTAssertFalse(AuthValidation.isOffline(AuthFailure.http(401)))
        XCTAssertFalse(AuthValidation.isOffline(URLError(.serverCertificateUntrusted)))
    }
    func testEmailAndCodeValidation() {
        XCTAssertEqual(AuthValidation.email("  Hello+days@Example.COM\n"), "hello+days@example.com")
        for value in ["", "hello", "hello@", "hello@example", "a b@example.com", "a@@example.com"] { XCTAssertNil(AuthValidation.email(value)) }
        XCTAssertEqual(AuthValidation.code("a１２3-4 56789"), "345678")
    }
    func testServerConfigurationRejectsInsecureOrAmbiguousURLs() {
        XCTAssertNotNil(AuthValidation.serverURL("https://api.example.com/v1"))
        for url in ["http://example.com", "https://user:password@example.com", "https://example.com?a=1", "https://example.com/#key", "not-a-url"] {
            XCTAssertNil(AuthValidation.serverURL(url))
        }
    }
    func testDemoCodeIsBoundToChallengeAndConsumed() async throws {
        let client = DemoAuthClient()
        let challenge = try await client.requestCode(email: "a@example.com")
        let code = try XCTUnwrap(challenge.demonstrationCode)
        XCTAssertEqual(code.count, 6)
        var forged = challenge
        forged.id = UUID().uuidString
        do { _ = try await client.verify(challenge: forged, code: code); XCTFail("A forged challenge was accepted") }
        catch { XCTAssertEqual(error as? AuthFailure, .rejected) }
        let session = try await client.verify(challenge: challenge, code: code)
        XCTAssertEqual(session.mode, .demo)
        XCTAssertEqual(session.user.email, "a@example.com")
        XCTAssertTrue(session.isValid())
        do { _ = try await client.verify(challenge: challenge, code: code); XCTFail("A consumed challenge was replayed") }
        catch { XCTAssertEqual(error as? AuthFailure, .rejected) }
    }
    func testDemoResendCooldownAndExpiration() async throws {
        let clock = ManualClock()
        let client = DemoAuthClient(now: { clock.now() })
        let first = try await client.requestCode(email: "a@example.com")
        do { _ = try await client.requestCode(email: "a@example.com"); XCTFail("Cooldown was bypassed") }
        catch { XCTAssertEqual(error as? AuthFailure, .rateLimited) }
        clock.advance(301)
        do { _ = try await client.verify(challenge: first, code: first.demonstrationCode!); XCTFail("Expired code accepted") }
        catch { XCTAssertEqual(error as? AuthFailure, .expiredCode) }
        let next = try await client.requestCode(email: "a@example.com")
        XCTAssertNotEqual(first.id, next.id)
    }
    func testDemoAttemptLimitAndStableAccountID() async throws {
        let clock = ManualClock()
        let client = DemoAuthClient(now: { clock.now() })
        let challenge = try await client.requestCode(email: "a@example.com")
        let wrong = challenge.demonstrationCode == "111111" ? "222222" : "111111"
        for _ in 0..<5 {
            do { _ = try await client.verify(challenge: challenge, code: wrong); XCTFail("Incorrect code accepted") }
            catch { XCTAssertEqual(error as? AuthFailure, .rejected) }
        }
        do { _ = try await client.verify(challenge: challenge, code: challenge.demonstrationCode!); XCTFail("Attempt limit bypassed") }
        catch { XCTAssertEqual(error as? AuthFailure, .rateLimited) }
        clock.advance(61)
        let next = try await client.requestCode(email: "a@example.com")
        let account = try await client.verify(challenge: next, code: next.demonstrationCode!)
        let otherClient = DemoAuthClient()
        let other = try await otherClient.requestCode(email: "a@example.com")
        let same = try await otherClient.verify(challenge: other, code: other.demonstrationCode!)
        XCTAssertEqual(account.user.id, same.user.id)
    }
    func testSessionIsScopedToServerAndDemoCannotRefreshOnServer() async throws {
        let demo = DemoAuthClient()
        let challenge = try await demo.requestCode(email: "a@example.com")
        let session = try await demo.verify(challenge: challenge, code: challenge.demonstrationCode!)
        let client = HTTPAuthClient(baseURL: URL(string: "https://example.com")!)
        do { _ = try await client.refresh(session); XCTFail("Demo credentials were forwarded to production") }
        catch { XCTAssertEqual(error as? AuthFailure, .noSession) }
        var other = session
        other.serverURL = "https://other.example.com"
        other.mode = .server
        XCTAssertNotEqual(other.profileKey, session.profileKey)
        XCTAssertFalse(session.isValid(at: session.expiresAt))
    }
}

private final class AuthURLProtocol: URLProtocol {
    // XCTest runs this class's cases serially. Handlers are installed before a URLSession starts.
    static var handler: ((URLRequest) throws -> (Int, Data))?
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        do {
            let (status, data) = try Self.handler!(request)
            let response = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: ["Content-Type": "application/json"])!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch { client?.urlProtocol(self, didFailWithError: error) }
    }
    override func stopLoading() { }
}

final class HTTPAuthTests: XCTestCase {
    private func client() -> HTTPAuthClient {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [AuthURLProtocol.self]
        return HTTPAuthClient(baseURL: URL(string: "https://unit.example/v1")!, session: URLSession(configuration: configuration))
    }
    func testChallengeUsesRealEndpointAndNeverReturnsDemoCode() async throws {
        AuthURLProtocol.handler = { request in
            XCTAssertEqual(request.url?.path, "/v1/auth/code/request")
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
            return (200, Data(#"{"challengeId":"c-123","expiresAt":"2099-01-01T00:00:00Z","resendAfterSeconds":60,"demonstrationCode":"123456"}"#.utf8))
        }
        let challenge = try await client().requestCode(email: "a@example.com")
        XCTAssertEqual(challenge.id, "c-123")
        XCTAssertNil(challenge.demonstrationCode)
    }
    func testVerificationReturnsServerSession() async throws {
        AuthURLProtocol.handler = { request in
            XCTAssertEqual(request.url?.path, "/v1/auth/code/verify")
            return (200, Data(#"{"accessToken":"access","refreshToken":"refresh","expiresAt":"2099-01-01T00:00:00.123Z","user":{"id":"user-1","email":"a@example.com","displayName":"Aura","createdAt":"2026-01-01T00:00:00Z"}}"#.utf8))
        }
        let challenge = AuthChallenge(id: "challenge", email: "a@example.com", expiresAt: Date().addingTimeInterval(300), resendAt: Date(), demonstrationCode: nil)
        let session = try await client().verify(challenge: challenge, code: "123456")
        XCTAssertEqual(session.mode, .server)
        XCTAssertEqual(session.serverURL, "https://unit.example/v1")
        XCTAssertEqual(session.user.id, "user-1")
    }
    func testFailureNeverFallsBackToDemoOrLeaksBody() async throws {
        AuthURLProtocol.handler = { _ in (429, Data("sensitive-server-body".utf8)) }
        do { _ = try await client().requestCode(email: "a@example.com"); XCTFail("Failed request succeeded") }
        catch {
            XCTAssertEqual(error as? AuthFailure, .rateLimited)
            XCTAssertFalse(error.localizedDescription.contains("sensitive"))
        }
    }
    func testMalformedAndRedirectResponsesFailClosed() async throws {
        AuthURLProtocol.handler = { _ in (200, Data("{}".utf8)) }
        do { _ = try await client().requestCode(email: "a@example.com"); XCTFail("Malformed response accepted") }
        catch { XCTAssertEqual(error as? AuthFailure, .corruptResponse) }
        AuthURLProtocol.handler = { _ in (302, Data()) }
        do { _ = try await client().requestCode(email: "a@example.com"); XCTFail("Redirect accepted") }
        catch { XCTAssertEqual(error as? AuthFailure, .http(302)) }
    }
}
