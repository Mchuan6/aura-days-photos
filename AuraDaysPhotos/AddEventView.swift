import SwiftUI

/// 新建倒数日：白色玻璃表单（名称 / 日期 / 类型 / 背景照片 / 提醒）。
/// 提醒用本地通知框架占位：v1.1 接 UNUserNotificationCenter，表单先把开关与时间存下来。
struct AddEventView: View {
    @EnvironmentObject private var store: AuraStore
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var emoji = "🎂"
    @State private var targetDate = Calendar.current.date(byAdding: .day, value: 30, to: Date()) ?? Date()
    @State private var kind: CountdownKind = .countdown
    @State private var remind = true

    private let emojis = ["🎂", "✈️", "🎓", "❤️", "🎯", "💍", "🏠", "🎉"]

    var body: some View {
        NavigationStack {
            Form {
                Section("倒数日") {
                    TextField("名称，例如：妈妈生日", text: $title)
                    Picker("类型", selection: $kind) {
                        Text("倒数").tag(CountdownKind.countdown)
                        Text("已过 / 纪念").tag(CountdownKind.elapsed)
                    }
                    DatePicker("目标日期", selection: $targetDate, displayedComponents: .date)
                }
                Section("图标") {
                    HStack(spacing: 12) {
                        ForEach(emojis, id: \.self) { e in
                            Button(e) { emoji = e }
                                .font(.system(size: 22))
                                .frame(width: 40, height: 40)
                                .background(emoji == e ? Color(hex: "#F2F0FF") : Color.clear, in: Circle())
                        }
                    }
                }
                Section("提醒") {
                    Toggle("当天提醒我", isOn: $remind)
                    if remind {
                        Text("提醒用本地通知实现，v1.1 接入 UNUserNotificationCenter。")
                            .font(.system(size: 12)).foregroundStyle(Aura.secondary)
                    }
                }
            }
            .navigationTitle("新建倒数日")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("保存") {
                        let event = CountdownEvent(
                            title: title.trimmingCharacters(in: .whitespaces).isEmpty ? "新的倒数日" : title,
                            emoji: emoji, targetDate: targetDate, kind: kind,
                            startDate: Date(), subtitle: kind == .elapsed ? "纪念" : "倒数"
                        )
                        store.addEvent(event)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
    }
}

/// API 设置：DeepSeek / OpenAI Key，存钥匙串；不填也能用本地示例文案。
struct APISettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var deepseek = ""
    @State private var openai = ""
    @State private var saved = false
    @State private var hasDeepseek = false
    @State private var hasOpenai = false

    var body: some View {
        NavigationStack {
            Form {
                Section("DeepSeek-R1（伤感文案 / 语义聚类）") {
                    SecureField("sk-…（存入系统钥匙串）", text: $deepseek)
                        .textContentType(.password).autocapitalization(.none)
                    if hasDeepseek { Text("已保存 ✓ 留空则不改动").font(.system(size: 12)).foregroundStyle(Color(hex: "#34C759")) }
                    Text("官网：platform.deepseek.com · 模型 deepseek-reasoner").font(.system(size: 12)).foregroundStyle(Aura.secondary)
                }
                Section("GPT-4o / GPT-4o Vision（AI 修图 / 海报）") {
                    SecureField("sk-…（存入系统钥匙串）", text: $openai)
                        .textContentType(.password).autocapitalization(.none)
                    if hasOpenai { Text("已保存 ✓ 留空则不改动").font(.system(size: 12)).foregroundStyle(Color(hex: "#34C759")) }
                    Text("官网：platform.openai.com · 模型 gpt-4o").font(.system(size: 12)).foregroundStyle(Aura.secondary)
                }
                Section {
                    Button("保存到钥匙串") {
                        if !deepseek.isEmpty { KeychainStore.shared.save(deepseek, for: "deepseek_api_key"); hasDeepseek = true; deepseek = "" }
                        if !openai.isEmpty { KeychainStore.shared.save(openai, for: "openai_api_key"); hasOpenai = true; openai = "" }
                        saved = true
                    }
                    if saved { Text("已保存。回首页看状态点变绿。").foregroundStyle(Color(hex: "#34C759")) }
                    Button("清除已保存的 Key", role: .destructive) {
                        KeychainStore.shared.delete("deepseek_api_key")
                        KeychainStore.shared.delete("openai_api_key")
                        deepseek = ""; openai = ""; saved = false
                        hasDeepseek = false; hasOpenai = false
                    }
                }
                Section {
                    Text("Key 只存在这台手机的系统钥匙串里，不会写进代码、不会上传、不会出现在日志里。不填 Key 也能用：文案用本地示例，修图会提示你先填 Key。")
                        .font(.system(size: 12)).foregroundStyle(Aura.secondary)
                }
            }
            .navigationTitle("API 设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("完成") { dismiss() } } }
            .onAppear {
                // 只记“有没有”，不把 Key 回填进输入框，避免误把占位符存回去。
                hasDeepseek = !KeychainStore.shared.read("deepseek_api_key").isEmpty
                hasOpenai = !KeychainStore.shared.read("openai_api_key").isEmpty
            }
        }
    }
}
