import SwiftUI

struct EventDetailView: View {
    @EnvironmentObject private var store: AuraStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let event: CountdownEvent
    @State private var showEdit = false
    @State private var showShare = false
    @State private var showAlbum = false
    @State private var showInsights = false
    @State private var confirmDelete = false
    @State private var activePhoto: SavedPhoto?
    @State private var navigationOnPaper = false
    @State private var expandedNote = false

    private var current: CountdownEvent { store.events.first(where: { $0.id == event.id }) ?? event }
    private var photos: [SavedPhoto] { store.photos.filter { $0.eventID == event.id } }
    private var note: String {
        let value = current.subtitle.trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? "为这一天留下一句话，也把值得记住的瞬间收藏在这里。" : value
    }
    private var journalTitle: String {
        current.title.contains("旅行") || current.title.contains("出发") ? "旅行手记" : "时光手记"
    }

    var body: some View {
        GeometryReader { viewport in
            let screenHeight = viewport.size.height + viewport.safeAreaInsets.top + viewport.safeAreaInsets.bottom
            let heroHeight = max(350, min(screenHeight * 0.55, 680))
            ScrollView(showsIndicators: false) {
                VStack(spacing: -78) {
                    DetailHero(event: current, height: heroHeight)
                    journal(width: viewport.size.width)
                }
                .padding(.bottom, 20)
            }
            .coordinateSpace(name: "eventStory")
            .ignoresSafeArea(.container, edges: .top)
            .overlay(alignment: .top) { navigation }
            .onPreferenceChange(DetailHeroPosition.self) { position in
                let onPaper = position < -(heroHeight - 125)
                if navigationOnPaper != onPaper {
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.18)) { navigationOnPaper = onPaper }
                }
            }
        }
        .background(Color.white.ignoresSafeArea())
        .environment(\.colorScheme, .light)
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showEdit) { AddEventView(event: current).preferredColorScheme(.light) }
        .sheet(isPresented: $showShare) {
            ShareSheet(items: ["\(current.emoji) \(current.title)\n\(current.statusLabel) \(current.headlineDays) 天\n\(current.targetText)\n\n\(note)\n—— 奥拉时光"])
                .preferredColorScheme(.light)
        }
        .sheet(isPresented: $showAlbum) { AlbumView(eventID: event.id, presentedAsSheet: true).preferredColorScheme(.light) }
        .sheet(item: $activePhoto) { PhotoDetailView(photo: $0).preferredColorScheme(.light) }
        .sheet(isPresented: $showInsights) { EventInsightsView(eventID: event.id).preferredColorScheme(.light) }
        .confirmationDialog("删除这个日子？关联照片会保留在回忆中。", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("删除日子", role: .destructive) { Task { await store.deleteEvent(current); dismiss() } }
        }
    }

    private var navigation: some View {
        HStack {
            HeroGlassButton(symbol: "chevron.left", label: "返回", darkInk: navigationOnPaper) { dismiss() }
            Spacer()
            HeroGlassButton(symbol: "square.and.arrow.up", label: "分享这个日子", darkInk: navigationOnPaper) { showShare = true }
        }
        .padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 12)
        .background {
            if navigationOnPaper { Color.white.opacity(0.95).ignoresSafeArea(edges: .top) }
        }
    }

    private func journal(width: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(journalTitle).font(.title3.bold()).accessibilityAddTraits(.isHeader)
                Spacer()
                Menu {
                    Button { showEdit = true } label: { Label("编辑日子与手记", systemImage: "pencil") }
                    if current.backgroundImageName != nil {
                        Button {
                            var value = current
                            value.backgroundImageName = nil
                            value.isSample = false
                            store.saveEvent(value)
                        } label: { Label("使用海边封面", systemImage: "sun.horizon") }
                    }
                    Button { showInsights = true } label: { Label("时光私语与计时", systemImage: "sparkles") }
                    Button { store.pin(current) } label: { Label("置顶到首页", systemImage: "pin") }
                    Button(role: .destructive) { confirmDelete = true } label: { Label("删除日子", systemImage: "trash") }
                } label: {
                    Image(systemName: "ellipsis").font(.body.weight(.medium)).foregroundStyle(Aura.secondary)
                        .frame(width: 44, height: 44).contentShape(Circle())
                }.accessibilityLabel("编辑、时光私语和更多操作")
            }
            Text(note).font(.body).lineSpacing(5).lineLimit(expandedNote ? nil : 3)
                .fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
            if note.count > 65 {
                Button(expandedNote ? "收起手记" : "展开手记") {
                    withAnimation(reduceMotion ? nil : Aura.spring) { expandedNote.toggle() }
                }.font(.caption).foregroundStyle(Aura.sea).padding(.top, 8)
            }
            Rectangle().fill(Color.black.opacity(0.08)).frame(height: 0.5).padding(.top, 24).padding(.bottom, 14)
            HStack {
                Text("关联回忆").font(.title3.bold()).accessibilityAddTraits(.isHeader)
                Spacer()
                if !photos.isEmpty {
                    Button { showAlbum = true } label: {
                        HStack(spacing: 4) {
                            Text("\(photos.count) 张")
                            Image(systemName: "chevron.right").font(.system(size: 9, weight: .semibold))
                        }.font(.caption).foregroundStyle(Aura.secondary).frame(minHeight: 44)
                    }
                    .accessibilityLabel("查看全部 \(photos.count) 张关联照片")
                }
                PhotoImportButton(eventID: event.id)
            }
            MemoryPhotoFan(width: min(width, 730) - 48, photos: photos, openPhoto: { activePhoto = $0 })
                .padding(.top, 4)
            if photos.isEmpty {
                Text("示例相片 · 点右上角添加你的回忆")
                    .font(.caption2).foregroundStyle(Aura.secondary).frame(maxWidth: .infinity).padding(.top, 5)
            }
        }
        .foregroundStyle(Color(hex: "202421"))
        .padding(.horizontal, 24).padding(.top, 76).padding(.bottom, 28)
        .frame(maxWidth: 730).frame(maxWidth: .infinity)
        .background {
            JournalPaper().fill(Color.white)
                .shadow(color: .black.opacity(0.09), radius: 14, x: 0, y: -5)
                .overlay(alignment: .top) {
                    JournalEdge().stroke(.white.opacity(0.95), lineWidth: 1.4).frame(height: 78)
                }
        }
    }
}

