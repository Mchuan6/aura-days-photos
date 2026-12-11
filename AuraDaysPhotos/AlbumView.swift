import SwiftUI
import PhotosUI

struct AlbumView: View {
    @EnvironmentObject private var store: AuraStore
    var eventID: UUID? = nil
    var presentedAsSheet = false
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var favoritesOnly = false
    @State private var newestFirst = true
    @State private var selectedPhoto: SavedPhoto?
    @State private var groupedByEvent = false

    private var filtered: [SavedPhoto] {
        store.photos.filter { photo in
            let eventTitle = store.events.first(where: { $0.id == photo.eventID })?.title ?? ""
            return (eventID == nil || photo.eventID == eventID) && (!favoritesOnly || photo.isFavorite)
                && (query.isEmpty || "\(photo.title) \(eventTitle)".localizedCaseInsensitiveContains(query))
        }.sorted { newestFirst ? $0.createdAt > $1.createdAt : $0.createdAt < $1.createdAt }
    }
    private var eventGroups: [CountdownEvent] { store.events.filter { event in filtered.contains { $0.eventID == event.id } } }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 24) {
                    header.auraEntrance()
                    HStack(spacing: 10) {
                        Image(systemName: "magnifyingglass").foregroundStyle(Aura.violet)
                        TextField("搜索照片名称或关联日子", text: $query).font(.subheadline)
                        if !query.isEmpty {
                            Button { query = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Aura.secondary) }.accessibilityLabel("清除搜索")
                        }
                    }.padding(15).hyperGlass(radius: 19).auraEntrance(1)
                    HStack(spacing: 10) {
                        filterPill("所有回忆", selected: !favoritesOnly) { favoritesOnly = false }
                        filterPill("我的珍藏", selected: favoritesOnly) { favoritesOnly = true }
                        Spacer()
                        Menu {
                            Button(newestFirst ? "最早导入优先" : "最近导入优先") { newestFirst.toggle() }
                            Toggle("按日子分组", isOn: $groupedByEvent)
                        } label: { Image(systemName: "slider.horizontal.3").frame(width: 44, height: 44).foregroundStyle(Aura.secondary) }
                        .accessibilityLabel("排序和分组")
                    }
                    if filtered.isEmpty {
                        AuraEmptyState(icon: "photo.on.rectangle.angled", title: query.isEmpty && !favoritesOnly ? "让回忆，有迹可循" : "没有找到照片", message: query.isEmpty && !favoritesOnly ? "导入喜欢的照片，为它命名，\n和一个特别的日子放在一起。" : "试试其他名称，或查看所有回忆。")
                    } else if groupedByEvent {
                        ForEach(eventGroups) { event in
                            VStack(alignment: .leading, spacing: 14) {
                                Text("\(event.emoji) \(event.title)").font(.headline)
                                photoGrid(filtered.filter { $0.eventID == event.id })
                            }
                        }
                        if filtered.contains(where: { $0.eventID == nil }) {
                            Text("日常片段").font(.headline)
                            photoGrid(filtered.filter { $0.eventID == nil })
                        }
                    } else { photoGrid(filtered) }
                    Label("仅导入你选择的照片 · 离线可用", systemImage: "lock.shield").font(.caption2).foregroundStyle(Aura.secondary).frame(maxWidth: .infinity).padding(.vertical, 10)
                }.auraPage().padding(.top, 22).padding(.bottom, 25)
            }.background(Aura.background)
                .navigationTitle("时光相册").navigationBarTitleDisplayMode(.inline)
                .toolbar(presentedAsSheet ? .visible : .hidden, for: .navigationBar)
                .toolbar { if presentedAsSheet { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } } } }
                .sheet(item: $selectedPhoto) { PhotoDetailView(photo: $0) }
        }
    }
    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 8) {
                Text("LIFE, IN LITTLE FRAMES").font(.caption2.bold()).tracking(2).foregroundStyle(Aura.violet)
                Text(eventID == nil ? "回忆有了形状" : "这一天的回忆").font(.system(size: 28, weight: .bold, design: .rounded))
                Text("\(filtered.count) 张照片 · 用照片，留住时光").font(.caption).foregroundStyle(Aura.secondary)
            }
            Spacer(minLength: 5)
            PhotoImportButton(eventID: eventID)
        }
    }
    private func filterPill(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button { Haptics.tap(); action() } label: {
            Text(title).font(.subheadline.weight(.medium)).padding(.horizontal, 15).padding(.vertical, 10)
                .foregroundStyle(selected ? Aura.violet : Aura.secondary)
                .background(selected ? Aura.violet.opacity(0.1) : .clear, in: Capsule())
        }.buttonStyle(BounceButtonStyle())
    }
    private func photoGrid(_ photos: [SavedPhoto]) -> some View {
        HStack(alignment: .top, spacing: 13) {
            photoColumn(photos.enumerated().filter { $0.offset.isMultiple(of: 2) }.map(\.element), tallFirst: true)
            photoColumn(photos.enumerated().filter { !$0.offset.isMultiple(of: 2) }.map(\.element), tallFirst: false)
        }
    }
    private func photoColumn(_ photos: [SavedPhoto], tallFirst: Bool) -> some View {
        LazyVStack(spacing: 15) {
            ForEach(Array(photos.enumerated()), id: \.element.id) { index, photo in
                Button { Haptics.tap(); selectedPhoto = photo } label: {
                    VStack(alignment: .leading, spacing: 9) {
                        LocalPhoto(name: photo.filename, maxPixels: 700)
                            .frame(height: (index.isMultiple(of: 2) == tallFirst) ? 225 : 174)
                            .clipShape(RoundedRectangle(cornerRadius: 23))
                            .overlay(alignment: .topTrailing) {
                                if photo.isFavorite {
                                    Image(systemName: "heart.fill").font(.caption).foregroundStyle(.white).padding(9).background(.black.opacity(0.2), in: Circle()).padding(9)
                                }
                            }
                        Text(photo.title).font(.subheadline.weight(.medium)).foregroundStyle(Aura.ink).lineLimit(1)
                        Text(photo.createdAt.formatted(.dateTime.month().day())).font(.caption2).foregroundStyle(Aura.secondary)
                    }
                }.buttonStyle(BounceButtonStyle()).auraEntrance(index)
            }
        }.frame(maxWidth: .infinity)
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
                if importing { VStack(spacing: 3) { ProgressView().tint(Aura.violet); Text("\(progress)/\(selection.count)").font(.system(size: 8)) } }
                else { Image(systemName: "plus").font(.title3.weight(.medium)) }
            }.foregroundStyle(Aura.violet).frame(width: 46, height: 46).background(Aura.violet.opacity(0.1), in: Circle())
        }.buttonStyle(BounceButtonStyle()).disabled(importing).accessibilityLabel("导入照片，最多二十张")
            .task(id: selection) {
                guard !selection.isEmpty else { return }
                importing = true; progress = 0
                var failures = 0
                for item in selection {
                    guard !Task.isCancelled else { break }
                    if let image = await ImageStore.image(from: item), !Task.isCancelled, let name = await ImageStore.saveAsync(image) {
                        guard !Task.isCancelled else { ImageStore.remove(named: name); break }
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
                        if let image { Image(uiImage: image).resizable().scaledToFit() }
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
                            } label: { Image(systemName: current.isFavorite ? "heart.fill" : "heart").foregroundStyle(Aura.violet) }.accessibilityLabel(current.isFavorite ? "取消珍藏" : "珍藏照片")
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
