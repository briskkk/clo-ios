import Foundation

protocol PortfolioAPI {
    func login(email: String, password: String) async throws -> String
    func logout(token: String) async throws
    func summary(token: String) async throws -> MobileSummary
}

struct FamilyWealthAPI: PortfolioAPI {
    var session: URLSession
    var baseURL: URL

    init(session: URLSession = .familyWealth, baseURL: URL = APIBase.production) {
        self.session = session
        self.baseURL = baseURL
    }

    func login(email: String, password: String) async throws -> String {
        let body = try JSONEncoder().encode(LoginBody(email: email, password: password))
        let (data, _) = try await send(
            path: "api/auth/login",
            method: "POST",
            token: nil,
            body: body,
            unauthorizedFallback: "邮箱或密码错误"
        )
        let payload: LoginResponse
        do {
            payload = try JSONDecoder().decode(LoginResponse.self, from: data)
        } catch {
            throw APIError.decoding("登录响应无法解析")
        }
        guard payload.ok, let token = payload.token, !token.isEmpty else {
            if let message = payload.error?.trimmingCharacters(in: .whitespacesAndNewlines), !message.isEmpty {
                throw APIError.rejected(status: 200, message: message)
            }
            throw APIError.decoding("登录响应缺少令牌")
        }
        return token
    }

    func logout(token: String) async throws {
        let (data, _) = try await send(
            path: "api/auth/logout",
            method: "POST",
            token: token,
            body: nil,
            unauthorizedFallback: "登录已失效"
        )
        let payload = try? JSONDecoder().decode(OKResponse.self, from: data)
        guard payload?.ok == true else {
            throw APIError.decoding("登出响应无法解析")
        }
    }

    func summary(token: String) async throws -> MobileSummary {
        let (data, _) = try await send(
            path: "api/mobile/summary",
            method: "GET",
            token: token,
            body: nil,
            unauthorizedFallback: "登录已失效"
        )
        do {
            let summary = try JSONDecoder().decode(MobileSummary.self, from: data)
            guard summary.ok else {
                throw APIError.rejected(status: 200, message: errorMessage(from: data, fallback: "总览请求失败"))
            }
            return summary
        } catch let error as APIError {
            throw error
        } catch {
            throw APIError.decoding(Self.decodingDescription(error))
        }
    }

    private struct LoginBody: Encodable {
        let email: String
        let password: String
    }

    private struct LoginResponse: Decodable {
        let ok: Bool
        let token: String?
        let error: String?
    }

    private struct OKResponse: Decodable {
        let ok: Bool
    }

    private struct ErrorBody: Decodable {
        let error: String?
    }

    private func send(
        path: String,
        method: String,
        token: String?,
        body: Data?,
        unauthorizedFallback: String
    ) async throws -> (Data, HTTPURLResponse) {
        var request = URLRequest(url: endpoint(path))
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let token {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        if let body {
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch is CancellationError {
            throw CancellationError()
        } catch let urlError as URLError where urlError.code == .cancelled {
            throw CancellationError()
        } catch {
            throw APIError.transport
        }
        guard let http = response as? HTTPURLResponse else {
            throw APIError.invalidResponse
        }
        if http.statusCode == 401 {
            throw APIError.unauthorized(errorMessage(from: data, fallback: unauthorizedFallback))
        }
        guard (200 ..< 300).contains(http.statusCode) else {
            throw APIError.rejected(
                status: http.statusCode,
                message: errorMessage(from: data, fallback: "请求失败（\(http.statusCode)）")
            )
        }
        return (data, http)
    }

    private func endpoint(_ path: String) -> URL {
        guard var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false) else {
            return baseURL
        }
        components.path = path.hasPrefix("/") ? path : "/" + path
        components.query = nil
        components.fragment = nil
        return components.url ?? baseURL
    }

    private func errorMessage(from data: Data, fallback: String) -> String {
        guard let body = try? JSONDecoder().decode(ErrorBody.self, from: data),
              let message = body.error?.trimmingCharacters(in: .whitespacesAndNewlines),
              !message.isEmpty
        else {
            return fallback
        }
        return message
    }

    private static func decodingDescription(_ error: Error) -> String {
        guard let decoding = error as? DecodingError else { return "总览数据无法解析" }
        switch decoding {
        case .keyNotFound(let key, _):
            return "总览数据缺少字段 \(key.stringValue)"
        case .typeMismatch(_, let context):
            let path = context.codingPath.map(\.stringValue).joined(separator: ".")
            return path.isEmpty ? "总览数据字段类型不符" : "总览数据字段类型不符：\(path)"
        case .valueNotFound(_, let context):
            let path = context.codingPath.map(\.stringValue).joined(separator: ".")
            return path.isEmpty ? "总览数据缺少值" : "总览数据缺少值：\(path)"
        case .dataCorrupted:
            return "总览数据无法解析"
        @unknown default:
            return "总览数据无法解析"
        }
    }
}

extension URLSession {
    static let familyWealth: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 30
        configuration.timeoutIntervalForResource = 30
        configuration.httpShouldSetCookies = false
        configuration.httpCookieAcceptPolicy = .never
        return URLSession(configuration: configuration)
    }()
}