private struct DetailHeroPosition: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

private struct DetailHero: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var event: CountdownEvent
    var height: CGFloat
    @ScaledMetric(relativeTo: .largeTitle) private var numberSize: CGFloat = 84

    var body: some View {
        GeometryReader { geometry in
            let position = geometry.frame(in: .named("eventStory")).minY
            let stretch = reduceMotion ? 0 : max(0, position)
            ZStack(alignment: .bottomLeading) {
                DetailPhotoBackground(imageName: event.backgroundImageName)
                    .frame(height: height + stretch).offset(y: -stretch)
                LinearGradient(stops: [
                    .init(color: .black.opacity(0.25), location: 0),
                    .init(color: .clear, location: 0.27),
                    .init(color: .black.opacity(0.05), location: 0.48),
                    .init(color: .black.opacity(0.55), location: 1)
                ], startPoint: .top, endPoint: .bottom)
                VStack(alignment: .leading, spacing: 1) {
                    Text(event.title).font(.system(.title2, design: .serif).weight(.medium)).lineLimit(2)
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("\(event.headlineDays)")
                            .font(.system(size: min(numberSize, 110), weight: .regular, design: .serif))
                            .monospacedDigit().minimumScaleFactor(0.5).lineLimit(1).contentTransition(.numericText())
                        Text("天").font(.title2.weight(.medium))
                    }
                    if event.kind == .elapsed || event.daysRemaining < 0 {
                        Text(event.statusLabel).font(.subheadline)
                    }
                }
                .foregroundStyle(.white).shadow(color: .black.opacity(0.15), radius: 5, y: 1)
                .padding(.horizontal, 26).padding(.bottom, 72)
            }
            .frame(width: geometry.size.width, height: height)
            .clipped()
            .preference(key: DetailHeroPosition.self, value: position)
        }
        .frame(height: height)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(event.title)，\(event.statusLabel) \(event.headlineDays) 天，\(event.targetText)")
    }
}

private struct DetailPhotoBackground: View {
    var imageName: String?
    var body: some View {
        Group {
            if let imageName { LocalPhoto(name: imageName, maxPixels: 2800) }
            else {
                GeometryReader { geometry in
                    Image("StationStory").resizable().scaledToFill()
                        .frame(width: geometry.size.width, height: geometry.size.height).clipped()
                }
            }
        }.accessibilityHidden(true)
    }
}

