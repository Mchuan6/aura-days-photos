import SwiftUI
import UniformTypeIdentifiers
import Combine

enum AuraTab: String, CaseIterable {
    case days, album, ai, me
    var title: String {
        switch self { case .days: return "日子"; case .album: return "回忆"; case .ai: return "光影"; case .me: return "我的" }
    }
    var icon: String {
        switch self { case .days: return "calendar"; case .album: return "photo.stack"; case .ai: return "wand.and.stars"; case .me: return "person.crop.circle" }
    }
}

struct ContentView: View {
    @EnvironmentObject private var store: AuraStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var tab: AuraTab = .days
    @State private var selectedEvent: CountdownEvent?
    @Namespace private var dock

    var body: some View {
        ZStack {
            HomeView(selectedEvent: $selectedEvent).tabPage(tab == .days)
            AlbumView().tabPage(tab == .album)
            AIEditView().tabPage(tab == .ai)
            MeView(openAlbum: { tab = .album }).tabPage(tab == .me)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            glassDock.padding(.horizontal, 28).padding(.top, 10).padding(.bottom, 8)
                .frame(maxWidth: 500).frame(maxWidth: .infinity)
        }
        .background(Aura.background)
        .sheet(item: $selectedEvent) { event in EventDetailView(event: event) }
        .alert("温馨提示", isPresented: Binding(get: { store.notice != nil }, set: { if !$0 { store.notice = nil } })) {
            Button("知道了") { store.notice = nil }
        } message: { Text(store.notice ?? "") }
        .task { await store.rescheduleReminders() }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
            Task { await store.rescheduleReminders() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in
            Task { await store.rescheduleReminders() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await store.rescheduleReminders() } }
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
                    }.foregroundStyle(tab == item ? Aura.violet : Aura.secondary)
                        .frame(maxWidth: .infinity).frame(height: 55)
                        .background {
                            if tab == item {
                                Capsule().fill(Aura.violet.opacity(0.1)).matchedGeometryEffect(id: "selection", in: dock)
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
    @EnvironmentObject private var store: AuraStore
    var openAlbum: () -> Void = {}
    @AppStorage("aura.haptics") private var haptics = true
    @AppStorage("aura.appearance") private var appearance = "light"
    @State private var showAPI = false
    @State private var importFile = false
    @State private var exportURL: URL?
    @State private var showShare = false
    @State private var showAbout = false

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 25) {
                    VStack(alignment: .leading, spacing: 7) {
                        Text("A LITTLE ABOUT YOU").font(.caption2.bold()).tracking(3).foregroundStyle(Aura.violet)
                        Text("你的时光收藏室").font(.largeTitle.bold())
                    }.auraEntrance()
                    profile.auraEntrance(1)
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
                        Toggle(isOn: $haptics) { Label("轻触反馈", systemImage: "hand.tap") }.tint(Aura.violet)
                        Divider()
                        Picker(selection: $appearance) {
                            Text("浅色").tag("light")
                            Text("深色").tag("dark")
                            Text("跟随系统").tag("system")
                        } label: { Label("外观", systemImage: "circle.lefthalf.filled") }
                    }.font(.subheadline).padding(20).hyperGlass().auraEntrance(3)
                    Button { showAbout = true } label: {
                        Label("关于奥拉时光 2.0", systemImage: "info.circle").font(.footnote).foregroundStyle(Aura.secondary).frame(maxWidth: .infinity)
                    }.padding(.vertical, 10)
                    Text("照片与日子保存在这台设备。仅在你使用 AI 功能时，相关文字或所选照片才会发送到对应服务。备份文件不包含照片或密钥。")
                        .font(.caption).foregroundStyle(Aura.secondary).lineSpacing(5)
                }.auraPage().padding(.top, 22).padding(.bottom, 30)
            }.background(Aura.background).toolbar(.hidden, for: .navigationBar)
                .sheet(isPresented: $showAPI) { APISettingsView() }
                .sheet(isPresented: $showShare) { if let exportURL { ShareSheet(items: [exportURL]) } }
                .fileImporter(isPresented: $importFile, allowedContentTypes: [.json]) { result in
                    do { try store.importEvents(from: result.get()); Haptics.success() }
                    catch { store.notice = "无法导入这个文件，请选择奥拉时光导出的 JSON 备份。" }
                }
                .alert("奥拉时光 · Aura", isPresented: $showAbout) {
                    Button("好") {}
                } message: { Text("2.0 · 珍惜当下，收藏期待。\n\n原生 SwiftUI，本地照片与日子，减少动态效果与减少透明度支持。AI 功能需要自行配置密钥，联网调用可能产生服务费用。") }
        }
    }

    private var profile: some View {
        HStack(spacing: 18) {
            Image(systemName: "sparkles").font(.system(size: 32, weight: .light)).foregroundStyle(Aura.violet)
                .frame(width: 76, height: 84).background(Aura.violet.opacity(0.08), in: RoundedRectangle(cornerRadius: 25))
            VStack(alignment: .leading, spacing: 9) {
                Text("每一份珍惜，都算数").font(.headline)
                Text("\(store.events.count) 个日子   ·   \(store.photos.count) 份回忆").font(.subheadline).foregroundStyle(Aura.secondary)
                APIStatusDot(connected: store.apiConnected)
            }
            Spacer(minLength: 0)
        }.padding(20).hyperGlass()
    }
    private func row(_ icon: String, _ title: String, _ subtitle: String, action: @escaping () -> Void) -> some View {
        Button { Haptics.tap(); action() } label: {
            HStack(spacing: 13) {
                Image(systemName: icon).foregroundStyle(Aura.violet).frame(width: 28)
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
