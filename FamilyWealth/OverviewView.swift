import SwiftUI

struct OverviewView: View {
    @Environment(SessionStore.self) private var store

    var body: some View {
        NavigationStack {
            Group {
                if let summary = store.summary {
                    loaded(summary)
                } else if let summaryError = store.summaryError, !store.isLoadingSummary {
                    ContentUnavailableView {
                        Label("暂时读不到总览", systemImage: "wifi.exclamationmark")
                    } description: {
                        Text(summaryError)
                    } actions: {
                        Button("重试") {
                            Task { await store.refreshSummary() }
                        }
                    }
                } else {
                    ProgressView("正在读取总览")
                }
            }
            .navigationTitle("总览")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    if store.isLoadingSummary, store.summary != nil {
                        ProgressView()
                    } else {
                        Button {
                            Task { await store.refreshSummary() }
                        } label: {
                            Image(systemName: "arrow.clockwise")
                        }
                        .disabled(store.isLoadingSummary)
                        .accessibilityLabel("刷新总览")
                    }
                }
            }
        }
    }

    private func loaded(_ summary: MobileSummary) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let summaryError = store.summaryError {
                    Text(summaryError)
                        .font(.footnote)
                        .foregroundStyle(.primary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 12))
                }
                netWorthCard(summary)
                changeSection(summary)
                inTransitSection(summary)
                pendingSection(summary)
                accountsSection(summary)
                liabilitiesSection(summary)
                fireSection(summary)
                activitySection(summary)
                ledgerSection(summary)
                Text("数字来自服务器账本与行情。持仓页和看盘页尚未接入。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding(16)
        }
        .background(Color(.systemGroupedBackground))
        .refreshable {
            await store.refreshSummary()
        }
    }

    private func netWorthCard(_ summary: MobileSummary) -> some View {
        let net = summary.netWorth
        return VStack(alignment: .leading, spacing: 8) {
            Text("净资产 · \(summary.currency)")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text(MarketStyle.money(net.netWorth, currencyCode: summary.currency))
                .font(.system(size: 40, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .minimumScaleFactor(0.6)
                .lineLimit(1)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("当日盈亏")
                    .foregroundStyle(.secondary)
                Text(MarketStyle.money(net.dayPnl, currencyCode: summary.currency, signed: true))
                    .foregroundStyle(MarketDirection.direction(of: net.dayPnl).color)
                Text(MarketStyle.percentPoints(net.dayPct, signed: true))
                    .foregroundStyle(MarketDirection.direction(of: net.dayPct).color)
            }
            .font(.subheadline)
            .monospacedDigit()
            if !net.updatedAt.isEmpty {
                Text("更新于 \(net.updatedAt)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }

    private func changeSection(_ summary: MobileSummary) -> some View {
        let net = summary.netWorth
        return section("资产与近 30 日") {
            FactRow(label: "总资产", value: MarketStyle.money(net.totalAssets, currencyCode: summary.currency))
            FactRow(label: "负债", value: MarketStyle.money(net.liabilities, currencyCode: summary.currency))
            FactRow(label: "可自由投资", value: MarketStyle.money(net.investable, currencyCode: summary.currency))
            FactRow(label: "现金流动性", value: MarketStyle.money(net.cashLiquidity, currencyCode: summary.currency))
            if let delta30 = net.delta30 {
                FactRow(
                    label: "近 30 日净资产变化",
                    value: MarketStyle.money(delta30, currencyCode: summary.currency, signed: true),
                    color: MarketDirection.direction(of: delta30).color
                )
            } else {
                FactRow(label: "近 30 日净资产变化", value: "暂无")
            }
            if let delta30Pct = net.delta30Pct {
                FactRow(
                    label: "近 30 日涨跌",
                    value: MarketStyle.percentPoints(delta30Pct, signed: true),
                    color: MarketDirection.direction(of: delta30Pct).color
                )
            } else {
                FactRow(label: "近 30 日涨跌", value: "暂无")
            }
        }
    }

    private func inTransitSection(_ summary: MobileSummary) -> some View {
        section("在途") {
            FactRow(label: "合计", value: MarketStyle.money(summary.inTransit.total, currencyCode: summary.currency))
            FactRow(label: "申购待确认", value: MarketStyle.money(summary.inTransit.purchase, currencyCode: summary.currency))
            FactRow(label: "赎回待到账", value: MarketStyle.money(summary.inTransit.redemption, currencyCode: summary.currency))
        }
    }

    @ViewBuilder
    private func pendingSection(_ summary: MobileSummary) -> some View {
        section("在途明细") {
            if summary.pendingPurchases.isEmpty && summary.pendingSettlements.isEmpty {
                Text("暂无在途明细")
                    .foregroundStyle(.secondary)
            }
            ForEach(summary.pendingPurchases) { item in
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.assetName ?? "未命名资产")
                        .font(.subheadline.weight(.semibold))
                    Text("申购待确认 · \(money(item, currencyCode: summary.currency))")
                        .font(.subheadline)
                        .monospacedDigit()
                    if let accountName = item.accountName, !accountName.isEmpty {
                        Text(accountName).font(.caption).foregroundStyle(.secondary)
                    }
                    Text("下单 \(MarketStyle.beijingTimestamp(item.orderedAt)) · 净值日 \(MarketStyle.beijingTimestamp(item.navDate))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            ForEach(summary.pendingSettlements) { item in
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.assetName ?? "未命名资产")
                        .font(.subheadline.weight(.semibold))
                    Text("赎回待到账 · \(money(item.amount, amountCny: item.amountCny, currency: item.currency, summaryCurrency: summary.currency))")
                        .font(.subheadline)
                        .monospacedDigit()
                    if let accountName = item.accountName, !accountName.isEmpty {
                        Text(accountName).font(.caption).foregroundStyle(.secondary)
                    }
                    Text(settlementDates(item))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func accountsSection(_ summary: MobileSummary) -> some View {
        section("账户") {
            if summary.accounts.isEmpty {
                Text("暂无账户").foregroundStyle(.secondary)
            }
            ForEach(summary.accounts) { account in
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(account.name).font(.subheadline.weight(.semibold))
                        Spacer()
                        if account.isSettlement {
                            Text("结算账户")
                                .font(.caption2)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color(.tertiarySystemFill), in: Capsule())
                        }
                    }
                    Text(accountSubtitle(account))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    HStack {
                        Text(MarketStyle.money(account.marketValue, currencyCode: summary.currency))
                        Spacer()
                        Text(MarketStyle.money(account.dayPnl, currencyCode: summary.currency, signed: true))
                            .foregroundStyle(MarketDirection.direction(of: account.dayPnl).color)
                    }
                    .font(.subheadline)
                    .monospacedDigit()
                    if let note = account.note, !note.isEmpty {
                        Text(note).font(.caption).foregroundStyle(.secondary).lineLimit(3)
                    }
                }
            }
        }
    }

    private func liabilitiesSection(_ summary: MobileSummary) -> some View {
        section("负债") {
            if summary.liabilities.isEmpty {
                Text("暂无负债").foregroundStyle(.secondary)
            }
            ForEach(summary.liabilities) { liability in
                VStack(alignment: .leading, spacing: 4) {
                    Text(liability.name).font(.subheadline.weight(.semibold))
                    Text(ServerLabels.liabilityType(liability.type))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    FactRow(label: "余额", value: MarketStyle.money(liability.balance, currencyCode: summary.currency))
                    if let rate = liability.rate {
                        FactRow(label: "年利率", value: MarketStyle.percentFromDecimalRate(rate))
                    } else {
                        FactRow(label: "年利率", value: "未提供")
                    }
                    if let monthlyPayment = liability.monthlyPayment {
                        FactRow(label: "本月已还", value: MarketStyle.money(monthlyPayment, currencyCode: summary.currency))
                    } else {
                        FactRow(label: "本月已还", value: "本月暂无还款")
                    }
                }
            }
        }
    }

    private func fireSection(_ summary: MobileSummary) -> some View {
        section("目标") {
            if summary.fire.isEmpty {
                Text("暂无目标").foregroundStyle(.secondary)
            }
            ForEach(summary.fire) { goal in
                VStack(alignment: .leading, spacing: 4) {
                    Text(goal.name).font(.subheadline.weight(.semibold))
                    Text(ServerLabels.goalMode(goal.mode))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    FactRow(label: "当前资产", value: MarketStyle.money(goal.currentAssets, currencyCode: summary.currency))
                    FactRow(label: "目标金额", value: MarketStyle.money(goal.targetAmount, currencyCode: summary.currency))
                    FactRow(label: "达成比例", value: MarketStyle.percentFromRatio(goal.fundedPct))
                    FactRow(label: "生存概率", value: optionalPercent(goal.survivalProb))
                    FactRow(label: "不回撤概率", value: optionalPercent(goal.noDrawdownProb))
                    FactRow(label: "所需月投入", value: MarketStyle.money(goal.monthlyNeed, currencyCode: summary.currency))
                    FactRow(label: "预计达成", value: goal.estimatedDate)
                    FactRow(label: "年化假设", value: MarketStyle.percentFromDecimalRate(goal.annualReturn))
                    FactRow(label: "通胀假设", value: MarketStyle.percentFromDecimalRate(goal.inflation))
                    FactRow(label: "年度支出", value: MarketStyle.money(goal.annualSpend, currencyCode: summary.currency))
                }
            }
        }
    }

    private func activitySection(_ summary: MobileSummary) -> some View {
        section("当日有活动的持仓") {
            Text("只包含总览接口返回的非现金、且当日有活动的持仓。完整持仓页尚未接入。")
                .font(.caption)
                .foregroundStyle(.secondary)
            if summary.positions.isEmpty {
                Text("今天没有符合该口径的持仓。")
                    .foregroundStyle(.secondary)
            }
            ForEach(Array(summary.positions.enumerated()), id: \.offset) { _, position in
                VStack(alignment: .leading, spacing: 4) {
                    Text(position.name).font(.subheadline.weight(.semibold))
                    Text("\(position.symbol) · \(ServerLabels.assetClass(position.cls)) · 来源 \(position.source)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    HStack {
                        Text(MarketStyle.money(position.marketValue, currencyCode: summary.currency))
                        Spacer()
                        Text(MarketStyle.money(position.dayPnl, currencyCode: summary.currency, signed: true))
                            .foregroundStyle(MarketDirection.direction(of: position.dayPnl).color)
                        if let dayPnlPct = position.dayPnlPct {
                            Text(MarketStyle.percentFromRatio(dayPnlPct))
                                .foregroundStyle(MarketDirection.direction(of: position.dayPnl).color)
                        } else {
                            Text("—").foregroundStyle(.secondary)
                        }
                    }
                    .font(.subheadline)
                    .monospacedDigit()
                    Text("数量 \(MarketStyle.quantity(position.quantity)) · 可用 \(MarketStyle.quantity(position.availableQty))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if let avgCost = position.avgCost {
                        Text("成本 \(MarketStyle.money(avgCost, currencyCode: summary.currency))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    if let confidence = position.confidencePct {
                        Text(confidenceLabel(confidence))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    if position.manual {
                        Text("手动估值")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private func ledgerSection(_ summary: MobileSummary) -> some View {
        section("账本") {
            FactRow(label: "流水笔数", value: MarketStyle.count(summary.ledger.txCount))
            FactRow(label: "审计摘要", value: summary.ledger.hash ?? "暂无")
        }
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.headline)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }

    private func accountSubtitle(_ account: MobileSummary.Account) -> String {
        var parts = [ServerLabels.accountType(account.type), "账户币种 \(account.currency)"]
        if let institution = account.institution, !institution.isEmpty {
            parts.insert(institution, at: 1)
        }
        return parts.joined(separator: " · ")
    }

    private func money(_ item: MobileSummary.PendingPurchase, currencyCode: String) -> String {
        money(item.amount, amountCny: item.amountCny, currency: item.currency, summaryCurrency: currencyCode)
    }

    private func money(_ amount: Double, amountCny: Double, currency: String, summaryCurrency: String) -> String {
        let cny = MarketStyle.money(amountCny, currencyCode: summaryCurrency)
        guard currency != summaryCurrency else { return cny }
        return "\(cny)（原币 \(MarketStyle.money(amount, currencyCode: currency))）"
    }

    private func settlementDates(_ item: MobileSummary.PendingSettlement) -> String {
        var parts = ["到账 \(MarketStyle.beijingTimestamp(item.settlementDate))"]
        if let soldAt = item.soldAt {
            parts.insert("卖出 \(MarketStyle.beijingTimestamp(soldAt))", at: 0)
        }
        return parts.joined(separator: " · ")
    }

    private func optionalPercent(_ points: Double?) -> String {
        guard let points else { return "未返回" }
        return MarketStyle.percentPoints(points, signed: false)
    }

    private func confidenceLabel(_ confidence: Double) -> String {
        let text = "置信度 \(MarketStyle.percentPoints(confidence, signed: false))"
        return confidence < 50 ? "\(text) · 低置信估算" : text
    }
}

private struct FactRow: View {
    let label: String
    let value: String
    var color: Color = .primary

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label)
                .foregroundStyle(.secondary)
            Spacer(minLength: 12)
            Text(value)
                .foregroundStyle(color)
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
        }
        .font(.subheadline)
    }
}
