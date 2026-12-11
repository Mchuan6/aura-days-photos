import UIKit
import CoreImage
import CoreImage.CIFilterBuiltins

enum PhotoLook: String, CaseIterable, Identifiable {
    case original = "原片", glow = "柔光", sunset = "落日", film = "胶片", mono = "黑白"
    var id: String { rawValue }
    var icon: String {
        switch self { case .original: return "circle"; case .glow: return "sun.haze"; case .sunset: return "sunset"; case .film: return "film"; case .mono: return "circle.lefthalf.filled" }
    }
}

/// One CIContext reused on a serial actor, away from the UI thread.
actor PhotoRenderer {
    static let shared = PhotoRenderer()
    private let context = CIContext(options: [.cacheIntermediates: false])
    func render(_ image: UIImage, look: PhotoLook, intensity: Double) -> UIImage? {
        guard look != .original else { return image }
        guard let input = CIImage(image: image) else { return nil }
        var output = input
        switch look {
        case .original: break
        case .glow:
            let controls = CIFilter.colorControls()
            controls.inputImage = input; controls.brightness = 0.045; controls.contrast = 0.94; controls.saturation = 0.9
            output = controls.outputImage ?? input
        case .sunset:
            let filter = CIFilter.temperatureAndTint()
            filter.inputImage = input
            filter.neutral = CIVector(x: 6500, y: 0)
            filter.targetNeutral = CIVector(x: 8200, y: 8)
            output = filter.outputImage ?? input
        case .film:
            let filter = CIFilter.photoEffectFade()
            filter.inputImage = input; output = filter.outputImage ?? input
        case .mono:
            let filter = CIFilter.photoEffectNoir()
            filter.inputImage = input; output = filter.outputImage ?? input
        }
        let blend = CIFilter.dissolveTransition()
        blend.inputImage = input; blend.targetImage = output; blend.time = Float(min(1, max(0, intensity)))
        guard let result = blend.outputImage?.cropped(to: input.extent), let cg = context.createCGImage(result, from: input.extent) else { return nil }
        return UIImage(cgImage: cg, scale: image.scale, orientation: image.imageOrientation)
    }
}
