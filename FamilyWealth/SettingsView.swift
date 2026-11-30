import SwiftUI

struct SettingsView: View {
    @Environment(SessionStore.self) private var store
    @State private var confirmLogout = false

    var body: some View {
        NavigationStack {
            Form {
                Section("接口") {
                    LabeledContent("基址", value: APIBase.production.absoluteString)
                }
                Section("尚未接入") {
                    LabeledContent("改密码", value: "未接入")
                    LabeledContent("家庭切换", value: "未接入")
                }
                Section {
                    Button("退出登录", role: .destructive) {
                        confirmLogout = true
                    }
                    .disabled(store.isSubmitting)
                    if let settingsError = store.settingsError {
                        Text(settingsError)
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle("设置")
            .confirmationDialog("退出当前账号？", isPresented: $confirmLogout, titleVisibility: .visible) {
                Button("退出登录", role: .destructive) {
                    Task { await store.logout() }
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("这会注销服务器上的当前会话，并删除本机钥匙串里的登录令牌。")
            }
        }
    }
}
