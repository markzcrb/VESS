import Foundation
import Testing
@testable import VESS

/// Answers requests in order and records them.
nonisolated final class ScriptedTransport: HTTPTransport, @unchecked Sendable {
    private let lock = NSLock()
    private var replies: [(Int, String)]
    private(set) var requests: [URLRequest] = []

    init(_ replies: [(Int, String)]) { self.replies = replies }

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let reply: (Int, String) = lock.withLock {
            requests.append(request)
            return replies.isEmpty ? (500, "{}") : replies.removeFirst()
        }
        let response = HTTPURLResponse(url: request.url!, statusCode: reply.0, httpVersion: nil, headerFields: nil)!
        return (Data(reply.1.utf8), response)
    }

    var paths: [String] { lock.withLock { requests.compactMap { $0.url?.path() } } }
}

@MainActor
@Suite("Account and backend")
struct AccountTests {
    private let config = SupabaseConfig(url: URL(string: "https://example.supabase.co")!, publishableKey: "pk", appleSignInEnabled: false)

    private func sessionJSON(access: String = "a1", refresh: String = "r1", expiresAt: Double) -> String {
        #"{"access_token":"\#(access)","refresh_token":"\#(refresh)","expires_in":3600,"expires_at":\#(expiresAt),"token_type":"bearer","user":{"id":"u1","email":"mark@example.com","app_metadata":{"provider":"email"}}}"#
    }

    @Test("GoTrue's session decodes; expires_at wins over expires_in; Apple's hidden email may be missing")
    func decodeSession() throws {
        let now = Date(timeIntervalSince1970: 1_000_000)
        let session = try AuthClient.decodeSession(Data(sessionJSON(expiresAt: 1_003_600).utf8), now: now)
        #expect(session.accessToken == "a1" && session.refreshToken == "r1" && session.userID == "u1")
        #expect(session.expiresAt == Date(timeIntervalSince1970: 1_003_600))
        #expect(session.email == "mark@example.com" && session.provider == "email")

        let apple = #"{"access_token":"a","refresh_token":"r","expires_in":60,"user":{"id":"u2","email":"","app_metadata":{"provider":"apple"}}}"#
        let decoded = try AuthClient.decodeSession(Data(apple.utf8), now: now)
        #expect(decoded.expiresAt == now.addingTimeInterval(60) && decoded.email == nil && decoded.provider == "apple")
        #expect(throws: BackendError.invalidResponse) { try AuthClient.decodeSession(Data("{}".utf8), now: now) }
    }

    @Test("A session is refreshed a minute before it expires")
    func refreshMargin() {
        let now = Date(timeIntervalSince1970: 1_000_000)
        let session = AuthSession(accessToken: "a", refreshToken: "r", expiresAt: now.addingTimeInterval(61), userID: "u", email: nil, provider: "email")
        #expect(!session.needsRefresh(now: now))
        #expect(session.needsRefresh(now: now.addingTimeInterval(2)))
    }

    @Test("Function errors map to the app's: 401, 429, 400 bad_*, 502, 503 (not_configured, service_busy, model_unavailable), others; URL errors to offline")
    func errorMapping() {
        #expect(BackendError.from(status: 401, data: Data(#"{"error":"not_authenticated"}"#.utf8)) == .notSignedIn)
        #expect(BackendError.from(status: 429, data: Data(#"{"error":"daily_limit","remaining":0}"#.utf8)) == .dailyLimit)
        #expect(BackendError.from(status: 400, data: Data(#"{"error":"bad_image"}"#.utf8)) == .badRequest("bad_image"))
        #expect(BackendError.from(status: 502, data: Data(#"{"error":"upstream"}"#.utf8)) == .upstream)
        #expect(BackendError.from(status: 503, data: Data(#"{"error":"not_configured"}"#.utf8)) == .notConfigured)
        #expect(BackendError.from(status: 503, data: Data(#"{"error":"service_busy"}"#.utf8)) == .busy)
        #expect(BackendError.from(status: 503, data: Data(#"{"error":"model_unavailable"}"#.utf8)) == .busy)
        #expect(BackendError.from(status: 503, data: Data()) == .notConfigured, "An unknown 503 stays not configured")
        #expect(String(localized: BackendError.busy.message) == "AI is busy right now. Try again in a little while. This didn't use an estimate.")
        #expect(CreateWithAISheet.message(for: .busy, now: .now) == String(localized: BackendError.busy.message), "AI Chef says the same")
        #expect(BackendError.from(status: 500, data: Data()) == .server(500))
        #expect(BackendError.from(URLError(.notConnectedToInternet)) == .offline)
        #expect(BackendError.from(URLError(.timedOut)) == .offline)
    }

