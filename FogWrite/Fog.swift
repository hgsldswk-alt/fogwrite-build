import CoreImage
import CoreImage.CIFilterBuiltins
import UIKit

final class Fog {
    struct Drip {
        var x: CGFloat
        let x0: CGFloat
        var y: CGFloat
        let r: CGFloat
        var speed: CGFloat = 0
        var left: CGFloat
        var wait: CGFloat
        let phase: CGFloat
    }

    private struct Glyph {
        let rect: CGRect
        let mask: CGImage
        let points: [CGPoint]
    }

    private struct Writing {
        let glyphs: [Glyph]
        let rate: CGFloat
        var index = 0
        var point = 0
    }

    let size: CGSize
    let scale: CGFloat
    var onDrip: (() -> Void)?
    private(set) var drips: [Drip] = []
    private(set) var dirty = true
    private let context: CGContext
    private let frost: UIImage
    private var writing: Writing?
    private var travel: CGFloat = 0
    private var refog: CGFloat = 0

    var isWriting: Bool { writing != nil }

    init(size: CGSize, scale: CGFloat, scene: UIImage) {
        self.size = size
        self.scale = scale
        let width = max(1, Int(size.width * scale)), height = max(1, Int(size.height * scale))
        context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.translateBy(x: 0, y: CGFloat(height))
        context.scaleBy(x: scale, y: -scale)
        frost = Fog.makeFrost(scene, size: size, scale: scale)
        paint(frost, alpha: 1)
    }

    func image() -> UIImage {
        guard let cg = context.makeImage() else { return UIImage() }
        return UIImage(cgImage: cg, scale: scale, orientation: .up)
    }

    func changes() -> CGImage? {
        guard dirty else { return nil }
        dirty = false
        return context.makeImage()
    }

    func opacity(at p: CGPoint) -> CGFloat {
        let x = Int(p.x * scale), y = Int(p.y * scale)
        guard let data = context.data, x >= 0, y >= 0, x < context.width, y < context.height else { return 1 }
        return CGFloat(data.assumingMemoryBound(to: UInt8.self)[y * context.bytesPerRow + x * 4 + 3]) / 255
    }

    private func paint(_ image: UIImage, alpha: CGFloat) {
        UIGraphicsPushContext(context)
        image.draw(in: CGRect(origin: .zero, size: size), blendMode: .normal, alpha: alpha)
        UIGraphicsPopContext()
    }

    private static func makeFrost(_ scene: UIImage, size: CGSize, scale: CGFloat) -> UIImage {
        var blurred: CGImage?
        if let source = scene.cgImage {
            let input = CIImage(cgImage: source)
            let filter = CIFilter.gaussianBlur()
            filter.inputImage = input.clampedToExtent()
            filter.radius = Float(14 * scale)
            if let output = filter.outputImage { blurred = CIContext().createCGImage(output, from: input.extent) }
        }
        return Art.image(size: size, scale: scale) { cg in
            let rect = CGRect(origin: .zero, size: size)
            if let blurred { UIImage(cgImage: blurred).draw(in: rect) } else { scene.draw(in: rect) }
            UIColor(hex: 0xD6E2F4).withAlphaComponent(0.47).setFill()
            cg.fill(rect)
            var random = Seeded(seed: 5)
            for _ in 0..<60 {
                let x = CGFloat.random(in: 0...size.width, using: &random)
                let y = CGFloat.random(in: 0...size.height, using: &random)
                let radius = CGFloat.random(in: 40...150, using: &random)
                let alpha = CGFloat.random(in: 0.05...0.14, using: &random)
                Art.glow(cg, at: CGPoint(x: x, y: y), radius: radius,
                         colors: [UIColor.white.withAlphaComponent(alpha), UIColor.white.withAlphaComponent(0)], stops: [0, 1])
            }
            for _ in 0..<Int(size.width * size.height / 130) {
                let big = CGFloat.random(in: 0...1, using: &random) > 0.965
                let r = big ? CGFloat.random(in: 2...3.8, using: &random) : CGFloat.random(in: 0.5...1.7, using: &random)
                let x = CGFloat.random(in: 0...size.width, using: &random)
                let y = CGFloat.random(in: 0...size.height, using: &random)
                UIColor(hex: 0x222C54).withAlphaComponent(0.17).setFill()
                cg.fillEllipse(in: CGRect(x: x - r, y: y - r * 0.6, width: r * 2, height: r * 2))
                UIColor.white.withAlphaComponent(0.27).setFill()
                cg.fillEllipse(in: CGRect(x: x - r * 0.9, y: y - r * 0.9, width: r * 1.4, height: r * 1.4))
            }
        }
    }


