import XCTest
@testable import FamilyWealth

final class MarketStyleTests: XCTestCase {
    func testGainsAreRedAndLossesAreGreen() {
        XCTAssertEqual(MarketDirection.direction(of: 1), .gain)
        XCTAssertEqual(MarketDirection.direction(of: -1), .loss)
        XCTAssertEqual(MarketDirection.direction(of: 0), .flat)
        XCTAssertEqual(MarketDirection.direction(of: -0.001), .flat)
        XCTAssertGreaterThan(MarketPalette.gain.red, MarketPalette.gain.green)
        XCTAssertGreaterThan(MarketPalette.gain.red, MarketPalette.gain.blue)
        XCTAssertGreaterThan(MarketPalette.loss.green, MarketPalette.loss.red)
        XCTAssertGreaterThan(MarketPalette.loss.green, MarketPalette.loss.blue)
    }

    func testMoneyAndPercentScales() {
        XCTAssertEqual(MarketStyle.money(1234.5, currencyCode: "CNY"), "¥1,234.50")
        XCTAssertEqual(MarketStyle.money(10, currencyCode: "CNY", signed: true), "+¥10.00")
        XCTAssertEqual(MarketStyle.money(-10, currencyCode: "CNY", signed: true), "-¥10.00")
        XCTAssertEqual(MarketStyle.money(-0.001, currencyCode: "CNY", signed: true), "¥0.00")
        XCTAssertEqual(MarketStyle.money(12, currencyCode: "USD", signed: true), "+USD 12.00")
        XCTAssertEqual(MarketStyle.percentPoints(1.2, signed: true), "+1.20%")
        XCTAssertEqual(MarketStyle.percentPoints(-0.5, signed: true), "-0.50%")
        XCTAssertEqual(MarketStyle.percentFromRatio(0.655), "65.50%")
        XCTAssertEqual(MarketStyle.percentFromDecimalRate(0.042), "4.20%")
        XCTAssertEqual(MarketStyle.quantity(100.5), "100.5")
        XCTAssertEqual(MarketStyle.beijingTimestamp("2026-01-02T00:30:00.000Z"), "2026-01-02 08:30")
        XCTAssertEqual(MarketStyle.beijingTimestamp("2026-01-02T00:30:00Z"), "2026-01-02 08:30")
        XCTAssertEqual(MarketStyle.beijingTimestamp("已到期"), "已到期")
    }

    func testUnknownServerLabelsStayRaw() {
        XCTAssertEqual(ServerLabels.accountType("BROKERAGE"), "证券")
        XCTAssertEqual(ServerLabels.accountType("CUSTOM"), "CUSTOM")
        XCTAssertEqual(ServerLabels.liabilityType("MORTGAGE"), "房贷")
        XCTAssertEqual(ServerLabels.assetClass("HUAWEI_STOCK"), "华为员工持股")
        XCTAssertEqual(ServerLabels.goalMode("STREAM"), "支出流")
    }
}

final class SummaryDecodingTests: XCTestCase {
    func testDecodesSummaryWithoutInventingMissingOptionals() throws {
        let summary = try JSONDecoder().decode(MobileSummary.self, from: Data(SummaryFixture.json.utf8))
        XCTAssertTrue(summary.ok)
        XCTAssertEqual(summary.currency, "CNY")
        XCTAssertEqual(summary.netWorth.netWorth, 100)
        XCTAssertEqual(summary.netWorth.dayPct, 1.25)
        XCTAssertNil(summary.netWorth.delta30)
        XCTAssertNil(summary.netWorth.delta30Pct)
        XCTAssertEqual(summary.positions.count, 2)
        XCTAssertEqual(summary.positions[0].dayPnlPct, 0.012)
        XCTAssertNil(summary.positions[1].dayPnlPct)
        XCTAssertEqual(summary.positions[0].assetId, summary.positions[1].assetId)
        XCTAssertNil(summary.fire[0].survivalProb)
        XCTAssertEqual(summary.fire[0].fundedPct, 0.42)
        XCTAssertNil(summary.liabilities[0].rate)
        XCTAssertNil(summary.ledger.hash)
        XCTAssertEqual(summary.inTransit.total, 3)
    }

    func testIgnoresFieldsTheOverviewDoesNotDisplay() throws {
        let summary = try JSONDecoder().decode(MobileSummary.self, from: Data(SummaryFixture.json.utf8))
        XCTAssertEqual(summary.accounts[0].name, "证券账户")
        XCTAssertEqual(summary.pendingPurchases[0].amountCny, 2)
        XCTAssertNil(summary.pendingSettlements[0].soldAt)
    }
}

final class FamilyWealthAPITests: XCTestCase {
    override func tearDown() {
        StubURLProtocol.handler = nil
        super.tearDown()
    }

    func testProductionBase() {
        XCTAssertEqual(APIBase.production.absoluteString, "https://www.huayanpei.com")
    }

