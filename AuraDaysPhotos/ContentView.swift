import SwiftUI
import UniformTypeIdentifiers
import Combine

enum AuraTab: String, CaseIterable {
    case days, album, play, me
    var title: String {
        switch self { case .days: return "日子"; case .album: return "回忆"; case .play: return "时光室"; case .me: return "我的" }
    }
    var icon: String {
        switch self { case .days: return "calendar"; case .album: return "photo"; case .play: return "sparkles"; case .me: return "person" }
    }
}

struct ContentView: View {
    @EnvironmentObject private var store: AuraStore
    @EnvironmentObject private var account: AuthStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var showWelcome = false
    @AppStorage("aura.welcomed.v5") private var welcomed = false
    @State private var tab: AuraTab = .days
    @State private var selectedEvent: CountdownEvent?
    @Namespace private var dock

    var body: some View {
        ZStack {
            HomeView(selectedEvent: $selectedEvent).tabPage(tab == .days)
            AlbumView().tabPage(tab == .album)
            PlayView(openAlbum: { tab = .album }).tabPage(tab == .play)
            MeView(openAlbum: { tab = .album }).tabPage(tab == .me)
        }
        .id(store.activeProfile)
        .overlay { if account.isRestoring { Color.white.overlay { ProgressView("正在打开你的时光…").tint(Aura.sea) } } }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            glassDock.padding(.horizontal, 18).padding(.top, 6).padding(.bottom, 4)
                .frame(maxWidth: 500).frame(maxWidth: .infinity)
        }
        .background(Aura.background)
        .fullScreenCover(isPresented: $showWelcome) { LoginView(allowsGuest: true) }
        .fullScreenCover(item: $selectedEvent) { event in EventDetailView(event: event) }
        .alert("温馨提示", isPresented: Binding(get: { store.notice != nil && selectedEvent == nil }, set: { if !$0 { store.notice = nil } })) {
            Button("知道了") { store.notice = nil }
        } message: { Text(store.notice ?? "") }
        .task {
            await account.restore()
            store.switchProfile(to: account.session?.profileKey ?? "guest")
            if !welcomed && account.session == nil { showWelcome = true }
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("--preview-login") { showWelcome = true }
            if ProcessInfo.processInfo.arguments.contains("--preview-home") { showWelcome = false }
            if ProcessInfo.processInfo.arguments.contains("--preview-play") { showWelcome = false; tab = .play }
            if ProcessInfo.processInfo.arguments.contains("--preview-detail"), let event = store.pinned {
                showWelcome = false
                selectedEvent = event
            }
            #endif
            await store.rescheduleReminders()
        }
        .onChange(of: account.session?.profileKey) { _, key in
            guard !account.isRestoring else { return }
            selectedEvent = nil
            showWelcome = false
            store.switchProfile(to: key ?? "guest")
            Task { await store.rescheduleReminders() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
            Task { await store.rescheduleReminders() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in
            Task { await store.rescheduleReminders() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                Task {
                    if account.isOffline && !account.isRestoring { await account.restore() }
                    await store.rescheduleReminders()
                }
            }
        }
    }

    private var glassDock: some View {
        HStack(spacing: 2) {
            ForEach(AuraTab.allCases, id: \.self) { item in
                Button {
                    guard tab != item else { return }
                    Haptics.tap()
                    withAnimation(reduceMotion ? nil : Aura.spring) { tab = item }
                } label: {
                    VStack(spacing: 5) {
                        Image(systemName: item.icon).font(.system(size: 19, weight: tab == item ? .semibold : .regular))
                            .symbolEffect(.bounce, options: .nonRepeating, value: !reduceMotion && tab == item)
                        Text(item.title).font(.system(size: 10, weight: .semibold))
                    }.foregroundStyle(tab == item ? Aura.sea : Aura.secondary)
                        .frame(maxWidth: .infinity).frame(height: 49)
                        .background {
                            if tab == item {
                                Capsule().fill(Aura.sea.opacity(0.1)).matchedGeometryEffect(id: "selection", in: dock)
                            }
                        }
                }.buttonStyle(BounceButtonStyle()).accessibilityAddTraits(tab == item ? .isSelected : [])
            }
        }.padding(7).hyperGlass(radius: 100)
    }
}

private extension View {
    func tabPage(_ active: Bool) -> some View {
        opacity(active ? 1 : 0).allowsHitTesting(active).accessibilityHidden(!active).zIndex(active ? 1 : 0)
    }
}

struct MeView: View {
    @EnvironmentObject private var account: AuthStore
    @EnvironmentObject private var store: AuraStore
    var openAlbum: () -> Void = {}
    @AppStorage("aura.haptics") private var haptics = true
    @State private var showAPI = false
    @State private var showLogin = false
    @State private var showConnection = false
    @State private var showProfile = false
    @State private var confirmLogout = false
    @State private var importFile = false
    @State private var exportURL: URL?
    @State private var showShare = false
    @State private var showAbout = false

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 25) {
                    VStack(alignment: .leading, spacing: 7) {
                        Text("我的").font(.largeTitle.bold())
                    }.auraEntrance()
                    profile.auraEntrance(1)
                    if account.session == nil {
                        PrimaryButton(title: "邮箱验证码登录", icon: "envelope") { account.resetFlow(); showLogin = true }
                        Button("连接我的服务器") { showConnection = true }.font(.caption).foregroundStyle(Aura.sea)
                    } else {
                        HStack {
                            Button("编辑昵称") { showProfile = true }
                            Spacer()
                            Button("退出登录", role: .destructive) { confirmLogout = true }
                        }.font(.subheadline)
                    }
                    VStack(spacing: 0) {
                        row("sparkles", "AI 设置", "可选连接 DeepSeek / OpenAI") { showAPI = true }
                        Divider().padding(.horizontal, 18)
                        row("photo.stack", "我的回忆", "\(store.photos.count) 张照片，仅保存在本机") { openAlbum() }
                        Divider().padding(.horizontal, 18)
                        row("square.and.arrow.up", "导出日子备份", "JSON 格式，包含日子与备注") {
                            do { exportURL = try store.exportEvents(); showShare = true }
                            catch { store.notice = "备份导出失败，请重试。" }
                        }
                        Divider().padding(.horizontal, 18)
                        row("square.and.arrow.down", "导入日子备份", "合并日子，自动跳过相同 ID") { importFile = true }
                    }.hyperGlass().auraEntrance(2)
                    VStack(alignment: .leading, spacing: 18) {
                        Toggle(isOn: $haptics) { Label("轻触反馈", systemImage: "hand.tap") }.tint(Aura.sea)

                    }.font(.subheadline).padding(20).hyperGlass().auraEntrance(3)
                    Button { showAbout = true } label: {
                        Label("关于奥拉时光 5.0", systemImage: "info.circle").font(.footnote).foregroundStyle(Aura.secondary).frame(maxWidth: .infinity)
                    }.padding(.vertical, 10)
                    Text("照片、日子与胶囊保存在本机。邮箱登录时会向所连接服务器发送邮箱与验证码；使用 AI 时会发送主动提交的文字或照片。日子备份包含事件信息。")
                        .font(.caption).foregroundStyle(Aura.secondary).lineSpacing(5)
                }.auraPage().padding(.top, 22).padding(.bottom, 30)
            }.background(Aura.background).toolbar(.hidden, for: .navigationBar)
                .sheet(isPresented: $showLogin) { LoginView() }
                .sheet(isPresented: $showConnection) { ServerConnectionView() }
                .sheet(isPresented: $showProfile) { ProfileEditorView() }
                .alert("账号", isPresented: Binding(get: { account.logoutNotice != nil }, set: { if !$0 { account.logoutNotice = nil } })) {
                    Button("好") { account.logoutNotice = nil }
                } message: { Text(account.logoutNotice ?? "") }
                .confirmationDialog("退出登录后，本账号的本机资料会保留，重新登录后可查看。", isPresented: $confirmLogout, titleVisibility: .visible) {
                    Button("退出登录", role: .destructive) { Task { await account.signOut() } }
                }
                .sheet(isPresented: $showAPI) { APISettingsView() }
                .sheet(isPresented: $showShare) { if let exportURL { ShareSheet(items: [exportURL]) } }
                .fileImporter(isPresented: $importFile, allowedContentTypes: [.json]) { result in
                    do { try store.importEvents(from: result.get()); Haptics.success() }
                    catch { store.notice = "无法导入这个文件，请选择奥拉时光导出的 JSON 备份。" }
                }
                .alert("奥拉时光 · Aura", isPresented: $showAbout) {
                    Button("好") {}
                } message: { Text("5.0 · 珍惜当下，收藏期待。\n\n原生 SwiftUI，本地照片与日子，减少动态效果与减少透明度支持。AI 功能需要自行配置密钥，联网调用可能产生服务费用。") }
        }
    }

    private var profile: some View {
        HStack(spacing: 18) {
            Image(systemName: "sparkles").font(.system(size: 32, weight: .light)).foregroundStyle(Aura.sea)
                .frame(width: 76, height: 84).background(Aura.sea.opacity(0.08), in: RoundedRectangle(cornerRadius: 25))
            VStack(alignment: .leading, spacing: 9) {
                Text(account.session?.user.displayName ?? "我的收藏").font(.headline)
                Text("\(store.events.count) 个日子   ·   \(store.photos.count) 份回忆").font(.subheadline).foregroundStyle(Aura.secondary)
                if let session = account.session {
                    Text(account.isOffline ? "离线浏览本机收藏" : session.mode == .demo ? "本机体验账号" : session.user.email).font(.caption2).foregroundStyle(Aura.sea)
                } else { Text("访客 · 本机收藏").font(.caption2).foregroundStyle(Aura.secondary) }
                Text("\(store.play.entries.count) 次今日留痕 · \(store.play.capsules.count) 个胶囊").font(.caption2).foregroundStyle(Aura.secondary)
            }
            Spacer(minLength: 0)
        }.padding(20).hyperGlass()
    }
    private func row(_ icon: String, _ title: String, _ subtitle: String, action: @escaping () -> Void) -> some View {
        Button { Haptics.tap(); action() } label: {
            HStack(spacing: 13) {
                Image(systemName: icon).foregroundStyle(Aura.sea).frame(width: 28)
                VStack(alignment: .leading, spacing: 5) {
                    Text(title).foregroundStyle(Aura.ink).font(.subheadline.weight(.medium))
                    Text(subtitle).font(.caption2).foregroundStyle(Aura.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.caption2).foregroundStyle(Aura.secondary)
            }.padding(19)
        }.buttonStyle(BounceButtonStyle())
    }
}
