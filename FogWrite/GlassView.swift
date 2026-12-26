import UIKit

final class DollView: UIImageView {
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {}
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {}
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {}
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {}
}

final class GlassView: UIView {
    var onTouch: (() -> Void)?
    let doll = DollView(image: Art.bear())
    private(set) var fog: Fog?
    private let sound = SoundBox()
    private var photo: UIImage?
    private var scene: UIImage?
    private let sceneLayer = CALayer()
    private let fogLayer = CALayer()
    private let dropsLayer = CALayer()
    private var drops: [CALayer] = []
    private let dropImage = Art.drop()
    private var link: CADisplayLink?
    private var lastTime: CFTimeInterval = 0
    private var fingers: [ObjectIdentifier: CGPoint] = [:]
    private var builtSize = CGSize.zero

    override init(frame: CGRect) {
        super.init(frame: frame)
        isMultipleTouchEnabled = true
        backgroundColor = UIColor(hex: 0x0D1020)
        layer.addSublayer(sceneLayer)
        layer.addSublayer(fogLayer)
        layer.addSublayer(dropsLayer)
        doll.isUserInteractionEnabled = true
        doll.contentMode = .scaleAspectFit
        doll.frame = CGRect(x: 0, y: 0, width: 140, height: 183)
        doll.layer.shadowColor = UIColor(hex: 0x080A1E).cgColor
        doll.layer.shadowOpacity = 0.45
        doll.layer.shadowRadius = 12
        doll.layer.shadowOffset = CGSize(width: 0, height: 8)
        doll.addGestureRecognizer(UIPanGestureRecognizer(target: self, action: #selector(moveDoll(_:))))
        addSubview(doll)
    }

    required init?(coder: NSCoder) { return nil }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.width > 0, bounds.size != builtSize else { return }
        builtSize = bounds.size
        doll.center = CGPoint(x: bounds.width - 90, y: bounds.height - 310)
        rebuild()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil, link == nil {
            sound.start()
            let link = CADisplayLink(target: self, selector: #selector(tick(_:)))
            link.add(to: .main, forMode: .common)
            self.link = link
        } else if window == nil {
            link?.invalidate()
            link = nil
        }
    }

    private func rebuild() {
        guard builtSize.width > 0 else { return }
        let image = photo.map { Art.fill($0, size: builtSize, scale: 2) } ?? Art.night(size: builtSize, scale: 2)
        scene = image
        let fresh = Fog(size: builtSize, scale: 2, scene: image)
        fresh.onDrip = { [weak self] in self?.sound.plink() }
        fog = fresh
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for item in [sceneLayer, fogLayer, dropsLayer] { item.frame = bounds }
        sceneLayer.contents = image.cgImage
        fogLayer.contents = fresh.image().cgImage
        CATransaction.commit()
    }

    @objc private func tick(_ link: CADisplayLink) {
        let dt = lastTime == 0 ? 0 : min(link.timestamp - lastTime, 0.05)
        lastTime = link.timestamp
        guard let fog, dt > 0 else { return }
        if fog.isWriting { sound.squeak(speed: Double.random(in: 0.2...0.7)) }
        fog.step(CGFloat(dt))
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if let picture = fog.changes() { fogLayer.contents = picture }
        show(fog.drips)
        CATransaction.commit()
    }

    private func show(_ drips: [Fog.Drip]) {
        while drops.count < drips.count {
            let drop = CALayer()
            drop.contents = dropImage.cgImage
            dropsLayer.addSublayer(drop)
            drops.append(drop)
        }
        for (i, drop) in drops.enumerated() {
            drop.isHidden = i >= drips.count
            guard i < drips.count else { continue }
            let d = drips[i]
            drop.bounds = CGRect(x: 0, y: 0, width: d.r * 2.3, height: d.r * 3)
            drop.position = CGPoint(x: d.x, y: d.y)
        }
    }


    func write(_ text: String) { fog?.write(text) }

    func breathe() {
        fog?.breathe()
        sound.puff()
    }

    func use(background image: UIImage) {
        photo = image
        rebuild()
    }

    func use(figure image: UIImage) {
        doll.image = image
        doll.isHidden = false
        let k = min(190 / image.size.width, 240 / image.size.height)
        let center = doll.center
        doll.frame.size = CGSize(width: image.size.width * k, height: image.size.height * k)
        doll.center = center
    }

    func snapshot() -> UIImage? {
        guard let fog, let scene else { return nil }
        return Art.image(size: builtSize, scale: 3) { _ in
            let rect = CGRect(origin: .zero, size: builtSize)
            scene.draw(in: rect)
            fog.image().draw(in: rect)
            for d in fog.drips {
                dropImage.draw(in: CGRect(x: d.x - d.r * 1.15, y: d.y - d.r * 1.5, width: d.r * 2.3, height: d.r * 3))
            }
            if !doll.isHidden, let figure = doll.image {
                let k = min(doll.frame.width / figure.size.width, doll.frame.height / figure.size.height)
                let w = figure.size.width * k, h = figure.size.height * k
                figure.draw(in: CGRect(x: doll.center.x - w / 2, y: doll.center.y - h / 2, width: w, height: h))
            }
        }
    }

    @objc private func moveDoll(_ pan: UIPanGestureRecognizer) {
        let move = pan.translation(in: self)
        doll.center = CGPoint(x: doll.center.x + move.x, y: doll.center.y + move.y)
        pan.setTranslation(.zero, in: self)
    }


    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            let p = touch.location(in: self)
            fingers[ObjectIdentifier(touch)] = p
            fog?.wipe(from: p, to: p)
        }
        sound.squeak(speed: 0.6)
        onTouch?()
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            let key = ObjectIdentifier(touch)
            guard let from = fingers[key] else { continue }
            let to = touch.location(in: self)
            fog?.wipe(from: from, to: to)
            sound.squeak(speed: Double(hypot(to.x - from.x, to.y - from.y)) / 20)
            fingers[key] = to
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        touches.forEach { fingers[ObjectIdentifier($0)] = nil }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        touches.forEach { fingers[ObjectIdentifier($0)] = nil }
    }
}
