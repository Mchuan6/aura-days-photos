import SwiftUI

struct PlayView: View {
    @EnvironmentObject private var store: AuraStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var openAlbum: () -> Void
    @State private var showDaily = false
    @State private var showCapsule = false
    @State private var showWorkshop = false
    @State private var selectedCapsule: TimeCapsule?
    @State private var drawnPhoto: SavedPhoto?
    @State private var showPhoto = false
    @State private var showPostcard = false
    @State private var flipped = false

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 24) {
                    HStack {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("时光室").font(.largeTitle.bold())
                            Text("把今天，玩成值得收藏的一页").font(.subheadline).foregroundStyle(Aura.secondary)
                        }
                        Spacer()
                        GlassIconButton(systemImage: "sun.max", label: "打开光影工坊") { showWorkshop = true }
                    }
                    dailyCard
                    randomMemory
                    capsuleSection
                }.auraPage().padding(.vertical, 18)
            }.background(Color.white).toolbar(.hidden, for: .navigationBar)
                .sheet(isPresented: $showDaily) { DailyEntryView() }
                .sheet(isPresented: $showCapsule) { CreateCapsuleView() }
                .sheet(item: $selectedCapsule) { CapsuleDetailView(capsule: $0) }
                .sheet(isPresented: $showWorkshop) { AIEditView(presentedAsSheet: true) }
                .sheet(isPresented: $showPhoto) { if let drawnPhoto { PhotoDetailView(photo: drawnPhoto) } }
                .sheet(isPresented: $showPostcard) { if let drawnPhoto { PostcardComposer(photo: drawnPhoto) } }
                .onChange(of: store.photos.map(\.id)) { _, ids in
                    if let drawnPhoto, !ids.contains(drawnPhoto.id) { self.drawnPhoto = nil; flipped = false }
                }
        }
    }
    private var dailyCard: some View {
        Button { showDaily = true; Haptics.tap() } label: {
            HStack(spacing: 18) {
                Text(store.play.entries.first(where: { Calendar.current.isDateInToday($0.date) })?.mood ?? "🌤️")
                    .font(.system(size: 36)).frame(width: 70, height: 70).background(.white.opacity(0.75), in: RoundedRectangle(cornerRadius: 24))
                VStack(alignment: .leading, spacing: 7) {
                    Text("今日留痕").font(.title3.bold()).foregroundStyle(Aura.ink)
                    Text(store.play.entries.contains(where: { Calendar.current.isDateInToday($0.date) }) ? "今天已经收藏，点这里补一句话" : "选个心情，给今天留一句话")
                        .font(.caption).foregroundStyle(Aura.secondary)
                    if store.play.streak() > 0 { Text("已连续记录 \(store.play.streak()) 天").font(.caption2).foregroundStyle(Aura.sea) }
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.caption).foregroundStyle(Aura.sea)
            }.padding(20).background(Aura.mist, in: RoundedRectangle(cornerRadius: 30, style: .continuous))
        }.buttonStyle(BounceButtonStyle())
    }
    private var randomMemory: some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack { Text("偶遇一张回忆").font(.title3.bold()); Spacer(); Text("\(store.photos.count) 张可翻看").font(.caption).foregroundStyle(Aura.secondary) }
            Button { draw() } label: {
                ZStack {
                    RoundedRectangle(cornerRadius: 30).fill(Aura.mist)
                    if flipped, let drawnPhoto {
                        LocalPhoto(name: drawnPhoto.filename, maxPixels: 1400)
                        LinearGradient(colors: [.clear, .black.opacity(0.6)], startPoint: .center, endPoint: .bottom)
                        VStack(alignment: .leading) {
                            Spacer()
                            Text(drawnPhoto.title).font(.title3.bold())
                            Text(drawnPhoto.createdAt.formatted(date: .abbreviated, time: .omitted)).font(.caption)
                        }.foregroundStyle(.white).padding(22).frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        VStack(spacing: 14) {
                            Image(systemName: "rectangle.on.rectangle.angled").font(.system(size: 44, weight: .ultraLight))
                            Text(store.photos.isEmpty ? "先导入几张照片" : "轻点，遇见某个瞬间").font(.headline)
                        }.foregroundStyle(Aura.sea)
                    }
                }.frame(height: 280).clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
                    .rotation3DEffect(.degrees(flipped ? 0 : -8), axis: (x: 0, y: 1, z: 0))
            }.buttonStyle(BounceButtonStyle()).accessibilityLabel(store.photos.isEmpty ? "导入照片" : "随机抽取一张回忆")
            if drawnPhoto != nil {
                HStack {
                    Button("查看原图") { showPhoto = true }
                    Spacer()
                    Button { draw() } label: { Label("再翻一张", systemImage: "shuffle") }
                    Spacer()
                    Button("做明信片") { showPostcard = true }
                }.font(.caption.weight(.medium)).tint(Aura.sea).padding(.vertical, 8)
            }
        }
    }
    private var capsuleSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("寄给未来的自己").font(.title3.bold())
                Spacer()
                GlassIconButton(systemImage: "plus", label: "封存新的时光胶囊") { showCapsule = true }
            }
            if store.play.capsules.isEmpty {
                Button { showCapsule = true } label: {
                    HStack(spacing: 16) {
                        Image(systemName: "envelope.badge.shield.half.filled").font(.title).foregroundStyle(Aura.sea)
                        VStack(alignment: .leading, spacing: 6) {
                            Text("封存一个时光胶囊").font(.headline).foregroundStyle(Aura.ink)
                            Text("写一封信，选一个未来打开的日期").font(.caption).foregroundStyle(Aura.secondary)
                        }
                        Spacer()
                    }.padding(23).hyperGlass(radius: 28)
                }.buttonStyle(BounceButtonStyle())
            }
            ForEach(store.play.capsules.sorted { $0.unlockDate < $1.unlockDate }) { capsule in
                Button { selectedCapsule = capsule; Haptics.tap() } label: {
                    HStack(spacing: 15) {
                        Image(systemName: capsule.isUnlocked() ? "envelope.open" : "envelope").font(.title2)
                            .foregroundStyle(Aura.sea).frame(width: 50, height: 54).background(Aura.mist, in: RoundedRectangle(cornerRadius: 18))
                        VStack(alignment: .leading, spacing: 6) {
                            Text(capsule.title).font(.headline).foregroundStyle(Aura.ink).lineLimit(1)
                            Text(capsule.isUnlocked() ? "已经可以打开" : "\(capsule.unlockDate.formatted(date: .abbreviated, time: .shortened)) 开启")
                                .font(.caption).foregroundStyle(Aura.secondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(Aura.secondary)
                    }.padding(.vertical, 6)
                }.buttonStyle(BounceButtonStyle())
            }
        }
    }
    private func draw() {
        guard !store.photos.isEmpty else { openAlbum(); return }
        let pool = store.photos.filter { $0.id != drawnPhoto?.id }
        drawnPhoto = (pool.isEmpty ? store.photos : pool).randomElement()
        withAnimation(reduceMotion ? nil : .spring(response: 0.5, dampingFraction: 0.7)) { flipped = true }
        Haptics.tap()
    }
}

