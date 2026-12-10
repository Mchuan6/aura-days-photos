import SwiftUI
import PhotosUI

/// 页面 1 · 首页：倒数空间
/// 顶部标题 + API 状态点 / + / ... ｜ 胶囊搜索 ｜ 置顶 Hero 大卡 ｜ 倒数列表
struct HomeView: View {
    @EnvironmentObject private var store: AuraStore
    @Binding var selectedEvent: CountdownEvent?
    @State private var showAdd = false
    @State private var showAPI = false
    @State private var heroPicker: PhotosPickerItem?
    @State private var now = Date()
    /// 每秒刷新一次：Hero 计时器 08 时 : 32 分 : 15 秒逐秒走
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    searchBar
                    if let pinned = store.pinned {
                        heroCard(for: pinned)
                    }
                    upcomingSection
                    Spacer(minLength: 110) // 给悬浮 Dock 留空
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
            }
            .navigationTitle("奥拉倒数日")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    APIStatusDot(connected: store.apiConnected)
                        .padding(.top, 2)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    HStack(spacing: 10) {
                        GlassIconButton(systemImage: "plus") { showAdd = true }
                        // 次要功能全部收纳进这里，不在页面上另设按钮
                        Menu {
                            Button { showAPI = true } label: { Label("API 设置", systemImage: "key.fill") }
                            Button { showAdd = true } label: { Label("新建倒数日", systemImage: "calendar.badge.plus") }
                            Button { /* 导出全部倒数日：v1.1 */ } label: { Label("导出倒数日", systemImage: "square.and.arrow.up") }
                            Button(role: .destructive) { /* 清空示例数据 */ } label: { Label("清空示例数据", systemImage: "trash") }
                        } label: {
                            Image(systemName: "ellipsis")
                                .font(.system(size: 16, weight: .semibold)).foregroundStyle(Aura.ink)
                                .frame(width: 38, height: 38)
                                .background(.ultraThinMaterial, in: Circle())
                                .overlay(Circle().stroke(Aura.iridescent, lineWidth: 0.5))
                        }
                    }
                }
            }
            .sheet(isPresented: $showAdd) { AddEventView() }
            .sheet(isPresented: $showAPI) { APISettingsView() }
            .onReceive(timer) { now = $0 }
            .onChange(of: heroPicker) { _, item in
                Task {
                    guard let image = await ImageStore.image(from: item),
                          let name = ImageStore.save(image),
                          let pinned = store.pinned else { return }
                    store.updateBackground(for: pinned.id, imageName: name)
                }
            }
        }
    }

    // MARK: - 搜索

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(Aura.secondary)
            TextField("搜寻纪念日与时光回忆...", text: $store.searchText)
                .font(.system(size: 15, design: .rounded))
            if !store.searchText.isEmpty {
                Button { store.searchText = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(Aura.tertiary)
                }
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .glassCapsule()
    }

    // MARK: - 置顶 Hero 大卡

    private func heroCard(for event: CountdownEvent) -> some View {
        Button { selectedEvent = event } label: {
            ZStack(alignment: .topTrailing) {
                HeroBackground(imageName: event.backgroundImageName)
                // 玻璃层叠在图片之上
                LinearGradient(colors: [.black.opacity(0.05), .black.opacity(0.28)],
                               startPoint: .top, endPoint: .bottom)
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("\(event.emoji) \(event.title) · 倒计时")
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)
                        Spacer()
                        PhotosPicker(selection: $heroPicker, matching: .images) {
                            Label("自定义背景", systemImage: "photo")
                                .font(.system(size: 11, weight: .medium, design: .rounded))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 10).padding(.vertical, 6)
                                .background(Color.white.opacity(0.22), in: Capsule())
                                .overlay(Capsule().stroke(Color.white.opacity(0.5), lineWidth: 0.5))
                        }
                        .buttonStyle(.plain)
                    }

                    // 巨大 3D 水晶数字
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text("\(max(0, event.daysRemaining))")
                            .font(.system(size: 72, weight: .bold, design: .rounded))
                            .foregroundStyle(
                                LinearGradient(colors: [.white, Color.white.opacity(0.82)],
                                               startPoint: .top, endPoint: .bottom)
                            )
                            .shadow(color: .white.opacity(0.6), radius: 12, x: 0, y: 0)
                        Text("天")
                            .font(.system(size: 28, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.95))
                    }

                    // 微型玻璃胶囊计时器：逐秒倒计时
                    HStack(spacing: 6) {
                        ForEach(remainingParts(for: event), id: \.0) { label, value in
                            Text("\(value) \(label)")
                                .font(.system(size: 12, weight: .semibold, design: .rounded).monospacedDigit())
                                .foregroundStyle(.white)
                                .padding(.horizontal, 9).padding(.vertical, 5)
                                .background(Color.white.opacity(0.22), in: Capsule())
                                .overlay(Capsule().stroke(Color.white.opacity(0.45), lineWidth: 0.5))
                        }
                    }

                    Text("目标: \(event.targetText) · 剩余 \(max(0, event.daysRemaining))天")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.88))

                    VStack(alignment: .leading, spacing: 6) {
                        GlassProgressBar(progress: event.progress)
                        Text("最后 \(max(0, event.daysRemaining)) 天")
                            .font(.system(size: 11, weight: .medium, design: .rounded))
                            .foregroundStyle(.white.opacity(0.85))
                    }
                }
                .padding(20)
            }
            .frame(height: 300)
            .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 32, style: .continuous).stroke(Aura.iridescent, lineWidth: 0.5))
            .shadow(color: Color.black.opacity(0.12), radius: 24, x: 0, y: 12)
        }
        .buttonStyle(.plain)
    }

    /// 目标时刻减现在：时 / 分 / 秒（天已在主数字里）
    private func remainingParts(for event: CountdownEvent) -> [(String, String)] {
        let interval = max(0, event.targetDate.timeIntervalSince(now))
        let h = Int(interval) / 3600
        let m = (Int(interval) % 3600) / 60
        let s = Int(interval) % 60
        return [("时", String(format: "%02d", h)), ("分", String(format: "%02d", m)), ("秒", String(format: "%02d", s))]
    }

    // MARK: - 倒数列表

    private var upcomingSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("即将到来")
                .font(.system(size: 18, weight: .bold, design: .rounded))
            ForEach(store.upcoming) { event in
                Button { selectedEvent = event } label: {
                    HStack(spacing: 14) {
                        // 微型叠放照片：两层错落小方块
                        ZStack {
                            RoundedRectangle(cornerRadius: 10).fill(Aura.heroGradient).frame(width: 44, height: 44).rotationEffect(.degrees(6)).offset(x: 4, y: -2)
                            RoundedRectangle(cornerRadius: 10).fill(Color(hex: "#F2F0FF")).frame(width: 44, height: 44).rotationEffect(.degrees(-4))
                            Text(event.emoji).font(.system(size: 22))
                        }
                        .frame(width: 52, height: 52)

                        VStack(alignment: .leading, spacing: 3) {
                            Text(event.title).font(.system(size: 15, weight: .semibold, design: .rounded))
                            Text(event.kind == .elapsed
                                 ? "已过 \(event.daysElapsed)天 · \(event.photoCount) 张照片"
                                 : "\(event.subtitle) · \(event.photoCount) 张照片")
                                .font(.system(size: 12)).foregroundStyle(Aura.secondary)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 2) {
                            Text("\(event.headlineDays)")
                                .font(.system(size: 24, weight: .bold, design: .rounded))
                                .foregroundStyle(event.kind == .elapsed ? Aura.secondary : Aura.violet)
                            Text(event.kind == .elapsed ? "天 · 已过" : "天 · 倒数")
                                .font(.system(size: 11)).foregroundStyle(Aura.tertiary)
                        }
                    }
                    .padding(14)
                    .hyperGlass(radius: 22)
                }
                .buttonStyle(.plain)
                .contextMenu {
                    Button { store.pin(event) } label: { Label("置顶", systemImage: "pin.fill") }
                    Button(role: .destructive) { store.deleteEvent(event) } label: { Label("删除", systemImage: "trash") }
                }
            }
            if store.upcoming.isEmpty {
                Text("没有匹配的纪念日，换个关键词试试。")
                    .font(.system(size: 13)).foregroundStyle(Aura.secondary).padding(.vertical, 8)
            }
        }
    }
}