/// The uneven top edge connects the photo to the journal instead of forming a separate card.
private struct JournalPaper: Shape {
    func path(in rect: CGRect) -> Path {
        var path = JournalEdge.edge(width: rect.width)
        path.addLine(to: CGPoint(x: rect.width, y: rect.height))
        path.addLine(to: CGPoint(x: 0, y: rect.height))
        path.closeSubpath()
        return path
    }
}

private struct JournalEdge: Shape {
    static func edge(width: CGFloat) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 0, y: 68))
        path.addCurve(to: CGPoint(x: width * 0.16, y: 51),
                      control1: CGPoint(x: 0, y: 58), control2: CGPoint(x: width * 0.08, y: 52))
        path.addCurve(to: CGPoint(x: width - 37, y: 9),
                      control1: CGPoint(x: width * 0.50, y: 50), control2: CGPoint(x: width * 0.73, y: -1))
        path.addCurve(to: CGPoint(x: width, y: 29),
                      control1: CGPoint(x: width - 15, y: 11), control2: CGPoint(x: width, y: 18))
        return path
    }
    func path(in rect: CGRect) -> Path { Self.edge(width: rect.width) }
}

private struct HeroGlassButton: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    var symbol: String
    var label: String
    var darkInk = false
    var action: () -> Void
    var body: some View {
        Button { Haptics.tap(); action() } label: {
            Image(systemName: symbol).font(.system(size: 20, weight: .medium))
                .foregroundStyle(darkInk ? Color(hex: "253631") : .white)
                .frame(width: 48, height: 48)
                .background {
                    Circle().fill(reduceTransparency ? AnyShapeStyle(darkInk ? Color.white : Color(hex: "45574D")) : AnyShapeStyle(.ultraThinMaterial))
                    Circle().fill(.black.opacity(darkInk ? 0 : 0.14))
                }
                .overlay { Circle().strokeBorder(.white.opacity(0.62), lineWidth: 1) }
                .shadow(color: .black.opacity(0.12), radius: 7, y: 3)
        }.buttonStyle(BounceButtonStyle()).accessibilityLabel(label)
    }
}

private struct MemoryPhotoFan: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var width: CGFloat
    var photos: [SavedPhoto]
    var openPhoto: (SavedPhoto) -> Void
    @State private var firstIndex = 0
    @State private var drag: CGFloat = 0
    private let examples = ["StoryOcean", "StoryTicket", "StoryFlowers"]
    private var count: Int { photos.isEmpty ? examples.count : photos.count }
    private var visibleCount: Int { min(3, count) }
    private var visibleIndices: [Int] { (0..<visibleCount).map { (firstIndex + $0) % count } }
    private var cardWidth: CGFloat { min(width * 0.43, 240) }

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let cardWidth = self.cardWidth
            let cardHeight = cardWidth * 1.22
            ZStack {
                ForEach(visibleIndices, id: \.self) { index in
                    let slot = (index - firstIndex + count) % count
                    let position = slotPosition(slot, width: width)
                    photo(index: index, width: cardWidth, height: cardHeight)
                        .rotationEffect(.degrees(rotation(slot) + Double(drag / 90)))
                        .offset(x: position + drag * (slot == 0 ? 0.36 : 0.14), y: slot == 0 ? -3 : 7)
                        .zIndex(slot == 0 ? 3 : Double(2 - slot))
                        .transition(.opacity)
                        .onTapGesture {
                            guard photos.indices.contains(index) else { return }
                            Haptics.tap()
                            openPhoto(photos[index])
                        }
                        .accessibilityAddTraits(photos.isEmpty ? [] : .isButton)
                        .accessibilityLabel(photos.isEmpty ? "示例相片" : photos[index].title)
                }
            }
            .frame(width: width, height: cardHeight + 34)
            .contentShape(Rectangle())
            .simultaneousGesture(DragGesture(minimumDistance: 18)
                .onChanged { value in
                    if abs(value.translation.width) > abs(value.translation.height) { drag = value.translation.width }
                }
                .onEnded { value in
                    let horizontal = abs(value.translation.width) > abs(value.translation.height)
                    withAnimation(reduceMotion ? nil : .spring(response: 0.5, dampingFraction: 0.72)) {
                        if horizontal && abs(value.translation.width) > 46 {
                            firstIndex = (firstIndex + (value.translation.width < 0 ? 1 : count - 1)) % count
                            Haptics.tap()
                        }
                        drag = 0
                    }
                })
            .accessibilityAction(named: "下一张回忆") { advance() }
        }
        .frame(height: cardWidth * 1.22 + 34)
        .onChange(of: photos.map(\.id)) { _, _ in firstIndex = 0; drag = 0 }
    }

    private func slotPosition(_ slot: Int, width: CGFloat) -> CGFloat {
        if visibleCount == 1 { return 0 }
        if visibleCount == 2 { return slot == 0 ? -width * 0.16 : width * 0.16 }
        switch slot {
        case 0: return 0
        case 1: return -width * 0.255
        default: return width * 0.255
        }
    }
    private func rotation(_ slot: Int) -> Double {
        switch slot {
        case 0: return -3
        case 1: return -11
        default: return 9
        }
    }
    private func advance() {
        withAnimation(reduceMotion ? nil : Aura.spring) { firstIndex = (firstIndex + 1) % count }
        Haptics.tap()
    }
    private func photo(index: Int, width: CGFloat, height: CGFloat) -> some View {
        VStack(spacing: 0) {
            Group {
                if photos.isEmpty {
                    GeometryReader { geometry in
                        Image(examples[index]).resizable().scaledToFill()
                            .frame(width: geometry.size.width, height: geometry.size.height).clipped()
                    }
                } else { LocalPhoto(name: photos[index].filename, maxPixels: 1400) }
            }
            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
            Color.white.frame(height: 10)
        }
        .padding(6).frame(width: width, height: height)
        .background(.white, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(.black.opacity(0.035), lineWidth: 0.5) }
        .shadow(color: .black.opacity(0.16), radius: 10, x: 0, y: 7)
    }
}

