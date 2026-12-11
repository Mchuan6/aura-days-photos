import SwiftUI
import PhotosUI

struct AddEventView: View {
    @EnvironmentObject private var store: AuraStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var event: CountdownEvent?
    @State private var title: String
    @State private var emoji: String
    @State private var date: Date
    @State private var kind: CountdownKind
    @State private var subtitle: String
    @State private var pinned: Bool
    @State private var remind: Bool
    @State private var reminderTime: Date
    @State private var picker: PhotosPickerItem?
    @State private var selectedImage: UIImage?
    @State private var isSaving = false
    @State private var isLoadingPhoto = false
    @State private var error: String?
    @State private var savedWithWarning = false
    private let emojis = ["🎂", "✈️", "🎓", "❤️", "🎯", "💍", "🏠", "🎉", "🌷", "🏝️", "🐾", "✨"]

    init(event: CountdownEvent? = nil) {
        self.event = event
        _title = State(initialValue: event?.title ?? "")
        _emoji = State(initialValue: event?.emoji ?? "✨")
        _date = State(initialValue: event.map { $0.kind == .elapsed ? $0.startDate : $0.targetDate } ?? Date())
        _kind = State(initialValue: event?.kind ?? .countdown)
        _subtitle = State(initialValue: event?.subtitle ?? "")
        _pinned = State(initialValue: event?.isPinned ?? false)
        _remind = State(initialValue: event?.reminderEnabled ?? false)
        _reminderTime = State(initialValue: Calendar.current.date(from: DateComponents(hour: event?.reminderHour ?? 9, minute: event?.reminderMinute ?? 0)) ?? Date())
    }
    private var valid: Bool { !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !isSaving && !isLoadingPhoto }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    VStack(alignment: .leading, spacing: 18) {
                        TextField("给这个日子起个名字", text: $title).font(.title3.bold()).onChange(of: title) { _, value in title = String(value.prefix(60)) }
                        Divider()
                        TextField("写下这一天的手记，可留空", text: $subtitle, axis: .vertical).font(.subheadline).lineLimit(2...4)
                            .onChange(of: subtitle) { _, value in subtitle = String(value.prefix(300)) }
                    }.padding(21).hyperGlass()
                    VStack(alignment: .leading, spacing: 15) {
                        Text("日子的模样").font(.headline)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 44))], spacing: 10) {
                            ForEach(emojis, id: \.self) { item in
                                Button { Haptics.tap(); withAnimation(reduceMotion ? nil : Aura.spring) { emoji = item } } label: {
                                    Text(item).font(.title2).frame(maxWidth: .infinity).frame(height: 44)
                                        .background(emoji == item ? Aura.sea.opacity(0.12) : .clear, in: RoundedRectangle(cornerRadius: 14))
                                        .scaleEffect(emoji == item ? 1.1 : 1)
                                }.buttonStyle(BounceButtonStyle()).accessibilityLabel(item).accessibilityAddTraits(emoji == item ? .isSelected : [])
                            }
                        }
                    }.padding(20).hyperGlass()
                    VStack(alignment: .leading, spacing: 17) {
                        Picker("记录方式", selection: $kind) {
                            Text("倒数日").tag(CountdownKind.countdown)
                            Text("正数日").tag(CountdownKind.elapsed)
                            Text("每年纪念").tag(CountdownKind.anniversary)
                        }.pickerStyle(.segmented)
                        Text(kind == .elapsed ? "从相遇的那天开始，数一数一起走过的日子。" : kind == .anniversary ? "每年自动迎接下一次纪念日；2 月 29 日在非闰年按 3 月 1 日计算。" : "期待未来的某一天，也可以记录已经过去的日子。")
                            .font(.caption).foregroundStyle(Aura.secondary).fixedSize(horizontal: false, vertical: true)
                        if kind == .elapsed {
                            DatePicker("开始日期", selection: $date, in: ...Date(), displayedComponents: .date).font(.subheadline)
                        } else { DatePicker("目标日期", selection: $date, displayedComponents: .date).font(.subheadline) }
                        Divider()
                        Toggle("置顶到首页", isOn: $pinned).font(.subheadline).tint(Aura.sea)
                    }.padding(20).hyperGlass()
                    coverSection
                    if kind != .elapsed {
                        VStack(alignment: .leading, spacing: 14) {
                            Toggle("在那天提醒我", isOn: $remind).tint(Aura.sea)
                            if remind { DatePicker("提醒时间", selection: $reminderTime, displayedComponents: .hourAndMinute) }
                            Text("仅在开启时请求通知权限，关闭后会移除这一天的提醒。通知由系统发送，受系统专注模式影响。")
                                .font(.caption).foregroundStyle(Aura.secondary)
                        }.font(.subheadline).padding(20).hyperGlass()
                    }
                    PrimaryButton(title: isSaving ? "正在保存…" : "把日子收藏好", icon: "checkmark") { Task { await save() } }.disabled(!valid).opacity(valid ? 1 : 0.5)
                }.auraPage().padding(.vertical, 20)
            }.background(Aura.background)
                .navigationTitle(event == nil ? "新的日子" : "编辑日子").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() }.disabled(isSaving) } }
                .onChange(of: kind) { _, value in
                    if value == .elapsed && date > Date() { date = Date() }
                }
                .task(id: picker) {
                    guard let item = picker else { return }
                    isLoadingPhoto = true
                    defer { if picker == item { isLoadingPhoto = false } }
                    let image = await ImageStore.image(from: item)
                    guard !Task.isCancelled else { return }
                    if let image { selectedImage = image }
                    else { error = "照片读取失败，请重新选择。" }
                }
                .alert("提示", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
                    Button("知道了") { error = nil; if savedWithWarning { dismiss() } }
                } message: { Text(error ?? "") }
                .interactiveDismissDisabled(isSaving)
        }
    }
    private var coverSection: some View {
        PhotosPicker(selection: $picker, matching: .images) {
            ZStack(alignment: .bottomLeading) {
                if let selectedImage { Image(uiImage: selectedImage).resizable().scaledToFill().frame(height: 150).clipped() }
                else { HeroBackground(imageName: event?.backgroundImageName) }
                Label("\(selectedImage == nil && event?.backgroundImageName == nil ? "添加" : "更换")封面照片", systemImage: "photo.badge.plus")
                    .font(.subheadline.weight(.medium)).foregroundStyle(.white).padding(18)
            }.frame(height: 150).clipShape(RoundedRectangle(cornerRadius: 24))
        }.buttonStyle(BounceButtonStyle())
            .overlay { if isLoadingPhoto { ProgressView("读取照片中…").padding(15).background(.regularMaterial, in: Capsule()) } }
    }
    private func save() async {
        guard valid else { return }
        let profile = store.activeProfile
        isSaving = true
        defer { isSaving = false }
        var value = event ?? CountdownEvent(title: title, emoji: emoji, targetDate: date, startDate: Date())
        value.title = title; value.emoji = emoji; value.targetDate = date; value.kind = kind
        if kind == .elapsed { value.startDate = date }
        else if event?.kind == .elapsed { value.startDate = Date() }
        value.subtitle = subtitle; value.isPinned = pinned; value.isSample = false
        value.reminderEnabled = remind && kind != .elapsed
        value.reminderHour = Calendar.current.component(.hour, from: reminderTime)
        value.reminderMinute = Calendar.current.component(.minute, from: reminderTime)
        if value.reminderEnabled == true && kind == .countdown {
            let scheduled = Calendar.current.date(bySettingHour: value.reminderHour ?? 9, minute: value.reminderMinute ?? 0, second: 0, of: date) ?? date
            if scheduled <= Date() { error = "提醒时间已经过去，请选择未来的时间，或关闭提醒后保存。"; return }
        }
        if let selectedImage {
            guard let name = await ImageStore.saveAsync(selectedImage) else { error = "封面保存失败，请检查剩余存储空间。"; return }
            guard profile == store.activeProfile else { ImageStore.remove(named: name); return }
            value.backgroundImageName = name
        }
        guard profile == store.activeProfile else { return }
        store.saveEvent(value)
        do {
            let allowed = try await NotificationService.shared.schedule(value, requestPermission: true)
            if !allowed { savedWithWarning = true; error = "日子已保存，但通知权限未开启。可以在系统「设置 → 通知 → 奥拉时光」中允许通知。"; return }
        } catch { savedWithWarning = true; self.error = "日子已保存，提醒设置失败。请稍后重新编辑保存。"; return }
        dismiss()
    }
}

