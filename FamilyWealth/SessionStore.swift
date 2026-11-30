import Foundation
import Observation

@MainActor
@Observable
final class SessionStore {
    private let api: any PortfolioAPI
    private let keychain: any TokenStoring

    private(set) var token: String?
    private(set) var summary: MobileSummary?
    private(set) var summaryError: String?
    private(set) var sessionMessage: String?
    private(set) var formError: String?
    private(set) var settingsError: String?
    private(set) var isLoadingSummary = false
    private(set) var isSubmitting = false

    init(api: any PortfolioAPI = FamilyWealthAPI(), keychain: any TokenStoring = KeychainTokenStore()) {
        self.api = api
        self.keychain = keychain
        switch keychain.read() {
        case .success(let stored):
            token = stored
        case .failure(let error):
            token = nil
            sessionMessage = error.localizedDescription
        }
    }

    func login(email: String, password: String) async {
        guard !isSubmitting else { return }
        let trimmedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedEmail.isEmpty, !password.isEmpty else {
            formError = "请输入邮箱和密码"
            return
        }
        isSubmitting = true
        defer { isSubmitting = false }
        formError = nil
        do {
            let newToken = try await api.login(email: trimmedEmail, password: password)
            do {
                try keychain.save(newToken)
            } catch {
                try? await api.logout(token: newToken)
                throw error
            }
            token = newToken
            sessionMessage = nil
            summary = nil
            summaryError = nil
        } catch {
            formError = error.localizedDescription
        }
    }

    func logout() async {
        guard !isSubmitting, let current = token else { return }
        isSubmitting = true
        defer { isSubmitting = false }
        settingsError = nil
        do {
            try await api.logout(token: current)
            try keychain.delete()
            clearLocalSession()
        } catch let error as APIError where error.isUnauthorized {
            try? keychain.delete()
            clearLocalSession()
            sessionMessage = "登录已失效，请重新登录"
        } catch {
            settingsError = error.localizedDescription
        }
    }

    func refreshSummary() async {
        guard let current = token, !isLoadingSummary else { return }
        isLoadingSummary = true
        defer { isLoadingSummary = false }
        do {
            let loaded = try await api.summary(token: current)
            guard token == current else { return }
            summary = loaded
            summaryError = nil
        } catch let error as APIError where error.isUnauthorized {
            guard token == current else { return }
            try? keychain.delete()
            clearLocalSession()
            sessionMessage = "登录已失效，请重新登录"
        } catch is CancellationError {
            return
        } catch {
            guard token == current else { return }
            summaryError = error.localizedDescription
        }
    }

    private func clearLocalSession() {
        token = nil
        summary = nil
        summaryError = nil
        settingsError = nil
        formError = nil
        sessionMessage = nil
    }
}