    @Test("429 slow_down is its own error, with retry_after; daily_limit and service_busy stay as they are")
    func slowDownMapping() {
        let slow = BackendError.from(status: 429, data: Data(#"{"error":"slow_down","retry_after":5}"#.utf8))
        #expect(slow == .slowDown(retryAfter: 5))
        #expect(slow != .dailyLimit, "Not the daily limit: no paywall, nothing set to 0")
        #expect(BackendError.from(status: 429, data: Data(#"{"error":"slow_down"}"#.utf8)) == .slowDown(retryAfter: 5), "5 s without retry_after")
        #expect(BackendError.from(status: 429, data: Data(#"{"error":"slow_down","retry_after":12}"#.utf8)) == .slowDown(retryAfter: 12))
        #expect(BackendError.from(status: 429, data: Data(#"{"error":"daily_limit","remaining":0}"#.utf8)) == .dailyLimit)
        #expect(BackendError.from(status: 429, data: Data()) == .dailyLimit, "An unknown 429 stays the daily limit")
        #expect(BackendError.from(status: 503, data: Data(#"{"error":"service_busy"}"#.utf8)) == .busy)
        #expect(String(localized: slow.message) == "One moment — try again in a few seconds.")
        #expect(CreateWithAISheet.message(for: slow, now: .now) == "One moment — try again in a few seconds.", "AI Chef says the same")
    }

    @Test("slow_down survives odd retry_after values and falls back to the Retry-After header; always 1–60 s")
    func slowDownOddValues() {
        func slow(_ body: String, header: String? = nil) -> BackendError {
            .from(status: 429, data: Data(body.utf8), retryAfterHeader: header)
        }
        #expect(slow(#"{"error":"slow_down","retry_after":"7"}"#) == .slowDown(retryAfter: 7), "a string")
        #expect(slow(#"{"error":"slow_down","retry_after":4.2}"#) == .slowDown(retryAfter: 5), "a fraction rounds up")
        #expect(slow(#"{"error":"slow_down","retry_after":1e300}"#) == .slowDown(retryAfter: 60), "huge: at most 60 s")
        #expect(slow(#"{"error":"slow_down","retry_after":-3}"#) == .slowDown(retryAfter: 1), "negative: at least 1 s")
        #expect(slow(#"{"error":"slow_down","retry_after":null}"#, header: "9") == .slowDown(retryAfter: 9), "the header when the body has none")
        #expect(slow(#"{"error":"slow_down","retry_after":[1]}"#, header: "x") == .slowDown(retryAfter: 5), "neither: 5 s")
        #expect(slow(#"{"error":"slow_down","retry_after":3}"#, header: "30") == .slowDown(retryAfter: 3), "the body wins")
        #expect(slow(#"{"error":"slow_down","remaining":"x","msg":7}"#) == .slowDown(retryAfter: 5), "other odd fields don't hide the code")
    }

    @Test("Email code: /otp, then /verify type email; the session lands in the store")
    func emailSignIn() async throws {
        let transport = ScriptedTransport([(200, "{}"), (200, sessionJSON(expiresAt: Date().timeIntervalSince1970 + 3600))])
        let store = MemorySessionStore()
        let account = AccountStore(config: config, transport: transport, store: store)
        try await account.requestEmailCode("mark@example.com")
        try await account.verifyEmailCode("123456", email: "mark@example.com")
        #expect(transport.paths == ["/auth/v1/otp", "/auth/v1/verify"])
        let body = try #require(transport.requests[1].httpBody.flatMap { try JSONSerialization.jsonObject(with: $0) as? [String: Any] })
        #expect(body["type"] as? String == "email" && body["token"] as? String == "123456")
        #expect(transport.requests[0].value(forHTTPHeaderField: "apikey") == "pk")
        #expect(account.isSignedIn && store.load()?.accessToken == "a1")
    }

    @Test("A code that can't be sent (/otp 500: the email service failing): an error, no session, no code step, a calm message")
    func emailCodeSendFails() async throws {
        let body = #"{"code":500,"error_code":"unexpected_failure","msg":"Error sending magic link email"}"#
        let transport = ScriptedTransport([(500, body)])
        let account = AccountStore(config: config, transport: transport, store: MemorySessionStore())
        var thrown: BackendError?
        do {
            try await account.requestEmailCode("mark@example.com")
        } catch {
            thrown = BackendError.from(error)
        }
        let error = try #require(thrown)
        #expect(error == .server(500))
        #expect(!account.isSignedIn)
        #expect(transport.paths == ["/auth/v1/otp"])

        // The code step only after the email went out.
        #expect(EmailSignInStep.email.afterSend(to: "mark@example.com", succeeded: false) == .email)
        #expect(EmailSignInStep.code("mark@example.com").afterSend(to: "mark@example.com", succeeded: false) == .code("mark@example.com"))
        #expect(EmailSignInStep.email.afterSend(to: "mark@example.com", succeeded: true) == .code("mark@example.com"))

        // Calm, never the raw error; Sign in with Apple only when it's there.
        #expect(String(localized: error.sendCodeMessage(appleAvailable: true)) == "We couldn't send the code. Try again in a minute, or use Sign in with Apple.")
        #expect(String(localized: error.sendCodeMessage(appleAvailable: false)) == "We couldn't send the code. Try again in a minute.")
        #expect(String(localized: BackendError.offline.sendCodeMessage(appleAvailable: true)) == String(localized: BackendError.offline.message))
    }

    @Test("The email code: pasted spaces and dashes are dropped, exactly 6 digits, nothing else is sent")
    func emailCodeFormat() async {
        #expect(EmailCode.normalized(" 123 456 ") == "123456")
        #expect(EmailCode.normalized("123-456") == "123456")
        #expect(EmailCode.normalized("12345678") == "123456", "At most 6")
        #expect(EmailCode.normalized("Your code: 482 913") == "482913")
        #expect(EmailCode.isComplete("482913") && !EmailCode.isComplete("48291") && !EmailCode.isComplete("4829130"))
        #expect(!EmailCode.isComplete("٤٨٢٩١٣"), "ASCII digits only")
        let transport = ScriptedTransport([])
        let account = AccountStore(config: config, transport: transport, store: MemorySessionStore())
        await #expect(throws: BackendError.authRejected("invalid_code")) {
            try await account.verifyEmailCode("12345", email: "mark@example.com")
        }
        #expect(transport.paths.isEmpty, "A short code never reaches the server")
    }

    @Test("A wrong code is rejected and leaves you signed out")
    func wrongCode() async {
        let transport = ScriptedTransport([(403, #"{"error_code":"otp_expired","msg":"Token has expired or is invalid"}"#)])
        let account = AccountStore(config: config, transport: transport, store: MemorySessionStore())
        await #expect(throws: BackendError.authRejected("otp_expired")) {
            try await account.verifyEmailCode("000000", email: "mark@example.com")
        }
        #expect(!account.isSignedIn)
    }

    @Test("Apple: grant_type=id_token with provider apple and the raw nonce")
    func appleSignIn() async throws {
        let transport = ScriptedTransport([(200, sessionJSON(expiresAt: Date().timeIntervalSince1970 + 3600))])
        let account = AccountStore(config: config, transport: transport, store: MemorySessionStore())
        try await account.signInWithApple(idToken: "jwt", rawNonce: "nonce")
        let request = try #require(transport.requests.first)
        #expect(request.url?.query() == "grant_type=id_token")
        let body = try #require(request.httpBody.flatMap { try JSONSerialization.jsonObject(with: $0) as? [String: Any] })
        #expect(body["provider"] as? String == "apple" && body["id_token"] as? String == "jwt" && body["nonce"] as? String == "nonce")
    }

    @Test("An expiring session refreshes before the call; a 401 refreshes once and retries")
    func refreshAndRetry() async throws {
        struct Reply: Decodable { let deleted: Bool }
        let soon = AuthSession(accessToken: "old", refreshToken: "r0", expiresAt: Date().addingTimeInterval(10), userID: "u1", email: nil, provider: "email")
        let later = Date().timeIntervalSince1970 + 3600
        let transport = ScriptedTransport([
            (200, sessionJSON(access: "a1", refresh: "r1", expiresAt: later)),   // refresh before
            (401, #"{"error":"not_authenticated"}"#),                            // rejected once
            (200, sessionJSON(access: "a2", refresh: "r2", expiresAt: later)),   // refresh again
            (200, #"{"deleted":true}"#),                                         // retried
        ])
        let account = AccountStore(config: config, transport: transport, store: MemorySessionStore(soon))
        let reply: Reply = try await account.callFunction("delete-account", body: [String: String]())
        #expect(reply.deleted)
        #expect(transport.paths == ["/auth/v1/token", "/functions/v1/delete-account", "/auth/v1/token", "/functions/v1/delete-account"])
        #expect(transport.requests[3].value(forHTTPHeaderField: "Authorization") == "Bearer a2")
        #expect(account.session?.refreshToken == "r2")
    }

    @Test("Any 401 is signed out after one refresh, whatever the body: the gateway's UNAUTHORIZED_NO_AUTH_HEADER too")
    func gatewayUnauthorized() async throws {
        let later = Date().timeIntervalSince1970 + 3600
        let gateway = #"{"code":"UNAUTHORIZED_NO_AUTH_HEADER","message":"Missing authorization header"}"#
        let transport = ScriptedTransport([
            (401, gateway),                                                      // the gateway, before the function
            (200, sessionJSON(access: "a2", refresh: "r2", expiresAt: later)),   // one refresh
            (401, gateway),                                                      // still refused
        ])
        let session = AuthSession(accessToken: "a1", refreshToken: "r1", expiresAt: Date(timeIntervalSince1970: later), userID: "u1", email: nil, provider: "email")
        let account = AccountStore(config: config, transport: transport, store: MemorySessionStore(session))
        let prices = PriceStore(account: account, usda: GenericFoodDatabase(), defaults: UserDefaults(suiteName: "gateway401.\(UUID())")!, country: { "SK" })
        await prices.load([PriceLine(item: .barcode("8586000000000"), grams: 500)])
        #expect(transport.paths == ["/functions/v1/prices", "/auth/v1/token", "/functions/v1/prices"], "One refresh, one retry, no more")
        #expect(!account.isSignedIn, "Signed out")
        #expect(prices.needsSignIn, "'Sign in to see prices', no error state")
        #expect(BackendError.from(status: 401, data: Data(gateway.utf8)) == .notSignedIn)
        #expect(BackendError.from(status: 401, data: Data()) == .notSignedIn, "No body at all")
    }

    @Test("A revoked refresh token signs you out")
    func revokedRefresh() async {
        let expired = AuthSession(accessToken: "old", refreshToken: "r0", expiresAt: .distantPast, userID: "u1", email: nil, provider: "email")
        let transport = ScriptedTransport([(400, #"{"error_code":"refresh_token_not_found"}"#)])
        let store = MemorySessionStore(expired)
        let account = AccountStore(config: config, transport: transport, store: store)
        await #expect(throws: BackendError.notSignedIn) {
            let _: [String: Bool] = try await account.callFunction("coach", body: [String: String]())
        }
        #expect(!account.isSignedIn && store.load() == nil)
    }

    @Test("Delete account calls delete-account, then signs out")
    func deleteAccount() async throws {
        let session = AuthSession(accessToken: "a", refreshToken: "r", expiresAt: Date().addingTimeInterval(3600), userID: "u1", email: nil, provider: "email")
        let transport = ScriptedTransport([(200, #"{"deleted":true}"#)])
        let account = AccountStore(config: config, transport: transport, store: MemorySessionStore(session))
        try await account.deleteAccount()
        #expect(transport.paths == ["/functions/v1/delete-account"] && !account.isSignedIn)
    }

    @Test("No keys in the build: not configured, and nothing is sent")
    func notConfigured() async {
        let transport = ScriptedTransport([])
        let account = AccountStore(config: nil, transport: transport, store: MemorySessionStore())
        #expect(!account.isConfigured)
        await #expect(throws: BackendError.notConfigured) { try await account.requestEmailCode("mark@example.com") }
        #expect(transport.requests.isEmpty)
    }
}