    func wipe(from a: CGPoint, to end: CGPoint, radius r: CGFloat = 15) {
        var b = end
        if a == end { b.x += 0.01 }
        context.saveGState()
        context.setBlendMode(.destinationOut)
        context.setLineCap(.round)
        let passes: [(width: CGFloat, alpha: CGFloat)] = [(2.6, 0.08), (2.2, 0.2), (1.8, 1)]
        for pass in passes {
            context.setStrokeColor(UIColor.black.withAlphaComponent(pass.alpha).cgColor)
            context.setLineWidth(r * pass.width)
            context.move(to: a)
            context.addLine(to: b)
            context.strokePath()
        }
        context.restoreGState()
        let length = hypot(b.x - a.x, b.y - a.y)
        let nx = -(b.y - a.y) / max(length, 0.001), ny = (b.x - a.x) / max(length, 0.001)
        for _ in 0..<Int(length / 8 + 0.5) {
            let t = CGFloat.random(in: 0...1)
            let side: CGFloat = Bool.random() ? 1 : -1
            let d = r * CGFloat.random(in: 1.02...1.3) * side
            bead(CGPoint(x: a.x + (b.x - a.x) * t + nx * d, y: a.y + (b.y - a.y) * t + ny * d), CGFloat.random(in: 0.9...2.8))
        }
        travel += length
        if travel > 58 {
            travel = 0
            if Bool.random() { spawnDrip(at: CGPoint(x: b.x, y: b.y + r * 0.7)) }
        }
        dirty = true
    }

    func spawnDrip(at p: CGPoint) {
        guard drips.count < 26 else { return }
        drips.append(Drip(x: p.x, x0: p.x, y: p.y, r: CGFloat.random(in: 3.2...5.4), left: CGFloat.random(in: 50...210),
                          wait: CGFloat.random(in: 0.1...0.8), phase: CGFloat.random(in: 0...6)))
        onDrip?()
    }

    func breathe() {
        refog = 1.5
        drips = []
        writing = nil
    }

    func step(_ dt: CGFloat) {
        stepWriting(dt)
        stepDrips(dt)
        guard refog > 0 else { return }
        refog -= dt
        paint(frost, alpha: min(1, dt * 3))
        dirty = true
    }

    private func bead(_ p: CGPoint, _ r: CGFloat) {
        context.setFillColor(UIColor(hex: 0x1C264E).withAlphaComponent(0.3).cgColor)
        context.fillEllipse(in: CGRect(x: p.x - r, y: p.y - r * 0.65, width: r * 2, height: r * 2))
        context.setFillColor(UIColor.white.withAlphaComponent(0.62).cgColor)
        context.fillEllipse(in: CGRect(x: p.x - r * 0.75, y: p.y - r * 0.8, width: r, height: r))
    }

    private func stepDrips(_ dt: CGFloat) {
        guard !drips.isEmpty else { return }
        for i in drips.indices {
            if drips[i].wait > 0 {
                drips[i].wait -= dt
                continue
            }
            var d = drips[i]
            d.speed = min(d.speed + 300 * dt, CGFloat.random(in: 60...170))
            if CGFloat.random(in: 0...1) < 0.025 {
                d.speed = 0
                d.wait = CGFloat.random(in: 0.1...0.5)
            }
            let y = d.y + d.speed * dt
            let x = d.x0 + sin(d.y / 24 + d.phase) * 2.2
            context.saveGState()
            context.setBlendMode(.destinationOut)
            context.setLineCap(.round)
            context.setStrokeColor(UIColor.black.withAlphaComponent(0.72).cgColor)
            context.setLineWidth(d.r * 0.8)
            context.move(to: CGPoint(x: d.x, y: d.y))
            context.addLine(to: CGPoint(x: x, y: y))
            context.strokePath()
            context.restoreGState()
            if CGFloat.random(in: 0...1) < 0.08 {
                bead(CGPoint(x: x + CGFloat.random(in: -4...4), y: y - CGFloat.random(in: 4...14)), CGFloat.random(in: 0.8...1.7))
            }
            d.left -= y - d.y
            d.x = x
            d.y = y
            drips[i] = d
            dirty = true
        }
        for d in drips where d.left <= 0 || d.y >= size.height {
            bead(CGPoint(x: d.x, y: d.y), d.r)
        }
        drips.removeAll { $0.left <= 0 || $0.y >= size.height }
    }


    static func font(for text: String, size: CGFloat) -> UIFont {
        let names: [String]
        if text.unicodeScalars.allSatisfy({ $0.isASCII }) {
            names = ["BradleyHandITCTT-Bold"]
        } else if text.unicodeScalars.contains(where: { (0x3040...0x30FF).contains($0.value) }) {
            names = ["HiraMaruProN-W4"]
        } else {
            names = ["STKaitiSC-Regular", "STKaiti", "STYuanti-SC-Regular"]
        }
        for name in names {
            if let font = UIFont(name: name, size: size) { return font }
        }
        return .systemFont(ofSize: size, weight: .medium)
    }

