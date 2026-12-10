import SwiftUI
import PhotosUI

/// 自定义背景图：PhotosPicker 选图 → JPEG 存 Documents → 模型只记文件名。
/// 没选图时 Hero 用渐变占位（巴黎黄昏渐变），不依赖任何网络图片。
enum ImageStore {
    static func save(_ image: UIImage) -> String? {
        guard let data = image.jpegData(compressionQuality: 0.85) else { return nil }
        let name = "hero-\(UUID().uuidString).jpg"
        let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(name)
        do {
            try data.write(to: url)
            return name
        } catch {
            return nil
        }
    }

    static func load(named name: String?) -> UIImage? {
        guard let name else { return nil }
        let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(name)
        return UIImage(contentsOfFile: url.path)
    }

    /// 从 PhotosPickerItem 取图（主线程外解码，失败返回 nil）
    static func image(from item: PhotosPickerItem?) async -> UIImage? {
        guard let item,
              let data = try? await item.loadTransferable(type: Data.self) else { return nil }
        return UIImage(data: data)
    }
}

/// Hero 背景：有自定义图用图，没有用巴黎黄昏渐变 + 光斑占位。
struct HeroBackground: View {
    var imageName: String?
    var body: some View {
        ZStack {
            Aura.heroGradient
            // 黄昏光斑
            Circle().fill(Color.white.opacity(0.35)).frame(width: 180, height: 180)
                .blur(radius: 40).offset(x: -90, y: -70)
            Circle().fill(Color(hex: "#FFD6A5").opacity(0.5)).frame(width: 120, height: 120)
                .blur(radius: 30).offset(x: 90, y: 60)
            if let ui = ImageStore.load(named: imageName) {
                Image(uiImage: ui)
                    .resizable().scaledToFill()
            }
        }
    }
}
