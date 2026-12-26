import CoreImage
import UIKit
import Vision

struct Seeded: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = (seed &+ 1) &* 0x9E37_79B9_7F4A_7C15 | 1 }
    mutating func next() -> UInt64 {
        state ^= state << 13
        state ^= state >> 7
        state ^= state << 17
        return state
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 255) / 255, green: CGFloat((hex >> 8) & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: 1)
    }
}

enum Art {
    static func image(size: CGSize, scale: CGFloat, draw: (CGContext) -> Void) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = false
        return UIGraphicsImageRenderer(size: size, format: format).image { draw($0.cgContext) }
    }

    static func glow(_ cg: CGContext, at p: CGPoint, radius: CGFloat, colors: [UIColor], stops: [CGFloat]) {
        let list = colors.map { $0.cgColor } as CFArray
        guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: list, locations: stops) else { return }
        cg.drawRadialGradient(gradient, startCenter: p, startRadius: 0, endCenter: p, endRadius: radius, options: [])
    }

    static func night(size: CGSize, scale: CGFloat) -> UIImage {
        image(size: size, scale: scale) { cg in
            var random = Seeded(seed: 11)
            let w = size.width, h = size.height
            let sky = [UIColor(hex: 0x111A45).cgColor, UIColor(hex: 0x4A2F6E).cgColor, UIColor(hex: 0x8A4A63).cgColor, UIColor(hex: 0x141529).cgColor] as CFArray
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: sky, locations: [0, 0.52, 0.75, 1]) {
                cg.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 0, y: h), options: [])
            }
            UIColor(hex: 0xFFF2C9).setFill()
            cg.fillEllipse(in: CGRect(x: w * 0.78 - 30, y: h * 0.15 - 30, width: 60, height: 60))
            var left: CGFloat = -10
            while left < w {
                let width = CGFloat.random(in: 34...84, using: &random)
                let top = h * 0.72 - CGFloat.random(in: 110...340, using: &random)
                let dark: UInt32 = Bool.random(using: &random) ? 0x171A3A : 0x20204A
                UIColor(hex: dark).setFill()
                cg.fill(CGRect(x: left, y: top, width: width, height: h - top))
                for y in stride(from: top + 12, to: h * 0.72, by: 17) {
                    for x in stride(from: left + 7, to: left + width - 8, by: 13) where CGFloat.random(in: 0...1, using: &random) < 0.34 {
                        let lamp: UInt32 = CGFloat.random(in: 0...1, using: &random) < 0.75 ? 0xFFD27A : 0x8FE0FF
                        UIColor(hex: lamp).setFill()
                        cg.fill(CGRect(x: x, y: y, width: 6, height: 8))
                    }
                }
                left += width + 3
            }
            let lights: [UInt32] = [0xFFCF6B, 0xFF7AA2, 0x7AD7FF, 0xFFE9B0, 0xFF9A5A, 0xB48CFF]
            for i in 0..<95 {
                let high = i % 4 == 0
                let x = CGFloat.random(in: 0...w, using: &random)
                let band = high ? CGFloat.random(in: 0.16...0.42, using: &random) : CGFloat.random(in: 0.42...0.84, using: &random)
                let u = CGFloat.random(in: 0...1, using: &random)
                let radius = high ? 6 + u * 16 : 5 + u * u * 30
                let color = UIColor(hex: lights[i % lights.count])
                glow(cg, at: CGPoint(x: x, y: h * band), radius: radius,
                     colors: [color.withAlphaComponent(0.95), color.withAlphaComponent(0.55), color.withAlphaComponent(0)], stops: [0, 0.7, 1])
            }
        }
    }

    static func bear() -> UIImage {
        image(size: CGSize(width: 150, height: 196), scale: 3) { cg in
            cg.translateBy(x: 75, y: 66)
            func oval(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ color: UIColor, _ angle: CGFloat = 0) {
                cg.saveGState()
                cg.translateBy(x: x, y: y)
                cg.rotate(by: angle)
                color.setFill()
                cg.fillEllipse(in: CGRect(x: -rx, y: -ry, width: rx * 2, height: ry * 2))
                cg.restoreGState()
            }
            let fur = UIColor(hex: 0xF3D2A8), soft = UIColor(hex: 0xFFF0DA), ink = UIColor(hex: 0x3B2A25)
            let pink = UIColor(hex: 0xFFB4AE), scarf = UIColor(hex: 0xE8606A)
            oval(0, 70, 46, 46, fur)
            oval(-27, 108, 20, 15, soft, 0.2)
            oval(27, 108, 20, 15, soft, -0.2)
            oval(-44, 62, 14, 26, fur, 0.55)
            oval(44, 62, 14, 26, fur, -0.55)
            oval(0, 78, 25, 27, soft)
            for s: CGFloat in [-1, 1] {
                oval(s * 42, -36, 22, 22, fur)
                oval(s * 42, -36, 11, 11, pink)
            }
            oval(0, 0, 58, 50, fur)
            oval(0, 40, 40, 9, scarf)
            oval(20, 55, 9, 17, scarf, -0.25)
            oval(0, 16, 26, 19, soft)
            for s: CGFloat in [-1, 1] {
                oval(s * 24, -4, 7.5, 9, ink)
                oval(s * 24 - 2.5, -7.5, 2.8, 3.2, .white)
                oval(s * 37, 14, 10, 6, UIColor(red: 1, green: 0.43, blue: 0.49, alpha: 0.45))
            }
            oval(0, 8, 7, 5, ink)
            ink.setStroke()
            cg.setLineWidth(2)
            cg.setLineCap(.round)
            cg.move(to: CGPoint(x: 0, y: 12))
            cg.addQuadCurve(to: CGPoint(x: -11, y: 19), control: CGPoint(x: -4, y: 24))
            cg.move(to: CGPoint(x: 0, y: 12))
            cg.addQuadCurve(to: CGPoint(x: 11, y: 19), control: CGPoint(x: 4, y: 24))
            cg.strokePath()
        }
    }

    static func drop() -> UIImage {
        image(size: CGSize(width: 14, height: 18), scale: 3) { cg in
            UIColor(red: 0.08, green: 0.12, blue: 0.24, alpha: 0.22).setFill()
            cg.fillEllipse(in: CGRect(x: 1, y: 1, width: 12, height: 16))
            UIColor(red: 0.05, green: 0.07, blue: 0.18, alpha: 0.55).setStroke()
            cg.setLineWidth(1.3)
            cg.addArc(center: CGPoint(x: 7, y: 10), radius: 6, startAngle: 0.1, endAngle: 3.05, clockwise: false)
            cg.strokePath()
            UIColor.white.withAlphaComponent(0.95).setFill()
            cg.fillEllipse(in: CGRect(x: 3.4, y: 3.6, width: 3.8, height: 3.8))
        }
    }

    static func fill(_ photo: UIImage, size: CGSize, scale: CGFloat) -> UIImage {
        image(size: size, scale: scale) { _ in
            let k = max(size.width / photo.size.width, size.height / photo.size.height)
            let w = photo.size.width * k, h = photo.size.height * k
            photo.draw(in: CGRect(x: (size.width - w) / 2, y: (size.height - h) / 2, width: w, height: h))
        }
    }
}

enum Cutout {
    static func subject(from photo: UIImage) -> UIImage? {
        let k = min(1, 1600 / max(photo.size.width, photo.size.height))
        let size = CGSize(width: photo.size.width * k, height: photo.size.height * k)
        let upright = Art.image(size: size, scale: 1) { _ in photo.draw(in: CGRect(origin: .zero, size: size)) }
        guard let cg = upright.cgImage else { return nil }
        let request = VNGenerateForegroundInstanceMaskRequest()
        let handler = VNImageRequestHandler(cgImage: cg)
        do { try handler.perform([request]) } catch { return nil }
        guard let result = request.results?.first, !result.allInstances.isEmpty,
              let buffer = try? result.generateMaskedImage(ofInstances: result.allInstances, from: handler, croppedToInstancesExtent: true)
        else { return nil }
        let masked = CIImage(cvPixelBuffer: buffer)
        guard let out = CIContext().createCGImage(masked, from: masked.extent) else { return nil }
        return UIImage(cgImage: out)
    }
}
