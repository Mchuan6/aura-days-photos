import SwiftUI
import PhotosUI

/// AI 修图页（Dock 第三项）：选图 → 说一句话 → GPT-4o Vision 给修图方案。
/// v1 不承诺像素级重绘：模型返回修图参数与描述，正式重绘接图像模型时换同一接口。
struct AIEditView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var picker: PhotosPickerItem?
    @State private var image: UIImage?
    @State private var instruction = "消除杂乱游客，增强落日光影"
    @State private var result = ""
    @State private var isWorking = false
    @State private var error = ""

    private let presets = ["一键美化", "去路人", "换背景", "老照片修复", "风格迁移", "智能抠图"]

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    // 顶部模型切换（需求：GPT-4o / DeepSeek / 本地）
                    Picker("模型", selection: .constant(0)) {
                        Text("GPT-4o").tag(0)
                        Text("DeepSeek").tag(1)
                        Text("本地模型").tag(2)
                    }
                    .pickerStyle(.segmented)

                    // 选图区
                    ZStack {
                        if let image {
                            Image(uiImage: image).resizable().scaledToFill()
                        } else {
                            Aura.heroGradient
                            VStack(spacing: 8) {
                                Image(systemName: "photo.on.rectangle.angled").font(.system(size: 32)).foregroundStyle(.white)
                                Text("点这里选一张照片").font(.system(size: 14, weight: .medium, design: .rounded)).foregroundStyle(.white)
                            }
                        }
                    }
                    .frame(height: 260)
                    .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).stroke(Aura.iridescent, lineWidth: 0.5))
                    .overlay(alignment: .bottomTrailing) {
                        PhotosPicker(selection: $picker, matching: .images) {
                            Label("换图", systemImage: "photo")
                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                                .padding(.horizontal, 12).padding(.vertical, 8)
                                .background(.ultraThinMaterial, in: Capsule())
                        }
                        .buttonStyle(.plain).padding(12)
                    }

                    // 指令输入
                    VStack(alignment: .leading, spacing: 10) {
                        Text("告诉 AI 你想怎么修").font(.system(size: 15, weight: .semibold, design: .rounded))
                        TextField("把天空换成晚霞…", text: $instruction, axis: .vertical)
                            .font(.system(size: 15, design: .rounded)).lineLimit(3)
                            .padding(14).hyperGlass(radius: 18)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(presets, id: \.self) { p in
                                    Button(p) { instruction = p == "去路人" ? "消除杂乱游客，增强落日光影" : p }
                                        .font(.system(size: 13, weight: .medium, design: .rounded))
                                        .padding(.horizontal, 12).padding(.vertical, 8)
                                        .glassCapsule()
                                }
                            }
                        }
                        Button {
                            Task { await run() }
                        } label: {
                            HStack {
                                if isWorking { ProgressView().tint(.white) }
                                Text(isWorking ? "生成中…" : "⚡ 一键生成").font(.system(size: 15, weight: .bold, design: .rounded))
                            }
                            .foregroundStyle(.white).frame(maxWidth: .infinity).padding(.vertical, 14)
                            .background(Aura.violet, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        }
                        .buttonStyle(.plain).disabled(isWorking || image == nil)
                        if image == nil {
                            Text("先选一张照片，再点一键生成。").font(.system(size: 12)).foregroundStyle(Aura.tertiary)
                        }
                        if !error.isEmpty {
                            Text(error).font(.system(size: 13)).foregroundStyle(.red)
                        }
                        if !result.isEmpty {
                            Text(result).font(.system(size: 14)).lineSpacing(6)
                                .padding(16).hyperGlass(radius: 20)
                        }
                    }
                    Spacer(minLength: 110)
                }
                .padding(.horizontal, 20).padding(.top, 8)
            }
            .navigationTitle("AI 修图")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("完成") { dismiss() } } }
            .onChange(of: picker) { _, item in
                Task { image = await ImageStore.image(from: item) }
            }
        }
    }

    private func run() async {
        guard let image else { return }
        isWorking = true; error = ""; result = ""
        defer { isWorking = false }
        do {
            result = try await AIService.shared.retouch(image: image, instruction: instruction)
        } catch {
            self.error = error.localizedDescription
        }
    }
}
