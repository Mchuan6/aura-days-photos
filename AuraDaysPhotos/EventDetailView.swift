import SwiftUI

struct EventDetailView: View {
    @EnvironmentObject private var store: AuraStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let event: CountdownEvent
    @State private var mood = ""
    @State private var showEdit = false
    @State private var showShare = false
    @State private var showAlbum = false
    @State private var confirmDelete = false
    @State private var activePhoto: SavedPhoto?
    @State private var cardIndex = 0
    @State private var drag: CGSize = .zero
    private var current: CountdownEvent { store.events.first(where: { $0.id == event.id }) ?? event }
    private var photos: [SavedPhoto] { store.photos.filter { $0.eventID == event.id } }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 27) {
                    EventHeroCard(event: current, photoCount: photos.count).auraEntrance()
                    if current.kind != .elapsed && current.daysRemaining > 0 {
                        LiveCountdown(target: Calendar.current.startOfDay(for: current.effectiveTarget)).auraEntrance(1)
                    }
                    if !current.subtitle.isEmpty {
                        Text(current.subtitle).font(.subheadline).foregroundStyle(Aura.secondary).lineSpacing(5).padding(.horizontal, 4)
                    }
                    copyCard.auraEntrance(2)
                    photoDeck.auraEntrance(3)
                    milestones.auraEntrance(4)
                }.auraPage().padding(.vertical, 15)
            }.background(Aura.background).navigationTitle(current.title).navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("完成") { dismiss() } }
                    ToolbarItem(placement: .topBarTrailing) {
                        HStack {
                            Button { showShare = true } label: { Image(systemName: "square.and.arrow.up") }.accessibilityLabel("分享这个日子")
                            Menu {
                                Button { showEdit = true } label: { Label("编辑日子", systemImage: "pencil") }
                                Button { store.pin(current) } label: { Label("置顶到首页", systemImage: "pin") }
                                Button(role: .destructive) { confirmDelete = true } label: { Label("删除日子", systemImage: "trash") }
                            } label: { Image(systemName: "ellipsis").frame(width: 44, height: 44) }.accessibilityLabel("更多日子操作")
                        }
                    }
                }
                .sheet(isPresented: $showEdit) { AddEventView(event: current) }
                .sheet(isPresented: $showShare) {
                    ShareSheet(items: ["\(current.emoji) \(current.title)\n\(current.statusLabel) \(current.headlineDays) 天\n\(current.targetText)\n\n\(store.copy(for: current))\n—— 奥拉时光"])
                }
                .sheet(isPresented: $showAlbum) { AlbumView(eventID: event.id, presentedAsSheet: true) }
                .sheet(item: $activePhoto) { PhotoDetailView(photo: $0) }
                .confirmationDialog("删除这个日子？关联照片会保留在回忆中。", isPresented: $confirmDelete, titleVisibility: .visible) {
                    Button("删除日子", role: .destructive) { Task { await store.deleteEvent(current); dismiss() } }
                }
        }
    }
    private var copyCard: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Image(systemName: "sparkles").foregroundStyle(Aura.violet)
                Text("时光私语").font(.headline)
                Spacer()
                Text(store.apiConnected ? "灵感随记" : "本地灵感").font(.system(size: 9)).foregroundStyle(Aura.secondary)
            }
            Text(store.copy(for: current)).font(.system(.body, design: .serif)).lineSpacing(8).textSelection(.enabled)
            HStack(spacing: 8) {
                TextField("记下此刻心情…", text: $mood).font(.subheadline).onChange(of: mood) { _, value in mood = String(value.prefix(500)) }
                if store.isGeneratingCopy { ProgressView().tint(Aura.violet) }
                else {
                    Button {
                        Haptics.tap(); Task { await store.regenerateCopy(for: current, mood: mood) }
                    } label: { Image(systemName: "arrow.clockwise").foregroundStyle(Aura.violet).frame(width: 44, height: 44) }.accessibilityLabel("换一段时光私语")
                }
            }.padding(.leading, 14).background(Aura.violet.opacity(0.06), in: RoundedRectangle(cornerRadius: 16))
            if store.apiConnected { Text("点击换一段时，会将日子信息与输入心情发送给 AI 服务。").font(.caption2).foregroundStyle(Aura.secondary) }
        }.padding(23).hyperGlass()
    }
    private var photoDeck: some View {
        VStack(alignment: .leading, spacing: 17) {
            HStack {
                VStack(alignment: .leading, spacing: 6) {
                    Text("把回忆，叠成一叠").font(.headline)
                    Text("\(photos.count) 份与这一天有关的瞬间").font(.caption).foregroundStyle(Aura.secondary)
                }
                Spacer()
                PhotoImportButton(eventID: event.id)
            }
            if photos.isEmpty {
                AuraEmptyState(icon: "rectangle.stack", title: "第一张回忆，会是什么？", message: "点击 + 导入照片，它们会在这里叠成卡片。")
                    .hyperGlass()
            } else {
                ZStack {
                    ForEach((0..<min(3, photos.count)).reversed(), id: \.self) { depth in
                        let photo = photos[(cardIndex + depth) % photos.count]
                        Button { activePhoto = photo } label: {
                            VStack(alignment: .leading, spacing: 10) {
                                LocalPhoto(name: photo.filename, maxPixels: 900).frame(height: 210).clipShape(RoundedRectangle(cornerRadius: 17))
                                Text(photo.title).font(.subheadline.weight(.medium)).foregroundStyle(Aura.ink).lineLimit(1)
                                Text(photo.createdAt.formatted(date: .abbreviated, time: .omitted)).font(.caption2).foregroundStyle(Aura.secondary)
                            }.padding(12).background(Aura.mist, in: RoundedRectangle(cornerRadius: 25))
                        }.buttonStyle(BounceButtonStyle())
                            .frame(width: 230).rotationEffect(.degrees(Double(depth) * -6 + (depth == 0 ? Double(drag.width / 24) : 0)))
                            .scaleEffect(1 - Double(depth) * 0.055).offset(x: CGFloat(depth) * -16 + (depth == 0 ? drag.width : 0), y: CGFloat(depth) * 7)
                            .shadow(color: .black.opacity(0.12), radius: 13, y: 7).zIndex(Double(3 - depth))
                            .simultaneousGesture(DragGesture(minimumDistance: 24).onChanged { value in
                                if depth == 0 && abs(value.translation.width) > abs(value.translation.height) { drag = value.translation }
                            }.onEnded { value in
                                guard depth == 0 else { return }
                                withAnimation(reduceMotion ? nil : Aura.spring) {
                                    if abs(value.translation.width) > 65 { cardIndex = (cardIndex + 1) % photos.count; Haptics.tap() }
                                    drag = .zero
                                }
                            })
                    }
                }.frame(maxWidth: .infinity).frame(height: 325)
                    .accessibilityAction(named: "下一张回忆") { if !photos.isEmpty { cardIndex = (cardIndex + 1) % photos.count } }
                Button { showAlbum = true } label: { Label("查看全部 · 左右轻拨翻看", systemImage: "rectangle.stack").font(.caption).foregroundStyle(Aura.violet).frame(maxWidth: .infinity) }.padding(.vertical, 8)
            }
        }
    }
    private var milestones: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("一路走来的印记").font(.headline)
            milestoneRow("flag", current.kind == .elapsed ? "故事开始" : "开始记录", current.startDate.formatted(date: .abbreviated, time: .omitted), active: false)
            milestoneRow("circle.dotted", "此时此刻", current.kind == .elapsed ? "已经同行 \(current.daysElapsed) 天" : current.daysRemaining > 0 ? "还有 \(current.daysRemaining) 天，慢慢期待" : current.daysRemaining == 0 ? "期待的日子，就是今天" : "已过去 \(abs(current.daysRemaining)) 天，回忆仍在", active: true)
            if current.kind != .elapsed { milestoneRow("sparkles", current.kind == .anniversary ? "下一次纪念" : "约定的那一天", current.targetText, active: false) }
        }.padding(22).hyperGlass()
    }
    private func milestoneRow(_ icon: String, _ title: String, _ subtitle: String, active: Bool) -> some View {
        HStack(spacing: 16) {
            Image(systemName: icon).foregroundStyle(active ? .white : Aura.violet).frame(width: 38, height: 38)
                .background(active ? Aura.violet : Aura.violet.opacity(0.08), in: Circle())
            VStack(alignment: .leading, spacing: 5) {
                Text(title).font(.subheadline.weight(.medium))
                Text(subtitle).font(.caption).foregroundStyle(Aura.secondary)
            }
        }
    }
}

struct LiveCountdown: View {
    var target: Date
    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let total = max(0, Int(target.timeIntervalSince(context.date)))
            HStack(spacing: 8) {
                Image(systemName: "clock").foregroundStyle(Aura.violet)
                Text("时光正在靠近").font(.caption).foregroundStyle(Aura.secondary)
                Spacer()
                Text(String(format: "%02d : %02d : %02d", total % 86400 / 3600, total % 3600 / 60, total % 60))
                    .font(.system(.subheadline, design: .monospaced).weight(.medium)).monospacedDigit().foregroundStyle(Aura.violet)
            }.padding(17).hyperGlass(radius: 19)
        }.accessibilityLabel("目标日 \(target.formatted(date: .abbreviated, time: .omitted))")
    }
}

struct ShareSheet: UIViewControllerRepresentable {
    var items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController { UIActivityViewController(activityItems: items, applicationActivities: nil) }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
