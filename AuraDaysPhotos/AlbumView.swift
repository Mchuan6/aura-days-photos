import SwiftUI
import PhotosUI

private struct GalleryFrame: Identifiable {
    let id: String
    let title: String
    let caption: String
    let photo: SavedPhoto?

    init(photo: SavedPhoto) {
        self.photo = photo
        id = photo.id.uuidString
        title = photo.title
        caption = photo.createdAt.formatted(.dateTime.month().day().locale(Locale(identifier: "zh_CN")))
    }

    init(asset: String, title: String) {
        id = asset
        self.title = title
        caption = "示例相册"
        photo = nil
    }

    static let examples = [
        GalleryFrame(asset: "StationCat", title: "海边的午后"),
        GalleryFrame(asset: "SeasideCafe", title: "咖啡放凉之前"),
        GalleryFrame(asset: "ShoreFlowers", title: "沿岸的小花"),
        GalleryFrame(asset: "CoastalRail", title: "沿海列车"),
        GalleryFrame(asset: "EveningSea", title: "落日时分")
    ]
}

struct AlbumView: View {
    @EnvironmentObject private var store: AuraStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var eventID: UUID? = nil
    var presentedAsSheet = false
    @State private var query = ""
    @State private var showSearch = false
    @State private var favoritesOnly = false
    @State private var newestFirst = true
    @State private var activeGroup = GroupFilter.all
    @State private var selectedPhoto: SavedPhoto?
    @State private var focusedID: String?

    private enum GroupFilter: Hashable {
        case all, unlinked, event(UUID)
        func includes(_ photo: SavedPhoto) -> Bool {
            switch self {
            case .all: return true
            case .unlinked: return photo.eventID == nil
            case .event(let id): return photo.eventID == id
            }
        }
    }

    private var showingExamples: Bool { store.photos.isEmpty && eventID == nil }
    private var frames: [GalleryFrame] {
        if showingExamples { return GalleryFrame.examples }
        let titles = Dictionary(uniqueKeysWithValues: store.events.map { ($0.id, $0.title) })
        let search = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let photos = store.photos.filter { photo in
            let relatedTitle = photo.eventID.flatMap { titles[$0] } ?? ""
            return (eventID == nil || photo.eventID == eventID)
                && activeGroup.includes(photo)
                && (!favoritesOnly || photo.isFavorite)
                && (search.isEmpty || "\(photo.title) \(relatedTitle)".localizedCaseInsensitiveContains(search))
        }
        return photos.sorted { newestFirst ? $0.createdAt > $1.createdAt : $0.createdAt < $1.createdAt }
            .map(GalleryFrame.init(photo:))
    }

    var body: some View {
        let items = frames
        return NavigationStack {
            GeometryReader { viewport in
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 15) {
                        header
                        if showSearch && !showingExamples {
                            HStack {
                                Image(systemName: "magnifyingglass").foregroundStyle(Aura.sea)
                                TextField("照片名称或日子", text: $query).submitLabel(.search)
                                Button("取消") { showSearch = false; query = "" }
                            }.padding(.horizontal, 16).frame(minHeight: 48).background(Aura.mist, in: Capsule())
                        }
                        if items.isEmpty {
                            AuraEmptyState(icon: "photo.on.rectangle.angled", title: "这里还没有照片",
                                           message: "点击右上角导入照片，或调整当前筛选。")
                        } else {
                            filmViewer(items, size: viewport.size)
                        }
                    }.auraPage().padding(.top, 12).padding(.bottom, 8)
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .background(Aura.background)
            .toolbar(.hidden, for: .navigationBar)
            .sheet(item: $selectedPhoto) { PhotoDetailView(photo: $0) }
            .onChange(of: store.events.map(\.id)) { _, ids in
                if case .event(let id) = activeGroup, !ids.contains(id) { activeGroup = .all }
            }
        }
    }

    private var header: some View {
        HStack {
            Text(eventID == nil ? "回忆" : "关联回忆").font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
            Spacer()
            if !showingExamples {
                Menu {
                    Button { showSearch = true } label: { Label("搜索照片", systemImage: "magnifyingglass") }
                    Toggle("只看珍藏", isOn: $favoritesOnly)
                    Button { newestFirst.toggle() } label: { Label(newestFirst ? "最早导入优先" : "最近导入优先", systemImage: "arrow.up.arrow.down") }
                    if eventID == nil {
                        Picker("按日子查看", selection: $activeGroup) {
                            Text("全部日子").tag(GroupFilter.all)
                            Text("日常片段").tag(GroupFilter.unlinked)
                            ForEach(store.events) { event in Text(event.title).tag(GroupFilter.event(event.id)) }
                        }
                    }
                } label: { Image(systemName: "slider.horizontal.3").frame(width: 44, height: 44) }
                .foregroundStyle(favoritesOnly || activeGroup != .all ? Aura.sea : Aura.secondary)
                .accessibilityLabel("搜索和筛选照片")
            }
            PhotoImportButton(eventID: eventID)
            if presentedAsSheet { GlassIconButton(systemImage: "xmark", label: "关闭相册") { dismiss() } }
        }
    }

