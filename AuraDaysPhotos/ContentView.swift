import SwiftUI

/// 主界面：白底 + 悬浮玻璃 Dock（倒数日 / 智能相册 / AI 修图 / 我的）。
/// 极简原则：页面上只有核心内容，非核心操作全部收进各页右上角的 Menu("...")。
enum AuraTab: String, CaseIterable {
    case days, album, ai, me
    var title: String {
        switch self {
        case .days: return "倒数日"
        case .album: return "智能相册"
        case .ai: return "AI 修图"
        case .me: return "我的"
        }
    }
    var icon: String {
        switch self {
        case .days: return "calendar"
        case .album: return "photo.on.rectangle.angled"
        case .ai: return "wand.and.stars"
        case .me: return "person.crop.circle"
        }
    }
}

struct ContentView: View {
    @EnvironmentObject private var store: AuraStore
    @State private var tab: AuraTab = .days
    @State private var selectedEvent: CountdownEvent?

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.white.ignoresSafeArea()
            // 极浅雾面光晕，让白底不死白
            RadialGradient(colors: [Color(hex: "#F2F0FF").opacity(0.7), .clear],
                           center: .topTrailing, startRadius: 0, endRadius: 420)
                .ignoresSafeArea()

            Group {
                switch tab {
                case .days:
                    HomeView(selectedEvent: $selectedEvent)
                case .album:
                    AlbumView()
                case .ai:
                    AIEditView()
                case .me:
                    MeView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            glassDock
                .padding(.horizontal, 20)
                .padding(.bottom, 14)
        }
        // 详情页：全屏推入，顶部自带返回 + 分享 + ...
        .fullScreenCover(item: $selectedEvent) { event in
            EventDetailView(event: event)
                .environmentObject(store)
        }
    }

    /// 底部悬浮玻璃 Dock：胶囊形态，当前项为紫色微光填充
    private var glassDock: some View {
        HStack(spacing: 4) {
            ForEach(AuraTab.allCases, id: \.self) { item in
                Button {
                    withAnimation(.spring(response: 0.45, dampingFraction: 0.8)) { tab = item }
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: item.icon)
                            .font(.system(size: 17, weight: tab == item ? .semibold : .regular))
                        Text(item.title)
                            .font(.system(size: 10, weight: tab == item ? .semibold : .medium, design: .rounded))
                    }
                    .foregroundStyle(tab == item ? Aura.violet : Aura.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background(
                        tab == item
                        ? Capsule().fill(Color(hex: "#F2F0FF"))
                        : Capsule().fill(Color.clear)
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().stroke(Aura.iridescent, lineWidth: 0.5))
        .shadow(color: Color.black.opacity(0.08), radius: 20, x: 0, y: 10)
    }
}

// MARK: - 我的（极简：只留账号、API、关于，其余收进 ...）

struct MeView: View {
    @EnvironmentObject private var store: AuraStore
    @State private var showAPI = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    VStack(spacing: 8) {
                        Image(systemName: "person.crop.circle.fill")
                            .font(.system(size: 64)).foregroundStyle(Aura.violetSoft)
                        Text("奥拉时光").font(.system(size: 22, weight: .bold, design: .rounded))
                        Text("Aura Days & Photos · v1.0").font(.system(size: 13)).foregroundStyle(Aura.secondary)
                        APIStatusDot(connected: store.apiConnected)
                    }
                    .padding(.top, 24)

                    VStack(spacing: 0) {
                        meRow(icon: "key.fill", title: "API 设置", subtitle: "DeepSeek / GPT-4o Key（存钥匙串）") {
                            showAPI = true
                        }
                        Divider().padding(.leading, 52)
                        meRow(icon: "photo.on.rectangle.angled", title: "我的相册", subtitle: "\(SampleData.clusters.reduce(0) { $0 + $1.count }) 张照片 · 4 个智能聚类") {}
                        Divider().padding(.leading, 52)
                        meRow(icon: "info.circle", title: "关于", subtitle: "白底 Hyper-Glass · 数据全部存在本地") {}
                    }
                    .hyperGlass(radius: 24)
                    .padding(.horizontal, 20)

                    Text("照片与倒数日只存在这台手机上，API Key 只存在系统钥匙串。")
                        .font(.system(size: 12)).foregroundStyle(Aura.tertiary)
                        .multilineTextAlignment(.center).padding(.horizontal, 40)
                }
            }
            .navigationTitle("我的")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showAPI) { APISettingsView() }
        }
    }

    private func meRow(icon: String, title: String, subtitle: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: icon).font(.system(size: 16)).foregroundStyle(Aura.violet)
                    .frame(width: 36, height: 36)
                    .background(Color(hex: "#F2F0FF"), in: RoundedRectangle(cornerRadius: 10))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(size: 15, weight: .semibold, design: .rounded))
                    Text(subtitle).font(.system(size: 12)).foregroundStyle(Aura.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(Aura.tertiary)
            }
            .padding(16)
        }
        .buttonStyle(.plain)
    }
}
