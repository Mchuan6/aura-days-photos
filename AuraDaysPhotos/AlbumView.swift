import SwiftUI

/// 页面 3 · 相册页：智能流光相册
/// 顶部状态 / 语音与自然语言搜索 / AI 智能聚类（非对称流光卡片）/ 底部 AI 修图条
struct AlbumView: View {
    @EnvironmentObject private var store: AuraStore
    @State private var query = ""
    @State private var showAI = false
    @State private var selectedCluster: PhotoCluster?

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    searchBar
                    clusterSection
                    tagRow
                    Spacer(minLength: 170) // Dock + AI 修图条留空
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
            }
            .navigationTitle("智能相册")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Text("● DeepSeek & GPT-4o 语义索引")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(Aura.secondary)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button { showAI = true } label: { Label("AI 修图", systemImage: "wand.and.stars") }
                        Button { /* 按时间 / 地点排序：v1.1 */ } label: { Label("排序方式", systemImage: "arrow.up.arrow.down") }
                        Button { /* 重新聚类 */ } label: { Label("重新智能聚类", systemImage: "sparkles") }
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.system(size: 16, weight: .semibold)).foregroundStyle(Aura.ink)
                            .frame(width: 38, height: 38)
                            .background(.ultraThinMaterial, in: Circle())
                            .overlay(Circle().stroke(Aura.iridescent, lineWidth: 0.5))
                    }
                }
            }
            .sheet(isPresented: $showAI) { AIEditView() }
            .sheet(item: $selectedCluster) { cluster in
                ClusterDetailView(cluster: cluster)
            }
            // 底部极简 AI 修图交互条：悬浮在 Dock 上方
            .safeAreaInset(edge: .bottom) {
                aiEditBar.padding(.horizontal, 20).padding(.bottom, 92)
            }
        }
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(Aura.secondary)
            TextField("语音搜索: \"巴黎倒数期间拍的照片...\"", text: $query)
                .font(.system(size: 15, design: .rounded))
            Button { /* 语音输入：Speech 框架，v1.1 接入 */ } label: {
                Image(systemName: "mic.fill").foregroundStyle(Aura.violet)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .glassCapsule()
    }

    private var clusterSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("✨ AI 智能聚类: 离开巴黎 · 倒数记忆 (214张)")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .lineLimit(2)
                Spacer()
            }
            // 非对称流光：两列错落，不是 iOS 九宫格
            HStack(alignment: .top, spacing: 14) {
                VStack(spacing: 14) {
                    clusterCard(SampleData.clusters[0])
                    clusterCard(SampleData.clusters[2])
                }
                VStack(spacing: 14) {
                    clusterCard(SampleData.clusters[1])
                    clusterCard(SampleData.clusters[3])
                }
            }
        }
    }

    private func clusterCard(_ cluster: PhotoCluster) -> some View {
        Button { selectedCluster = cluster } label: {
            ZStack(alignment: .bottomLeading) {
                LinearGradient(colors: cluster.gradient.map { Color(hex: $0) },
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                LinearGradient(colors: [.white.opacity(0.35), .clear], startPoint: .topLeading, endPoint: .center)
                VStack(alignment: .leading, spacing: 4) {
                    Image(systemName: cluster.systemImage).font(.system(size: 20)).foregroundStyle(.white)
                    Spacer()
                    Text("\(cluster.emoji) \(cluster.title)")
                        .font(.system(size: 14, weight: .semibold, design: .rounded)).foregroundStyle(.white)
                    Text("\(cluster.count) 张").font(.system(size: 12)).foregroundStyle(.white.opacity(0.85))
                }
                .padding(14)
            }
            .frame(maxWidth: .infinity)
            .frame(height: CGFloat(cluster.height))
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(Color.white.opacity(0.6), lineWidth: 0.5))
            .shadow(color: Color.black.opacity(0.08), radius: 14, x: 0, y: 8)
        }
        .buttonStyle(.plain)
    }

    private var tagRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(["#离别倒计时", "#时光记忆", "#巴黎电影感"], id: \.self) { tag in
                    Text(tag)
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(Aura.secondary)
                        .padding(.horizontal, 12).padding(.vertical, 8)
                        .glassCapsule()
                }
            }
        }
    }

    /// 底部 AI 修图条：窄条毛玻璃 + 两个收纳小芯片
    private var aiEditBar: some View {
        VStack(spacing: 8) {
            Button { showAI = true } label: {
                HStack(spacing: 8) {
                    Text("✨ AI 智能修图 (DeepSeek + GPT): \"消除杂乱游客，增强落日光影\"")
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(Aura.ink).lineLimit(1)
                    Spacer()
                    Text("⚡ 一键生成")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .background(Aura.violet, in: Capsule())
                }
                .padding(.horizontal, 14).padding(.vertical, 12)
                .hyperGlass(radius: 20)
            }
            .buttonStyle(.plain)
            HStack(spacing: 8) {
                ForEach(["智能消除", "生成式扩图"], id: \.self) { chip in
                    Button { showAI = true } label: {
                        Text(chip).font(.system(size: 12, weight: .medium, design: .rounded))
                            .padding(.horizontal, 12).padding(.vertical, 7)
                    }
                    .glassCapsule()
                }
                Spacer()
            }
        }
    }
}

// MARK: - 聚类详情（极简占位：正式版接真实照片墙）

struct ClusterDetailView: View {
    var cluster: PhotoCluster
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    ZStack(alignment: .bottomLeading) {
                        LinearGradient(colors: cluster.gradient.map { Color(hex: $0) },
                                       startPoint: .topLeading, endPoint: .bottomTrailing)
                        Text("\(cluster.emoji) \(cluster.title)\n\(cluster.count) 张")
                            .font(.system(size: 20, weight: .bold, design: .rounded)).foregroundStyle(.white)
                            .padding(18)
                    }
                    .frame(height: 180)
                    .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                    Text("这里是该聚类的照片墙（正式版接入 PhotoKit 真实照片，按时间河流错落排布，不照抄 iOS 九宫格）。")
                        .font(.system(size: 14)).foregroundStyle(Aura.secondary).padding(.horizontal, 4)
                }
                .padding(20)
            }
            .navigationTitle(cluster.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("完成") { dismiss() } } }
        }
    }
}