    func testLoginPostsJSONWithoutAuthorization() async throws {
        let api = makeAPI { request in
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.url?.absoluteString, "https://www.huayanpei.com/api/auth/login")
            XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
            XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
            let body = try JSONDecoder().decode([String: String].self, from: Self.bodyData(of: request))
            XCTAssertEqual(body["email"], "person@example.com")
            XCTAssertEqual(body["password"], "test-password")
            return self.response(url: request.url!, status: 200, json: #"{"ok":true,"token":"test-token"}"#)
        }
        let token = try await api.login(email: "person@example.com", password: "test-password")
        XCTAssertEqual(token, "test-token")
    }

    func testLoginSurfacesServerMessage() async {
        let api = makeAPI { request in
            self.response(url: request.url!, status: 401, json: #"{"ok":false,"error":"邮箱或密码错误"}"#)
        }
        do {
            _ = try await api.login(email: "person@example.com", password: "test-password")
            XCTFail("expected failure")
        } catch let error as APIError {
            XCTAssertEqual(error, .unauthorized("邮箱或密码错误"))
        } catch {
            XCTFail("unexpected \(error)")
        }
    }

    func testSummarySendsBearerAndPreservesScales() async throws {
        let api = makeAPI { request in
            XCTAssertEqual(request.httpMethod, "GET")
            XCTAssertEqual(request.url?.absoluteString, "https://www.huayanpei.com/api/mobile/summary")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-token")
            return self.response(url: request.url!, status: 200, json: SummaryFixture.json)
        }
        let summary = try await api.summary(token: "test-token")
        XCTAssertEqual(summary.netWorth.dayPct, 1.25)
        XCTAssertEqual(summary.positions[0].dayPnlPct, 0.012)
    }

    func testSummaryMissingFieldNamesTheField() async {
        let api = makeAPI { request in
            self.response(url: request.url!, status: 200, json: #"{"ok":true}"#)
        }
        do {
            _ = try await api.summary(token: "test-token")
            XCTFail("expected failure")
        } catch let error as APIError {
            XCTAssertEqual(error, .decoding("总览数据缺少字段 currency"))
        } catch {
            XCTFail("unexpected \(error)")
        }
    }

    func testLogoutPostsBearer() async throws {
        let api = makeAPI { request in
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.url?.absoluteString, "https://www.huayanpei.com/api/auth/logout")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-token")
            return self.response(url: request.url!, status: 200, json: #"{"ok":true}"#)
        }
        try await api.logout(token: "test-token")
    }

    private func makeAPI(
        _ handler: @escaping (URLRequest) throws -> (HTTPURLResponse, Data)
    ) -> FamilyWealthAPI {
        StubURLProtocol.handler = handler
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubURLProtocol.self]
        return FamilyWealthAPI(session: URLSession(configuration: configuration), baseURL: APIBase.production)
    }

    private static func bodyData(of request: URLRequest) -> Data {
        if let body = request.httpBody { return body }
        guard let stream = request.httpBodyStream else { return Data() }
        stream.open()
        defer { stream.close() }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 1024)
        while stream.hasBytesAvailable {
            let count = stream.read(&buffer, maxLength: buffer.count)
            if count <= 0 { break }
            data.append(buffer, count: count)
        }
        return data
    }

    private func response(url: URL, status: Int, json: String) -> (HTTPURLResponse, Data) {
        let http = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: ["Content-Type": "application/json"])!
        return (http, Data(json.utf8))
    }
}

@MainActor
final class SessionStoreTests: XCTestCase {
    func testLoginStoresTokenAndLogoutClearsIt() async throws {
        let api = StubPortfolioAPI()
        let keychain = MemoryTokenStore()
        let store = SessionStore(api: api, keychain: keychain)
        await store.login(email: " person@example.com ", password: "test-password")
        XCTAssertEqual(store.token, "test-token")
        XCTAssertEqual(keychain.value, "test-token")
        XCTAssertEqual(api.loginEmails, ["person@example.com"])

        api.summaryResult = .success(try JSONDecoder().decode(MobileSummary.self, from: Data(SummaryFixture.json.utf8)))
        await store.refreshSummary()
        XCTAssertEqual(store.summary?.netWorth.netWorth, 100)

        await store.logout()
        XCTAssertNil(store.token)
        XCTAssertNil(keychain.value)
        XCTAssertNil(store.summary)
    }

    func testLogoutNetworkFailureKeepsTheSession() async {
        let api = StubPortfolioAPI()
        let keychain = MemoryTokenStore()
        keychain.value = "test-token"
        let store = SessionStore(api: api, keychain: keychain)
        api.logoutResult = .failure(APIError.transport)
        await store.logout()
        XCTAssertEqual(store.token, "test-token")
        XCTAssertEqual(keychain.value, "test-token")
        XCTAssertEqual(store.settingsError, "无法连接服务器")
    }

