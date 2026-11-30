import Foundation

/// Payload of `GET /api/mobile/summary`.
///
/// Scales follow the server, not a second calculation:
/// - `netWorth.dayPct` and `netWorth.delta30Pct` are already percentage points.
/// - `fire.fundedPct` is a ratio (`current / target`) rounded to two decimals.
/// - `fire.survivalProb` and `fire.noDrawdownProb` are percentage points; either may be null.
/// - `fire.annualReturn` and `fire.inflation` are decimal rates such as `0.07`.
/// - `liability.rate` is a decimal annual rate such as `0.042`, or null when unset.
/// - `position.dayPnlPct` is a ratio, or null when the server has no baseline.
/// - `position.confidencePct` is already a percentage. Below 50 means a low-confidence estimate.
struct MobileSummary: Decodable, Equatable {
    struct NetWorth: Decodable, Equatable {
        let totalAssets: Double
        let liabilities: Double
        let netWorth: Double
        let investable: Double
        let cashLiquidity: Double
        let dayPnl: Double
        let dayPct: Double
        let delta30: Double?
        let delta30Pct: Double?
        let updatedAt: String
    }

    struct Account: Decodable, Equatable, Identifiable {
        let id: String
        let name: String
        let type: String
        let institution: String?
        let currency: String
        let marketValue: Double
        let dayPnl: Double
        let note: String?
        let isSettlement: Bool
    }

    struct Liability: Decodable, Equatable, Identifiable {
        let id: String
        let name: String
        let type: String
        let rate: Double?
        let balance: Double
        let monthlyPayment: Double?
    }

    struct FireGoal: Decodable, Equatable, Identifiable {
        let id: String
        let name: String
        let mode: String
        let targetAmount: Double
        let currentAssets: Double
        let fundedPct: Double
        let survivalProb: Double?
        let noDrawdownProb: Double?
        let monthlyNeed: Double
        let estimatedDate: String
        let annualReturn: Double
        let inflation: Double
        let annualSpend: Double
    }

    struct InTransit: Decodable, Equatable {
        let total: Double
        let purchase: Double
        let redemption: Double
    }

    struct PendingPurchase: Decodable, Equatable, Identifiable {
        let id: String
        let assetId: String
        let assetName: String?
        let accountId: String
        let accountName: String?
        let amount: Double
        let amountCny: Double
        let currency: String
        let orderedAt: String
        let navDate: String
    }

    struct PendingSettlement: Decodable, Equatable, Identifiable {
        let id: String
        let assetId: String?
        let assetName: String?
        let accountId: String
        let accountName: String?
        let amount: Double
        let amountCny: Double
        let currency: String
        let soldAt: String?
        let settlementDate: String
    }

    struct Ledger: Decodable, Equatable {
        let hash: String?
        let txCount: Int
    }

    /// A non-cash position the summary includes because it had activity today.
    /// This is not the full holdings book.
    struct Position: Decodable, Equatable {
        let assetId: String
        let symbol: String
        let name: String
        let cls: String
        let quantity: Double
        let availableQty: Double
        let avgCost: Double?
        let marketValue: Double
        let dayPnl: Double
        let dayPnlPct: Double?
        let source: String
        let confidencePct: Double?
        let manual: Bool
    }

    let ok: Bool
    let currency: String
    let netWorth: NetWorth
    let accounts: [Account]
    let liabilities: [Liability]
    let fire: [FireGoal]
    let inTransit: InTransit
    let pendingPurchases: [PendingPurchase]
    let pendingSettlements: [PendingSettlement]
    let ledger: Ledger
    let positions: [Position]
}
