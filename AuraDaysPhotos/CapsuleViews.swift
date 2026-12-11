import SwiftUI

struct CreateCapsuleView: View {
    @EnvironmentObject private var store: AuraStore
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var letter = ""
    @State private var date = Calendar.current.date(byAdding: .day, value: 7, to: Date()) ?? Date().addingTimeInterval(604800)
    @State private var photoID: UUID?
    @State private var error: String?
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    Image(systemName: "envelope").font(.system(size: 46, weight: .ultraLight)).foregroundStyle(Aura.sea).padding(.top, 16)
                    Text("把此刻，留给未来").font(.title.bold())
                    TextField("这封信的名字", text: $title).font(.title3.weight(.medium))
                        .onChange(of: title) { _, value in title = String(value.prefix(60)) }
                    TextField("未来的你，最近好吗？", text: $letter, axis: .vertical).lineLimit(7...14)
                        .onChange(of: letter) { _, value in letter = String(value.prefix(2000)) }
                        .padding(20).background(Aura.mist, in: RoundedRectangle(cornerRadius: 26))
                    DatePicker("约定开启时间", selection: $date, in: Date().addingTimeInterval(60)...)
                    Picker("附上一张照片", selection: $photoID) {
                        Text("不附照片").tag(nil as UUID?)
                        ForEach(store.photos) { photo in Text(photo.title).tag(Optional(photo.id)) }
                    }
                    Text("胶囊保存在这台设备，到约定时间后可在 App 内打开。卸载 App 会删除本机胶囊。")
                        .font(.caption).foregroundStyle(Aura.secondary)
                    if let error { Text(error).font(.subheadline).foregroundStyle(.red) }
                    PrimaryButton(title: "封存这封信", icon: "envelope.badge.shield.half.filled") {
                        guard date > Date() else { error = "请选择未来的开启时间。"; return }
                        store.addCapsule(TimeCapsule(title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                            letter: letter.trimmingCharacters(in: .whitespacesAndNewlines), unlockDate: date, photoID: photoID, photoFilename: store.photos.first(where: { $0.id == photoID })?.filename))
                        dismiss()
                    }.disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || letter.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }.auraPage().padding(.vertical, 22)
            }.background(Color.white).navigationTitle("新的时光胶囊").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } } }
        }
    }
}

struct CapsuleDetailView: View {
    @EnvironmentObject private var store: AuraStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let capsule: TimeCapsule
    @State private var opened = false
    @State private var confirmDelete = false
    var body: some View {
        NavigationStack {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                let unlocked = capsule.isUnlocked(at: context.date)
                ScrollView {
                    VStack(alignment: .leading, spacing: 25) {
                        Image(systemName: opened ? "envelope.open" : "envelope").font(.system(size: 60, weight: .ultraLight))
                            .foregroundStyle(Aura.sea).frame(maxWidth: .infinity).padding(.vertical, 30)
                        Text(capsule.title).font(.largeTitle.bold())
                        if opened && unlocked {
                            Text(capsule.letter).font(.system(.body, design: .serif)).lineSpacing(8).textSelection(.enabled)
                                .transition(.opacity.combined(with: .offset(y: 14)))
                            if let filename = capsule.photoFilename ?? store.photos.first(where: { $0.id == capsule.photoID })?.filename {
                                LocalPhoto(name: filename, maxPixels: 1600).frame(height: 280)
                                    .clipShape(RoundedRectangle(cornerRadius: 30))
                            }
                            Text("写于 \(capsule.createdAt.formatted(date: .abbreviated, time: .omitted))").font(.caption).foregroundStyle(Aura.secondary)
                        } else {
                            Text(unlocked ? "约定的时刻到了，看看过去的你留下了什么。" : "还没到约定的时间，让它再安静地待一会儿。")
                                .font(.body).foregroundStyle(Aura.secondary)
                            Text(capsule.unlockDate.formatted(date: .abbreviated, time: .shortened)).font(.headline).foregroundStyle(Aura.sea)
                            PrimaryButton(title: unlocked ? "打开这封信" : "等待约定的那一天", icon: unlocked ? "envelope.open" : "lock") {
                                withAnimation(reduceMotion ? nil : Aura.spring) { opened = true }
                                Haptics.success()
                            }.disabled(!unlocked)
                        }
                    }.auraPage().padding(.vertical, 20)
                }
            }.background(Color.white).navigationTitle("时光胶囊").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } }
                    ToolbarItem(placement: .topBarLeading) {
                        Button { confirmDelete = true } label: { Image(systemName: "trash") }.accessibilityLabel("删除胶囊")
                    }
                }
                .confirmationDialog("删除这个胶囊和其中的信？", isPresented: $confirmDelete, titleVisibility: .visible) {
                    Button("删除胶囊", role: .destructive) { store.deleteCapsule(capsule.id); dismiss() }
                }
        }
    }
}
