import SwiftUI

struct LoginView: View {
    @Environment(SessionStore.self) private var store
    @State private var email = ""
    @State private var password = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("家庭财富终端")
                            .font(.largeTitle.bold())
                        Text("登录后从家庭账本读取总览。没有本地演示数据。")
                            .foregroundStyle(.secondary)
                    }

                    VStack(spacing: 12) {
                        TextField("邮箱", text: $email)
                            .textContentType(.username)
                            .keyboardType(.emailAddress)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .padding(14)
                            .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 12))
                        SecureField("密码", text: $password)
                            .textContentType(.password)
                            .padding(14)
                            .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 12))
                    }

                    if let message = store.formError ?? store.sessionMessage {
                        Text(message)
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }

                    Button {
                        Task { await store.login(email: email, password: password) }
                    } label: {
                        Group {
                            if store.isSubmitting {
                                ProgressView()
                            } else {
                                Text("登录")
                                    .font(.headline)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(store.isSubmitting || email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || password.isEmpty)

                    Text(APIBase.production.absoluteString)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(24)
            }
            .background(Color(.systemGroupedBackground))
        }
    }
}