private struct EventInsightsView: View {
    @EnvironmentObject private var store: AuraStore
    @Environment(\.dismiss) private var dismiss
    let eventID: UUID
    @State private var mood = ""
    private var event: CountdownEvent? { store.events.first(where: { $0.id == eventID }) }
    var body: some View {
        NavigationStack {
            ScrollView {
                if let event {
                    VStack(alignment: .leading, spacing: 24) {
                        if event.kind != .elapsed && event.daysRemaining > 0 {
                            LiveCountdown(target: Calendar.current.startOfDay(for: event.effectiveTarget))
                        }
                        Text("时光私语").font(.title2.bold())
                        Text(store.copy(for: event)).font(.body).lineSpacing(7).textSelection(.enabled)
                        TextField("写下此刻的心情", text: $mood, axis: .vertical)
                            .padding(16).background(Aura.mist, in: RoundedRectangle(cornerRadius: 20))
                            .onChange(of: mood) { _, value in mood = String(value.prefix(500)) }
                        PrimaryButton(title: store.isGeneratingCopy ? "正在写…" : "换一段私语", icon: "sparkles") {
                            Task { await store.regenerateCopy(for: event, mood: mood) }
                        }.disabled(store.isGeneratingCopy)
                        if store.apiConnected {
                            Text("生成时会将日子信息和输入心情发送给所配置的 AI 服务。")
                                .font(.caption).foregroundStyle(Aura.secondary)
                        }
                        Divider()
                        LabeledContent(event.kind == .elapsed ? "故事开始" : "开始记录", value: event.startDate.formatted(date: .abbreviated, time: .omitted))
                        if event.kind != .elapsed { LabeledContent("约定日期", value: event.targetText) }
                    }.auraPage().padding(.vertical, 24)
                }
            }
            .background(Color.white).navigationTitle("时光").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } } }
            .alert("提示", isPresented: Binding(get: { store.notice != nil }, set: { if !$0 { store.notice = nil } })) {
                Button("好") { store.notice = nil }
            } message: { Text(store.notice ?? "") }
        }
    }
}

struct LiveCountdown: View {
    var target: Date
    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let total = max(0, Int(target.timeIntervalSince(context.date)))
            HStack {
                Label("时光正在靠近", systemImage: "clock").font(.caption).foregroundStyle(Aura.secondary)
                Spacer()
                Text(String(format: "%02d : %02d : %02d", total % 86400 / 3600, total % 3600 / 60, total % 60))
                    .font(.system(.subheadline, design: .monospaced)).foregroundStyle(Aura.sea)
            }.padding(18).background(Aura.mist, in: RoundedRectangle(cornerRadius: 22))
        }.accessibilityLabel("目标日 \(target.formatted(date: .abbreviated, time: .omitted))")
    }
}

struct ShareSheet: UIViewControllerRepresentable {
    var items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController { UIActivityViewController(activityItems: items, applicationActivities: nil) }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
