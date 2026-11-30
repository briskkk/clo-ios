import Foundation

enum APIError: Error, Equatable, LocalizedError {
    case invalidResponse
    case unauthorized(String)
    case rejected(status: Int, message: String)
    case decoding(String)
    case transport

    var isUnauthorized: Bool {
        if case .unauthorized = self { return true }
        return false
    }

    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            return "服务器响应无效"
        case .unauthorized(let message):
            return message
        case .rejected(_, let message):
            return message
        case .decoding(let message):
            return message
        case .transport:
            return "无法连接服务器"
        }
    }
}