    static func rows(_ text: String) -> [[Character]] {
        let letters = Array(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(12))
        guard letters.count > 4 else { return letters.isEmpty ? [] : [letters] }
        let spaces = letters.indices.filter { letters[$0] == " " }
        if let cut = spaces.min(by: { abs($0 * 2 - letters.count) < abs($1 * 2 - letters.count) }) {
            return [Array(letters[..<cut]), Array(letters[(cut + 1)...])]
        }
        let half = (letters.count + 1) / 2
        return [Array(letters[..<half]), Array(letters[half...])]
    }

    func write(_ text: String) {
        writing = nil
        let rows = Fog.rows(text)
        guard !rows.isEmpty else { return }
        let probe: [NSAttributedString.Key: Any] = [.font: Fog.font(for: text, size: 100)]
        let advances = rows.map { row in row.map { (String($0) as NSString).size(withAttributes: probe).width / 100 } }
        let widest = advances.map { $0.reduce(0, +) }.max() ?? 1
        let side = min(112, size.width * 0.86 / max(widest, 0.1))
        let font = Fog.font(for: text, size: side)
        var glyphs: [Glyph] = []
        for (row, letters) in rows.enumerated() {
            var x = size.width / 2 - advances[row].reduce(0, +) * side / 2
            let y = size.height * 0.29 + CGFloat(row) * side * 1.12
            for (i, letter) in letters.enumerated() {
                let width = advances[row][i] * side
                if let glyph = makeGlyph(String(letter), font: font, center: CGPoint(x: x + width / 2, y: y)),
                   !glyph.points.isEmpty {
                    glyphs.append(glyph)
                }
                x += width
            }
        }
        let total = glyphs.reduce(0) { $0 + $1.points.count }
        guard total > 0 else { return }
        writing = Writing(glyphs: glyphs, rate: CGFloat(total) / min(3.2, CGFloat(glyphs.count) * 0.62))
    }

    private func makeGlyph(_ letter: String, font: UIFont, center: CGPoint) -> Glyph? {
        let side = font.pointSize
        let box = ceil(side * 1.3)
        let pixels = Int(box * scale)
        guard let gray = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
                                   space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)
        else { return nil }
        gray.translateBy(x: 0, y: CGFloat(pixels))
        gray.scaleBy(x: scale, y: -scale)
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font, .foregroundColor: UIColor.white, .strokeColor: UIColor.white, .strokeWidth: -3.0,
        ]
        let string = letter as NSString
        let measured = string.size(withAttributes: attributes)
        UIGraphicsPushContext(gray)
        string.draw(at: CGPoint(x: (box - measured.width) / 2, y: (box - measured.height) / 2), withAttributes: attributes)
        UIGraphicsPopContext()
        guard let mask = gray.makeImage(), let data = gray.data else { return nil }
        let bytes = data.assumingMemoryBound(to: UInt8.self)
        let rect = CGRect(x: center.x - box / 2, y: center.y - box / 2, width: box, height: box)
        var found: [(point: CGPoint, order: CGFloat)] = []
        for y in stride(from: CGFloat(0), to: box, by: 4) {
            for x in stride(from: CGFloat(0), to: box, by: 4) {
                let px = Int(x * scale), py = Int(y * scale)
                if px < pixels, py < pixels, bytes[py * gray.bytesPerRow + px] > 60 {
                    found.append((CGPoint(x: rect.minX + x, y: rect.minY + y), x + y * 0.8 + CGFloat.random(in: 0...6)))
                }
            }
        }
        return Glyph(rect: rect, mask: mask, points: found.sorted { $0.order < $1.order }.map { $0.point })
    }

    private func stepWriting(_ dt: CGFloat) {
        guard var current = writing else { return }
        let glyph = current.glyphs[current.index]
        var count = Int((current.rate * dt).rounded(.up))
        var last: CGPoint?
        context.saveGState()
        let flip = CGAffineTransform(translationX: 0, y: glyph.rect.midY * 2).scaledBy(x: 1, y: -1)
        context.concatenate(flip)
        context.clip(to: glyph.rect, mask: glyph.mask)
        context.concatenate(flip)
        context.setBlendMode(.destinationOut)
        context.setFillColor(UIColor.black.cgColor)
        while count > 0 && current.point < glyph.points.count {
            let p = glyph.points[current.point]
            context.fillEllipse(in: CGRect(x: p.x - 6, y: p.y - 6, width: 12, height: 12))
            current.point += 1
            count -= 1
            last = p
        }
        context.restoreGState()
        if let last {
            if CGFloat.random(in: 0...1) < 0.3 {
                bead(CGPoint(x: last.x + CGFloat.random(in: -10...10), y: last.y + CGFloat.random(in: -10...10)), CGFloat.random(in: 0.8...2))
            }
            if CGFloat.random(in: 0...1) < 0.028 { spawnDrip(at: CGPoint(x: last.x, y: last.y + 3)) }
        }
        if current.point >= glyph.points.count {
            current.index += 1
            current.point = 0
        }
        writing = current.index < current.glyphs.count ? current : nil
        dirty = true
    }
}
