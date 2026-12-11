import SwiftUI
import PhotosUI

struct AIEditView: View {
    @EnvironmentObject private var store: AuraStore
    @Environment(\.dismiss) private var dismiss
    var initialImage: UIImage? = nil
    var eventID: UUID? = nil
    var presentedAsSheet = false
    @State private var picker: PhotosPickerItem?
    @State private var image: UIImage?
    @State private var rendered: UIImage?
    @State private var look: PhotoLook = .original
    @State private var intensity = 0.8
    @State private var compare = false
    @State private var isRendering = false
    @State private var isWorking = false
    @State private var isSaving = false
    @State private var instruction = "从光线、构图和色彩给这张照片一些建议"
    @State private var result = ""
    @State private var message: String?
    @State private var showAPI = false
    @State private var confirmAI = false
    @State private var showShare = false
    @State private var aiTask: Task<Void, Never>?

    private var renderID: String { "\(look.rawValue)-\(intensity)-\(image.map { ObjectIdentifier($0).hashValue } ?? 0)" }
    private var outputImage: UIImage? { rendered ?? image }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 25) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("光影工坊").font(.system(size: 28, weight: .bold, design: .rounded))
                        Text("本地调色，原片始终保留").font(.caption).foregroundStyle(Aura.secondary)
                    }.auraEntrance()
                    photoPreview.auraEntrance(1)
                    if image != nil {
                        looks.auraEntrance(2)
                        HStack(spacing: 12) {
                            Text("浓度").font(.caption).foregroundStyle(Aura.secondary)
                            Slider(value: $intensity, in: 0...1).tint(Aura.sea).disabled(look == .original)
                                .accessibilityLabel("滤镜浓度")
                            Text("\(Int(intensity * 100))%").font(.caption.monospacedDigit()).frame(width: 40)
                        }.padding(.horizontal, 4)
                        PrimaryButton(title: isRendering ? "正在调色…" : isSaving ? "正在保存…" : "保存到回忆", icon: "square.and.arrow.down") { Task { await save() } }
                            .disabled(isRendering || isWorking || isSaving)
                        Button { showShare = true } label: {
                            Label("分享图片 / 存储到系统相册", systemImage: "square.and.arrow.up").font(.subheadline).foregroundStyle(Aura.sea).frame(maxWidth: .infinity)
                        }.padding(.vertical, 5).disabled(isRendering)
                        aiCard.auraEntrance(3)
                    } else {
                        AuraEmptyState(icon: "sun.max", title: "每一张照片，都有自己的光", message: "选一张照片，试试柔光、落日、胶片与黑白。\n无需联网，也不用 API 密钥。")
                    }
                }.auraPage().padding(.top, 22).padding(.bottom, 30)
            }.background(Aura.background)
                .toolbar(presentedAsSheet ? .visible : .hidden, for: .navigationBar)
                .navigationTitle("光影工坊").navigationBarTitleDisplayMode(.inline)
                .toolbar { if presentedAsSheet { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } } } }
                .onAppear { if image == nil { image = initialImage } }
                .task(id: picker) {
                    guard let picker else { return }
                    guard let selected = await ImageStore.image(from: picker), !Task.isCancelled else { message = "图片读取失败，请重新选择。"; return }
                    aiTask?.cancel(); result = ""; rendered = nil; look = .original; image = selected
                }
                .task(id: renderID) {
                    guard let image else { return }
                    isRendering = true
                    // Coalesce slider changes; stale renders cannot overwrite a new selection.
                    do { try await Task.sleep(for: .milliseconds(90)) } catch { return }
                    let result = await PhotoRenderer.shared.render(image, look: look, intensity: intensity)
                    guard !Task.isCancelled else { return }
                    rendered = result; isRendering = false
                    if result == nil { message = "调色失败，请重新选择照片。" }
                }
                .onDisappear { aiTask?.cancel() }
                .sheet(isPresented: $showAPI) { APISettingsView() }
                .sheet(isPresented: $showShare) { if let outputImage { ShareSheet(items: [outputImage]) } }
                .alert("光影工坊", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                    Button("好") { message = nil }
                } message: { Text(message ?? "") }
                .confirmationDialog("将这张照片和输入内容发送给 OpenAI？", isPresented: $confirmAI, titleVisibility: .visible) {
                    Button("发送并获取建议") { aiTask = Task { await runAI() } }
                } message: { Text("使用你配置的 API 密钥，可能产生服务费用。AI 返回文字建议。") }
        }
    }
    private var photoPreview: some View {
        ZStack {
            if let currentImage = compare ? image : outputImage {
                Image(uiImage: currentImage).resizable().scaledToFit().frame(maxWidth: .infinity).frame(height: 320)
                    .background(Aura.ink.opacity(0.04))
            } else {
                HeroBackground(imageName: nil).frame(height: 300)
                PhotosPicker(selection: $picker, matching: .images) {
                    VStack(spacing: 12) {
                        Image(systemName: "plus").font(.system(size: 30, weight: .ultraLight))
                        Text("选择一张照片").font(.headline)
                    }.foregroundStyle(.white).frame(maxWidth: .infinity).frame(height: 300)
                }.buttonStyle(BounceButtonStyle())
            }
        }.clipShape(RoundedRectangle(cornerRadius: 29))
            .overlay(alignment: .bottom) {
                if image != nil {
                    HStack {
                        Toggle("对比原片", isOn: $compare).toggleStyle(.button).font(.caption.weight(.medium)).tint(Aura.sea)
                            .padding(8).background(.regularMaterial, in: Capsule())
                        Spacer()
                        PhotosPicker(selection: $picker, matching: .images) { Label("换一张", systemImage: "photo").font(.caption.weight(.medium)).padding(12).glassCapsule() }
                    }.padding(13)
                }
            }
    }
    private var looks: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(PhotoLook.allCases) { item in
                    Button { Haptics.tap(); look = item; compare = false } label: {
                        VStack(spacing: 9) {
                            Image(systemName: item.icon).font(.system(size: 22, weight: .light)).frame(width: 57, height: 57)
                                .background(look == item ? Aura.sea : Aura.sea.opacity(0.07), in: RoundedRectangle(cornerRadius: 19))
                                .foregroundStyle(look == item ? .white : Aura.sea)
                            Text(item.rawValue).font(.caption.weight(.medium)).foregroundStyle(look == item ? Aura.sea : Aura.secondary)
                        }
                    }.buttonStyle(BounceButtonStyle()).accessibilityAddTraits(look == item ? .isSelected : [])
                }
            }
        }
    }
    private var aiCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Label("AI 照片建议", systemImage: "sparkles").font(.headline)
                Spacer()
                Button("设置") { showAPI = true }.font(.caption).foregroundStyle(Aura.sea)
            }
            Text("想听听这张照片的另一种可能？GPT-4o 可以分析光线、构图与色彩，提供文字建议。")
                .font(.subheadline).foregroundStyle(Aura.secondary).lineSpacing(4)
            TextField("想问些什么？", text: $instruction, axis: .vertical).font(.subheadline).lineLimit(2...4)
                .onChange(of: instruction) { _, value in instruction = String(value.prefix(800)) }
                .padding(14).background(Aura.sea.opacity(0.05), in: RoundedRectangle(cornerRadius: 16))
            Button {
                if isWorking { aiTask?.cancel() }
                else if KeychainStore.shared.readAPI("openai_api_key", profile: store.activeProfile).isEmpty { showAPI = true }
                else { confirmAI = true }
            } label: {
                HStack {
                    if isWorking { ProgressView().tint(Aura.sea) }
                    Text(isWorking ? "取消请求" : "获取照片建议").font(.subheadline.weight(.semibold))
                    Image(systemName: isWorking ? "xmark" : "arrow.up.right")
                }.foregroundStyle(Aura.sea).frame(maxWidth: .infinity).padding(.vertical, 10)
            }.disabled(instruction.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            if !result.isEmpty { Divider(); Text(result).font(.subheadline).lineSpacing(6).textSelection(.enabled) }
        }.padding(22).hyperGlass()
    }
    private func save() async {
        guard !isSaving else { return }
        let profile = store.activeProfile
        isSaving = true
        defer { isSaving = false }
        guard let outputImage, let filename = await ImageStore.saveAsync(outputImage) else { message = "保存失败，请检查存储空间。"; return }
        guard profile == store.activeProfile else { ImageStore.remove(named: filename); return }
        let validID = store.events.contains(where: { $0.id == eventID }) ? eventID : nil
        store.addPhoto(filename: filename, eventID: validID)
        Haptics.success(); message = "已保存到「回忆」，原片保持不变。"
    }
    private func runAI() async {
        guard let image = outputImage, !isWorking else { return }
        let profile = store.activeProfile
        isWorking = true
        defer { isWorking = false }
        do {
            let text = try await AIService.shared.photoAdvice(image: image, instruction: instruction, profile: profile)
            try Task.checkCancellation(); if profile == store.activeProfile { result = text }
        } catch is CancellationError { }
        catch { if !Task.isCancelled { message = error.localizedDescription } }
    }
}
