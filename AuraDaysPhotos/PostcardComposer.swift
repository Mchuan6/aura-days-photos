import SwiftUI

struct PostcardComposer: View {
    @EnvironmentObject private var store: AuraStore
    @Environment(\.dismiss) private var dismiss
    let photo: SavedPhoto
    @State private var image: UIImage?
    @State private var caption = "把这一刻，寄给未来。"
    @State private var warmPaper = false
    @State private var output: UIImage?
    @State private var share = false
    @State private var message: String?
    @State private var isSaving = false
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 23) {
                    GeometryReader { geometry in
                        postcard.frame(width: geometry.size.width, height: geometry.size.height)
                    }.aspectRatio(0.75, contentMode: .fit)
                        .shadow(color: .black.opacity(0.09), radius: 18, y: 8)
                    TextField("写在明信片上的话", text: $caption, axis: .vertical).lineLimit(2...4)
                        .onChange(of: caption) { _, value in caption = String(value.prefix(100)) }
                        .padding(17).background(Aura.mist, in: RoundedRectangle(cornerRadius: 22))
                    Toggle("暖白纸张", isOn: $warmPaper).tint(Aura.sea)
                    PrimaryButton(title: "导出明信片", icon: "square.and.arrow.up") {
                        if let image = render() { output = image; share = true }
                    }.disabled(image == nil || isSaving)
                    Button(isSaving ? "正在保存…" : "另存到我的回忆") {
                        guard !isSaving, let image = render() else { return }
                        let profile = store.activeProfile
                        isSaving = true
                        Task {
                            defer { isSaving = false }
                            guard let name = await ImageStore.saveAsync(image) else { message = "保存失败，请检查存储空间。"; return }
                            guard profile == store.activeProfile else { ImageStore.remove(named: name); return }
                            store.addPhoto(filename: name, eventID: photo.eventID)
                            Haptics.success()
                            message = "明信片已经保存在回忆中。"
                        }
                    }.font(.subheadline).foregroundStyle(Aura.sea).frame(maxWidth: .infinity).padding(.vertical, 7)
                        .disabled(image == nil || isSaving)
                }.auraPage().padding(.vertical, 22)
            }.background(Color.white).navigationTitle("一张明信片").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } } }
                .task { image = await ImageStore.load(named: photo.filename, maxPixels: 2400) }
                .sheet(isPresented: $share) { if let output { ShareSheet(items: [output]) } }
                .alert("明信片", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                    Button("好") { message = nil }
                } message: { Text(message ?? "") }
        }
    }
    private var postcard: some View {
        PostcardCanvas(image: image, title: photo.title, caption: caption,
                       date: photo.createdAt, warm: warmPaper)
    }
    private func render() -> UIImage? {
        guard image != nil else { return nil }
        let renderer = ImageRenderer(content: postcard.frame(width: 360, height: 480))
        renderer.scale = 3
        guard let result = renderer.uiImage else { message = "导出失败，请稍后再试。"; return nil }
        return result
    }
}

private struct PostcardCanvas: View {
    let image: UIImage?
    let title: String
    let caption: String
    let date: Date
    let warm: Bool
    var body: some View {
        GeometryReader { geometry in
            VStack(alignment: .leading, spacing: 10) {
                Group {
                    if let image { Image(uiImage: image).resizable().scaledToFill() }
                    else { Aura.mist.overlay { ProgressView() } }
                }.frame(width: max(1, geometry.size.width - 36), height: geometry.size.height * 0.60)
                    .clipped().clipShape(RoundedRectangle(cornerRadius: 21))
                Text(title).font(.system(.title3, design: .serif).weight(.medium)).lineLimit(1)
                Text(caption).font(.subheadline).lineLimit(3).lineSpacing(3)
                Spacer(minLength: 0)
                Text(date.formatted(date: .abbreviated, time: .omitted)).font(.caption2).foregroundStyle(Aura.secondary)
            }.padding(18).frame(width: geometry.size.width, height: geometry.size.height)
                .background(warm ? Color(hex: "FFF9EF") : Color.white, in: RoundedRectangle(cornerRadius: 29))
                .overlay { RoundedRectangle(cornerRadius: 29).strokeBorder(.black.opacity(0.045), lineWidth: 0.5) }
        }
    }
}
