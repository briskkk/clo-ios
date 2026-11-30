import Foundation

enum APIBase {
    /// Production origin. The app does not switch this to a fixture or a local mock.
    static let production = URL(string: "https://www.huayanpei.com")!
}
