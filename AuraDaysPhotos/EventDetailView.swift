import SwiftUI
import PhotosUI

/// 页面 2 · 详情页：离别倒数与扑克牌相册
/// 顶部：返回 / 标题 / 分享 / ... ｜ Hero ｜ AI 伤感文案 ｜ 扑克牌扇形相册 ｜ 里程碑
struct EventDetailView: View {
    @EnvironmentObject private var store: AuraStore
    @Environment(\.dismiss) private var dismiss
    var event: CountdownEvent

    @State private var mood = ""
    @State private var showAllPhotos = false
    @State private var deck: [MemoryPhoto] = SampleData.deck
    @State private var dragOffset: CGSize = .zero
    @State private var showShare = false
    @State private var heroPicker: PhotosPickerItem?

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 24) {
                    hero
                    aiCopyCard
                    cardDeckSection
                    milestonesSection
                    Spacer(minLength: 40)
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
            }
            .navigationTitle("\(event.title) · 离别倒数")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    GlassIconButton(systemImage: "chevron.left") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    HStack(spacing: 10) {
                        GlassIconButton(systemImage: "square.and.arrow.up") { showShare = true }
                        Menu {
                            Button { showShare = true } label: { Label("分享倒数海报", systemImage: "square.and.arrow.up") }
                            Button { store.pin(event); dismiss() } label: { Label("置顶到首页", systemImage: "pin.fill") }
                            Button(role: .destructive) { store.deleteEvent(event); dismiss() } label: { Label("删除这个倒数日", systemImage: "trash") }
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
            .sheet(isPresented: $showShare) {
                ShareSheet(text: "✈️ 离开巴黎 · 倒计时 \(max(0, event.daysRemaining))天\n目标: \(event.targetText)\n—— 奥拉时光 Aura Days")
            }
            .sheet(isPresented: $showAllPhotos) {
                AlbumView().environmentObject(store)
            }
            .onChange(of: heroPicker) { _, item in
                Task {
                    guard let image = await ImageStore.image(from: item),
                          let name = ImageStore.save(image) else { return }
                    store.updateBackground(for: event.id, imageName: name)
                }
            }
        }
    }

    // MARK: - Hero（同首页，全幅玻璃）

    private var hero: some View {
        ZStack(alignment: .topTrailing) {
            HeroBackground(imageName: store.events.first(where: { $0.id == event.id })?.backgroundImageName ?? event.backgroundImageName)
            LinearGradient(colors: [.black.opacity(0.05), .black.opacity(0.28)], startPoint: .top, endPoint: .bottom)
            VStack(alignment: .leading, spacing: 8) {
                Spacer()
                Text("\(event.emoji) \(event.title)")
                    .font(.system(size: 18, weight: .semibold, design: .rounded)).foregroundStyle(.white)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("\(max(0, event.daysRemaining))")
                        .font(.system(size: 56, weight: .bold, design: .rounded)).foregroundStyle(.white)
                    Text("天").font(.system(size: 22, weight: .semibold, design: .rounded)).foregroundStyle(.white.opacity(0.95))
                }
                Text("目标: \(event.targetText)").font(.system(size: 12)).foregroundStyle(.white.opacity(0.88))
            }
            .padding(20)
            PhotosPicker(selection: $heroPicker, matching: .images) {
                Label("自定义背景", systemImage: "photo")
                    .font(.system(size: 11, weight: .medium, design: .rounded)).foregroundStyle(.white)
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .background(Color.white.opacity(0.22), in: Capsule())
                    .overlay(Capsule().stroke(Color.white.opacity(0.5), lineWidth: 0.5))
            }
            .buttonStyle(.plain)
            .padding(14)
        }
        .frame(height: 230)
        .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 32, style: .continuous).stroke(Aura.iridescent, lineWidth: 0.5))
        .shadow(color: Color.black.opacity(0.12), radius: 24, x: 0, y: 12)
    }

    // MARK: - AI 伤感文案（无边框厚毛玻璃，底部只留 2 个控件）

    private var aiCopyCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("AI 时光私语 · 伤感文案")
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                Spacer()
                Text(store.aiCopy.source)
                    .font(.system(size: 11)).foregroundStyle(Aura.tertiary)
            }
            if store.isGeneratingCopy {
                ProgressView().tint(Aura.violet)
            } else {
                Text(store.aiCopy.text)
                    .font(.system(size: 15, design: .serif))
                    .lineSpacing(8)
                    .foregroundStyle(Color(hex: "#3A3A3C"))
            }
            HStack(spacing: 10) {
                Button {
                    Task { await store.regenerateCopy(for: event, mood: mood) }
                } label: {
                    Label("换一篇文案", systemImage: "pencil")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .padding(.horizontal, 14).padding(.vertical, 9)
                }
                .glassCapsule()
                .disabled(store.isGeneratingCopy)

                HStack {
                    TextField("倾诉此刻心情...", text: $mood)
                        .font(.system(size: 13, design: .rounded))
                    Button {
                        Task { await store.regenerateCopy(for: event, mood: mood) }
                    } label: {
                        Label("重新生成", systemImage: "bolt.fill")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(Aura.violet)
                    }
                    .disabled(store.isGeneratingCopy)
                }
                .padding(.horizontal, 12).padding(.vertical, 9)
                .glassCapsule()
            }
        }
        .padding(20)
        .hyperGlass(radius: 28, opacity: 0.65)
    }

    // MARK: - 扑克牌扇形相册

    private var cardDeckSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("关联时光相册 (\(event.photoCount) 张回忆瞬间)")
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                Spacer()
                Button("查看全部 >") { showAllPhotos.toggle() }
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundStyle(Aura.violet)
            }

            // 扇形层叠：4 张牌 + 右侧露出一角的卡堆
            ZStack(alignment: .trailing) {
                // 卡堆一角
                VStack {
                    Text("+32张")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                    Text("叠放卡组").font(.system(size: 11)).foregroundStyle(Aura.secondary)
                }
                .frame(width: 64, height: 180)
                .hyperGlass(radius: 18)
                .offset(x: 18)

                ForEach(Array(deck.enumerated()), id: \.element.id) { index, photo in
                    let isTop = index == deck.count - 1
                    let depth = deck.count - 1 - index
                    PlayingCard(photo: photo, isTop: isTop)
                        .rotationEffect(.degrees(Double(depth) * -4 + (isTop ? dragOffset.width / 40 : 0)))
                        .offset(x: CGFloat(depth) * -14 + (isTop ? dragOffset.width : 0),
                                y: CGFloat(depth) * 8 + (isTop ? dragOffset.height * 0.4 : 0))
                        .scaleEffect(1 - CGFloat(depth) * 0.04)
                        .shadow(color: Color.black.opacity(0.14 - Double(depth) * 0.02), radius: 14, x: 0, y: 8)
                        .zIndex(Double(index))
                        .gesture(
                            isTop
                            ? DragGesture()
                                .onChanged { dragOffset = $0.translation }
                                .onEnded { value in
                                    // 横向滑拨：滑出后这张牌沉到底部，下一张浮上来
                                    if abs(value.translation.width) > 90 {
                                        withAnimation(.spring(response: 0.45, dampingFraction: 0.75)) {
                                            let top = deck.removeLast()
                                            deck.insert(top, at: 0)
                                            dragOffset = .zero
                                        }
                                    } else {
                                        withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) { dragOffset = .zero }
                                    }
                                }
                            : nil
                        )
                }
            }
            .frame(height: 210)
            .padding(.trailing, 44)
            .animation(.spring(response: 0.45, dampingFraction: 0.8), value: deck)

            Text("向左 / 向右滑拨最上面那张牌，查看下一张回忆。")
                .font(.system(size: 12)).foregroundStyle(Aura.tertiary)
        }
    }

    // MARK: - 里程碑

    private var milestonesSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("里程碑").font(.system(size: 16, weight: .semibold, design: .rounded))
            let items = SampleData.milestones(for: event)
            HStack(alignment: .top, spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    VStack(spacing: 8) {
                        ZStack {
                            Circle()
                                .fill(item.state == .current ? Aura.violet : (item.state == .done ? Color(hex: "#34C759") : Color.white))
                                .frame(width: 22, height: 22)
                                .overlay(Circle().stroke(Aura.iridescent, lineWidth: 0.5))
                                .shadow(color: item.state == .current ? Aura.violet.opacity(0.5) : .clear, radius: 8)
                            if item.state == .done {
                                Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).foregroundStyle(.white)
                            } else if item.state == .current {
                                Circle().fill(.white).frame(width: 7, height: 7)
                            }
                        }
                        Text(item.label).font(.system(size: 11, weight: .semibold, design: .rounded))
                        Text(item.title).font(.system(size: 12)).foregroundStyle(Aura.secondary)
                            .multilineTextAlignment(.center)
                        if item.state == .current {
                            Text("进行中 · 当前").font(.system(size: 10, weight: .medium)).foregroundStyle(Aura.violet)
                        } else if item.state == .upcoming && index == items.count - 1 {
                            Text("目标 · 7.15").font(.system(size: 10)).foregroundStyle(Aura.tertiary)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    // 节点之间的细玻璃线
                    .background(alignment: .top) {
                        if index < items.count - 1 {
                            Rectangle().fill(Color(hex: "#E5E5EA")).frame(height: 1)
                                .offset(x: 40, y: 11)
                        }
                    }
                }
            }
        }
        .padding(18)
        .hyperGlass(radius: 24)
    }
}

// MARK: - 单张扑克牌

struct PlayingCard: View {
    var photo: MemoryPhoto
    var isTop: Bool

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            LinearGradient(colors: photo.gradient.map { Color(hex: $0) },
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            // 玻璃反射光
            LinearGradient(colors: [.white.opacity(0.45), .clear],
                           startPoint: .topLeading, endPoint: .center)
            VStack(alignment: .leading, spacing: 4) {
                Text(photo.tag).font(.system(size: 20))
                Spacer()
                Image(systemName: photo.systemImage).font(.system(size: 18)).foregroundStyle(.white.opacity(0.9))
                Text(photo.subtitle)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(2)
            }
            .padding(14)
        }
        .frame(width: 158, height: 200)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color.white.opacity(0.7), lineWidth: 0.5))
    }
}

// MARK: - 系统分享

struct ShareSheet: UIViewControllerRepresentable {
    var text: String
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [text], applicationActivities: nil)
    }
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