struct DailyEntryView: View {
    @EnvironmentObject private var store: AuraStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var mood = "🌤️"
    @State private var note = ""
    @State private var saved = false
    private let moods = ["🌤️", "🌷", "🤩", "🌧️", "🌿", "🌙"]
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 25) {
                    Text(Date().formatted(.dateTime.month().day().weekday(.wide))).font(.subheadline).foregroundStyle(Aura.secondary)
                    Text("今天，是什么颜色？").font(.title.bold())
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 72))], spacing: 14) {
                        ForEach(moods, id: \.self) { item in
                            Button { mood = item; Haptics.tap(); saved = false } label: {
                                Text(item).font(.system(size: 34)).frame(maxWidth: .infinity).frame(height: 75)
                                    .background(mood == item ? Aura.sea.opacity(0.13) : Aura.mist, in: RoundedRectangle(cornerRadius: 23))
                                    .scaleEffect(mood == item && !reduceMotion ? 1.06 : 1)
                            }.buttonStyle(BounceButtonStyle()).accessibilityAddTraits(mood == item ? .isSelected : [])
                        }
                    }
                    TextField("一句话也可以留住今天", text: $note, axis: .vertical).lineLimit(5...9)
                        .onChange(of: note) { _, value in note = String(value.prefix(500)); saved = false }
                        .padding(19).background(Aura.mist, in: RoundedRectangle(cornerRadius: 26))
                    PrimaryButton(title: saved ? "今天已经收藏好" : "收藏今天", icon: saved ? "checkmark" : "sparkles") {
                        store.recordToday(mood: mood, note: note)
                        withAnimation(reduceMotion ? nil : Aura.spring) { saved = true }
                    }
                    if saved { Label("已保存在本机，随时可以再补一句话。", systemImage: "checkmark.seal").font(.subheadline).foregroundStyle(Aura.sea).transition(.opacity.combined(with: .scale(scale: 0.95))) }
                    ForEach(store.play.entries.filter { !Calendar.current.isDateInToday($0.date) }.prefix(7)) { entry in
                        VStack(alignment: .leading, spacing: 8) {
                            Text("\(entry.mood)  \(entry.date.formatted(date: .abbreviated, time: .omitted))").font(.subheadline.weight(.medium))
                            if !entry.note.isEmpty { Text(entry.note).font(.subheadline).foregroundStyle(Aura.secondary) }
                        }.padding(.vertical, 6)
                    }
                }.auraPage().padding(.vertical, 22)
            }.background(Color.white).navigationTitle("今日留痕").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } } }
                .onAppear {
                    if let entry = store.play.entries.first(where: { Calendar.current.isDateInToday($0.date) }) { mood = entry.mood; note = entry.note }
                }
        }
    }
}