    private func filmViewer(_ items: [GalleryFrame], size: CGSize) -> some View {
        let selection = Binding<String>(
            get: { items.first(where: { $0.id == focusedID })?.id ?? items[0].id },
            set: { focusedID = $0 }
        )
        let selected = selection.wrappedValue
        let index = items.firstIndex(where: { $0.id == selected }) ?? 0
        let availableWidth = min(max(size.width - 36, 1), 680)
        let height = max(230, min(availableWidth * 1.22, size.height - 185, 600))
        return VStack(spacing: 13) {
            TabView(selection: selection) {
                ForEach(items) { frame in
                    pictureCard(frame).tag(frame.id)
                }
            }.tabViewStyle(.page(indexDisplayMode: .never))
                .frame(height: height)
                .clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))

            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 8) {
                        ForEach(items) { frame in
                            let active = frame.id == selected
                            Button {
                                Haptics.tap()
                                withAnimation(reduceMotion ? nil : Aura.spring) { focusedID = frame.id }
                            } label: {
                                frameImage(frame, maxPixels: 220)
                                    .frame(width: min(74, max(46, (availableWidth - 36) / 5)), height: 62)
                                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                    .padding(2)
                                    .overlay {
                                        if active {
                                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                                .strokeBorder(Aura.sea, lineWidth: 2)
                                        }
                                    }
                            }.id(frame.id).buttonStyle(BounceButtonStyle())
                                .accessibilityLabel(frame.title).accessibilityAddTraits(active ? .isSelected : [])
                        }
                    }.padding(.vertical, 2)
                }
                .onChange(of: selected, initial: true) { _, id in
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.22)) { proxy.scrollTo(id, anchor: .center) }
                }
            }
            Text("\(index + 1) / \(items.count)").font(.caption.monospacedDigit()).foregroundStyle(Aura.secondary)
                .accessibilityLabel("第 \(index + 1) 张，共 \(items.count) 张")
        }
    }

    private func pictureCard(_ frame: GalleryFrame) -> some View {
        ZStack(alignment: .bottomLeading) {
            frameImage(frame, maxPixels: 1400)
            LinearGradient(stops: [
                .init(color: .clear, location: 0.5),
                .init(color: .black.opacity(0.65), location: 1)
            ], startPoint: .top, endPoint: .bottom)
            VStack(alignment: .leading, spacing: 5) {
                Text(frame.title).font(.title3.bold()).lineLimit(2)
                Text(frame.caption).font(.caption.weight(.medium))
            }.foregroundStyle(.white).padding(.leading, 22).padding(.trailing, 80).padding(.bottom, 20)
        }
        .clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
        .overlay {
            if let photo = frame.photo {
                Button { selectedPhoto = photo } label: {
                    Color.clear.contentShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
                }.buttonStyle(.plain).accessibilityLabel("打开照片，\(frame.title)")
            }
        }
        .overlay(alignment: .bottomTrailing) {
            if let photo = frame.photo {
                Button {
                    var updated = photo
                    updated.isFavorite.toggle()
                    store.updatePhoto(updated)
                    Haptics.tap()
                } label: {
                    Image(systemName: photo.isFavorite ? "heart.fill" : "heart")
                        .foregroundStyle(.white).frame(width: 46, height: 46)
                        .background(.black.opacity(0.3), in: Circle())
                        .overlay { Circle().strokeBorder(.white.opacity(0.6), lineWidth: 1) }
                }.buttonStyle(BounceButtonStyle()).padding(14)
                    .accessibilityLabel(photo.isFavorite ? "取消珍藏" : "珍藏照片")
            }
        }
    }

    @ViewBuilder
    private func frameImage(_ frame: GalleryFrame, maxPixels: Int) -> some View {
        if let photo = frame.photo {
            LocalPhoto(name: photo.filename, maxPixels: maxPixels)
        } else {
            GeometryReader { geometry in
                Image(frame.id).resizable().scaledToFill()
                    .frame(width: geometry.size.width, height: geometry.size.height).clipped()
            }.accessibilityHidden(true)
        }
    }
}