    func testExpiredSummaryClearsTheSession() async throws {
        let api = StubPortfolioAPI()
        let keychain = MemoryTokenStore()
        keychain.value = "test-token"
        let store = SessionStore(api: api, keychain: keychain)
        api.summaryResult = .failure(APIError.unauthorized("Unauthorized"))
        await store.refreshSummary()
        XCTAssertNil(store.token)
        XCTAssertNil(keychain.value)
        XCTAssertEqual(store.sessionMessage, "登录已失效，请重新登录")
        XCTAssertNil(store.summary)
    }

    func testEmptyLoginDoesNotCallTheAPI() async {
        let api = StubPortfolioAPI()
        let store = SessionStore(api: api, keychain: MemoryTokenStore())
        await store.login(email: "   ", password: "")
        XCTAssertNil(store.token)
        XCTAssertTrue(api.loginEmails.isEmpty)
        XCTAssertEqual(store.formError, "请输入邮箱和密码")
    }
}

final class StubURLProtocol: URLProtocol {
    static var handler: ((URLRequest) throws -> (HTTPURLResponse, Data))?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let handler = Self.handler else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }
        do {
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}

private final class MemoryTokenStore: TokenStoring {
    var value: String?
    func read() -> Result<String?, Error> { .success(value) }
    func save(_ token: String) throws { value = token }
    func delete() throws { value = nil }
}

private final class StubPortfolioAPI: PortfolioAPI {
    var loginResult: Result<String, Error> = .success("test-token")
    var logoutResult: Result<Void, Error> = .success(())
    var summaryResult: Result<MobileSummary, Error> = .failure(APIError.transport)
    var loginEmails: [String] = []

    func login(email: String, password: String) async throws -> String {
        loginEmails.append(email)
        return try loginResult.get()
    }

    func logout(token: String) async throws {
        try logoutResult.get()
    }

    func summary(token: String) async throws -> MobileSummary {
        try summaryResult.get()
    }
}

private enum SummaryFixture {
    static let json = """
    {
      "ok": true,
      "currency": "CNY",
      "extra": "ignored",
      "netWorth": {
        "totalAssets": 120,
        "liabilities": 20,
        "netWorth": 100,
        "investable": 80,
        "cashLiquidity": 10,
        "dayPnl": 1.5,
        "dayPct": 1.25,
        "delta30": null,
        "delta30Pct": null,
        "updatedAt": "21:08"
      },
      "accounts": [
        {
          "id": "acc",
          "name": "证券账户",
          "type": "BROKERAGE",
          "institution": null,
          "currency": "CNY",
          "marketValue": 80,
          "dayPnl": 1.5,
          "note": null,
          "isSettlement": false
        }
      ],
      "liabilities": [
        {
          "id": "loan",
          "name": "房贷",
          "type": "MORTGAGE",
          "rate": null,
          "balance": 20,
          "monthlyPayment": null
        }
      ],
      "fire": [
        {
          "id": "goal",
          "name": "退休",
          "mode": "STREAM",
          "targetAmount": 1000,
          "currentAssets": 420,
          "fundedPct": 0.42,
          "survivalProb": null,
          "noDrawdownProb": 80,
          "monthlyNeed": 5,
          "estimatedDate": "已到期",
          "annualReturn": 0.07,
          "inflation": 0.025,
          "annualSpend": 30,
          "projection": { "points": [], "estimatedFireMonths": null, "fireNumberAtRetirement": 0, "fundedRatio": 0.42 }
        }
      ],
      "inTransit": { "total": 3, "purchase": 2, "redemption": 1 },
      "pendingPurchases": [
        {
          "id": "buy",
          "assetId": "asset",
          "assetName": "示例基金",
          "accountId": "acc",
          "accountName": "证券账户",
          "amount": 2,
          "amountCny": 2,
          "currency": "CNY",
          "orderedAt": "2026-01-02T00:30:00.000Z",
          "navDate": "2026-01-02T00:00:00.000Z"
        }
      ],
      "pendingSettlements": [
        {
          "id": "sell",
          "assetId": null,
          "assetName": null,
          "accountId": "acc",
          "accountName": null,
          "amount": 1,
          "amountCny": 1,
          "currency": "CNY",
          "soldAt": null,
          "settlementDate": "2026-01-03T00:00:00.000Z"
        }
      ],
      "ledger": { "hash": null, "txCount": 4 },
      "positions": [
        {
          "assetId": "asset",
          "symbol": "TEST",
          "name": "甲",
          "cls": "FUND",
          "quantity": 1,
          "availableQty": 1,
          "avgCost": 10,
          "marketValue": 11,
          "dayPnl": 0.12,
          "dayPnlPct": 0.012,
          "source": "EASTMONEY-FUND",
          "confidencePct": 40,
          "manual": false
        },
        {
          "assetId": "asset",
          "symbol": "TEST",
          "name": "乙",
          "cls": "FUND",
          "quantity": 2,
          "availableQty": 2,
          "avgCost": null,
          "marketValue": 20,
          "dayPnl": 0,
          "dayPnlPct": null,
          "source": "TENCENT",
          "confidencePct": null,
          "manual": true
        }
      ]
    }
    """
}
