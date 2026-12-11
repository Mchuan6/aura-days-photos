import SwiftUI

struct ProfileEditorView: View {
    @EnvironmentObject private var account: AuthStore
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var error: String?
    var body: some View {
        NavigationStack {
            Form {
                Section("你的称呼") {
                    TextField("昵称", text: $name).onChange(of: name) { _, value in name = String(value.prefix(30)) }
                    Text("昵称保存在本机登录资料中。").font(.caption).foregroundStyle(Aura.secondary)
                }
                if let user = account.session?.user { LabeledContent("邮箱", value: user.email) }
                if let error { Text(error).foregroundStyle(.red) }
            }.scrollContentBackground(.hidden).background(Color.white).navigationTitle("我的资料").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("保存") {
                            do { try account.rename(name); dismiss() }
                            catch { self.error = error.localizedDescription }
                        }.disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
                .onAppear { name = account.session?.user.displayName ?? "" }
        }
    }
}
