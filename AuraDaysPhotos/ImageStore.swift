import SwiftUI
import PhotosUI
import ImageIO

/// Downsample before decoding; never retain full-resolution library images in scrolling cells.
enum ImageStore {
    private static let cache: NSCache<NSString, UIImage> = {
        let value = NSCache<NSString, UIImage>()
        value.totalCostLimit = 40 * 1024 * 1024
        return value
    }()
    private static var directory: URL { FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0] }
    static func save(_ image: UIImage) -> String? {
        guard let data = image.jpegData(compressionQuality: 0.88) else { return nil }
        let name = "aura-\(UUID().uuidString).jpg"
        do { try data.write(to: directory.appendingPathComponent(name), options: [.atomic, .completeFileProtection]); return name }
        catch { return nil }
    }
    static func saveAsync(_ image: UIImage) async -> String? {
        await Task.detached(priority: .userInitiated) { autoreleasepool { save(image) } }.value
    }
    static func remove(named name: String) {
        guard name == URL(fileURLWithPath: name).lastPathComponent else { return }
        try? FileManager.default.removeItem(at: directory.appendingPathComponent(name))
        // Drop cached sizes as well.
        cache.removeAllObjects()
    }
    static func load(named name: String?, maxPixels: Int = 1200) async -> UIImage? {
        guard let name, name == URL(fileURLWithPath: name).lastPathComponent else { return nil }
        let key = "\(name)-\(maxPixels)" as NSString
        if let image = cache.object(forKey: key) { return image }
        let url = directory.appendingPathComponent(name)
        let image = await Task.detached(priority: .userInitiated) { () -> UIImage? in
            guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
            return thumbnail(source, maxPixels: maxPixels)
        }.value
        if let image { cache.setObject(image, forKey: key, cost: Int(image.size.width * image.size.height * 4)) }
        return image
    }
    static func image(from item: PhotosPickerItem?) async -> UIImage? {
        guard let item, let data = try? await item.loadTransferable(type: Data.self) else { return nil }
        return await Task.detached(priority: .userInitiated) {
            guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
            return thumbnail(source, maxPixels: 2400)
        }.value
    }
    private static func thumbnail(_ source: CGImageSource, maxPixels: Int) -> UIImage? {
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixels, kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return UIImage(cgImage: cg)
    }
}

struct LocalPhoto: View {
    var name: String?
    var maxPixels = 1000
    @State private var image: UIImage?
    var body: some View {
        GeometryReader { geometry in
            Group {
                if let image { Image(uiImage: image).resizable().scaledToFill() }
                else { Aura.heroGradient.overlay { Image(systemName: "photo").foregroundStyle(.white.opacity(0.5)) } }
            }.frame(width: geometry.size.width, height: geometry.size.height).clipped()
        }
        .task(id: name) { image = await ImageStore.load(named: name, maxPixels: maxPixels) }
        .accessibilityHidden(true)
    }
}

struct HeroBackground: View {
    var imageName: String?
    var body: some View {
        GeometryReader { geo in
            ZStack {
                Aura.heroGradient
                Circle().fill(Color(hex: "FFE6C6")).frame(width: geo.size.width * 0.45)
                    .blur(radius: 1).offset(x: geo.size.width * 0.23, y: -35)
                Ellipse().fill(Color(hex: "8B82A6").opacity(0.65)).frame(width: geo.size.width * 1.8, height: 210).rotationEffect(.degrees(-17)).offset(x: 40, y: 130)
                Ellipse().fill(Color(hex: "5E6689").opacity(0.8)).frame(width: geo.size.width * 1.8, height: 180).rotationEffect(.degrees(13)).offset(x: -30, y: 200)
                if imageName != nil { LocalPhoto(name: imageName) }
                LinearGradient(colors: [.black.opacity(0.02), .black.opacity(0.45)], startPoint: .top, endPoint: .bottom)
            }.frame(width: geo.size.width, height: geo.size.height).clipped()
        }.accessibilityHidden(true)
    }
}