struct APISettingsView: View {
    @EnvironmentObject private var store: AuraStore
    @Environment(\.dismiss) private var dismiss
    @State private var deepseek = ""
    @State private var openai = ""
    @State private var hasDeepseek = false
    @State private var hasOpenai = false
    @State private var message: String?
    @State private var confirmClear = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("不配置也能使用日子、相册和本地调色。开启 AI 后，你主动提交的文字或照片会发送给对应服务，并可能产生 API 费用。")
                        .font(.subheadline).foregroundStyle(Aura.secondary)
                }
                Section("DeepSeek · 时光文案") {
                    SecureField("API Key", text: $deepseek).textInputAutocapitalization(.never).autocorrectionDisabled()
                    if hasDeepseek { Label("已配置 · 留空保留现有密钥", systemImage: "checkmark.shield").font(.caption).foregroundStyle(Aura.sea) }
                    Link("前往 DeepSeek 平台", destination: URL(string: "https://platform.deepseek.com")!)
                }
                Section("OpenAI · 文案与照片建议") {
                    SecureField("API Key", text: $openai).textInputAutocapitalization(.never).autocorrectionDisabled()
                    if hasOpenai { Label("已配置 · 留空保留现有密钥", systemImage: "checkmark.shield").font(.caption).foregroundStyle(Aura.sea) }
                    Link("前往 OpenAI 平台", destination: URL(string: "https://platform.openai.com")!)
                }
                Section {
                    Button("保存密钥") { save() }.disabled(deepseek.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && openai.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    Button("清除所有密钥", role: .destructive) { confirmClear = true }.disabled(!hasDeepseek && !hasOpenai)
                } footer: {
                    Text("各本机账号的密钥分别保存在系统钥匙串，不写入备份或日志。状态仅表示已配置，不代表已验证连接。使用 AI 时，密钥会通过 HTTPS 发送给对应服务进行身份验证。")
                }
            }.scrollContentBackground(.hidden).background(Aura.background).navigationTitle("AI 设置").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } } }
                .onAppear { refresh() }
                .alert("AI 设置", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                    Button("好") { message = nil }
                } message: { Text(message ?? "") }
                .confirmationDialog("清除本机保存的 API 密钥？", isPresented: $confirmClear, titleVisibility: .visible) {
                    Button("清除", role: .destructive) {
                        KeychainStore.shared.deleteAPI("deepseek_api_key", profile: store.activeProfile); KeychainStore.shared.deleteAPI("openai_api_key", profile: store.activeProfile)
                        deepseek = ""; openai = ""; refresh()
                    }
                }
        }
    }
    private func refresh() {
        hasDeepseek = !KeychainStore.shared.readAPI("deepseek_api_key", profile: store.activeProfile).isEmpty
        hasOpenai = !KeychainStore.shared.readAPI("openai_api_key", profile: store.activeProfile).isEmpty
        store.refreshAPIStatus()
    }
    private func save() {
        var success = true
        for (value, key) in [(deepseek, "deepseek_api_key"), (openai, "openai_api_key")] {
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty && !KeychainStore.shared.saveAPI(trimmed, for: key, profile: store.activeProfile) { success = false }
        }
        if success { deepseek = ""; openai = ""; Haptics.success() }
        refresh()
        message = success ? "密钥已保存，下次使用 AI 时生效。" : "部分密钥保存失败，请解锁设备后重试。"
    }
}