struct PhotoImportButton: View {
    @EnvironmentObject private var store: AuraStore
    var eventID: UUID? = nil
    @State private var selection: [PhotosPickerItem] = []
    @State private var importing = false
    @State private var progress = 0
    @State private var error: String?
    var body: some View {
        PhotosPicker(selection: $selection, maxSelectionCount: 20, matching: .images) {
            Group {
                if importing { VStack(spacing: 3) { ProgressView().tint(Aura.sea); Text("\(progress)/\(selection.count)").font(.system(size: 8)) } }
                else { Image(systemName: "photo.badge.plus").font(.title3.weight(.medium)) }
            }.foregroundStyle(Aura.sea).frame(width: 46, height: 46).glassCapsule()
        }.buttonStyle(BounceButtonStyle()).disabled(importing).accessibilityLabel("导入照片，最多二十张")
            .task(id: selection) {
                guard !selection.isEmpty else { return }
                let profile = store.activeProfile
                importing = true; progress = 0
                var failures = 0
                for item in selection {
                    guard !Task.isCancelled else { break }
                    if let image = await ImageStore.image(from: item), !Task.isCancelled, let name = await ImageStore.saveAsync(image) {
                        guard !Task.isCancelled && profile == store.activeProfile else { ImageStore.remove(named: name); break }
                        let validID = store.events.contains(where: { $0.id == eventID }) ? eventID : nil
                        store.addPhoto(filename: name, eventID: validID)
                    } else if !Task.isCancelled { failures += 1 }
                    progress += 1
                }
                importing = false
                if failures > 0 { error = "\(failures) 张照片未能导入，其余已保存。请检查照片是否已从 iCloud 下载，以及本机存储空间。" }
                else if !Task.isCancelled { Haptics.success() }
                selection = []
            }
            .alert("导入照片", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
                Button("好") { error = nil }
            } message: { Text(error ?? "") }
    }
}

struct PhotoDetailView: View {
    @EnvironmentObject private var store: AuraStore
    @Environment(\.dismiss) private var dismiss
    var photo: SavedPhoto
    @State private var title = ""
    @State private var relatedEvent: UUID?
    @State private var image: UIImage?
    @State private var loaded = false
    @State private var showShare = false
    @State private var showEdit = false
    @State private var confirmDelete = false
    private var current: SavedPhoto { store.photos.first(where: { $0.id == photo.id }) ?? photo }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    Group {
                        if let image { Image(uiImage: image).resizable().scaledToFit().clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous)) }
                        else if loaded { AuraEmptyState(icon: "photo", title: "无法读取这张照片", message: "本机照片文件可能已丢失，请重新导入。") }
                        else { ProgressView().frame(height: 240) }
                    }.frame(maxWidth: .infinity).clipShape(RoundedRectangle(cornerRadius: 25))
                    VStack(alignment: .leading, spacing: 15) {
                        TextField("给回忆起个名字", text: $title).font(.title3.bold()).onChange(of: title) { _, value in title = String(value.prefix(80)) }
                        Divider()
                        Picker("关联日子", selection: $relatedEvent) {
                            Text("日常片段").tag(nil as UUID?)
                            ForEach(store.events) { event in Text("\(event.emoji) \(event.title)").tag(Optional(event.id)) }
                        }.font(.subheadline)
                        Text("导入于 \(photo.createdAt.formatted(date: .abbreviated, time: .shortened))").font(.caption).foregroundStyle(Aura.secondary)
                    }.padding(20).hyperGlass()
                    PrimaryButton(title: "在光影工坊调色", icon: "wand.and.stars") { showEdit = true }.disabled(image == nil)
                    Text("调色会另存一张照片，保留这份原始回忆。").font(.caption).foregroundStyle(Aura.secondary)
                }.auraPage().padding(.vertical, 20)
            }.background(Aura.background).navigationTitle("一份回忆").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("完成") { saveMetadata(); dismiss() } }
                    ToolbarItem(placement: .topBarTrailing) {
                        HStack {
                            Button {
                                var value = current; value.isFavorite.toggle(); store.updatePhoto(value); Haptics.tap()
                            } label: { Image(systemName: current.isFavorite ? "heart.fill" : "heart").foregroundStyle(Aura.sea) }.accessibilityLabel(current.isFavorite ? "取消珍藏" : "珍藏照片")
                            Menu {
                                Button { showShare = true } label: { Label("分享照片", systemImage: "square.and.arrow.up") }.disabled(image == nil)
                                Button(role: .destructive) { confirmDelete = true } label: { Label("删除本机副本", systemImage: "trash") }
                            } label: { Image(systemName: "ellipsis").frame(width: 44, height: 44) }.accessibilityLabel("更多照片操作")
                        }
                    }
                }
                .task { title = current.title; relatedEvent = current.eventID; image = await ImageStore.load(named: photo.filename, maxPixels: 2400); loaded = true }
                .onDisappear { saveMetadata() }
                .sheet(isPresented: $showShare) { if let image { ShareSheet(items: [image]) } }
                .sheet(isPresented: $showEdit) { AIEditView(initialImage: image, eventID: relatedEvent, presentedAsSheet: true) }
                .confirmationDialog("删除本机照片副本？系统相册中的原图不受影响。", isPresented: $confirmDelete, titleVisibility: .visible) {
                    Button("删除副本", role: .destructive) { store.deletePhoto(current); dismiss() }
                }
        }
    }
    private func saveMetadata() {
        var value = current
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { value.title = trimmed }
        value.eventID = relatedEvent
        store.updatePhoto(value)
    }
}
