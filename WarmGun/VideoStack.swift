import AVFoundation
import WarmGunKit

final class VideoStack: CALayer {
    var spreadOfTheFront: ((CGSize) -> CGRect)?
    private weak var front: CALayer?

    func put(_ front: CALayer?, over back: CALayer?) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for layer in sublayers ?? [] where layer !== front && layer !== back { layer.removeFromSuperlayer() }
        self.front = front
        if let front, front.superlayer !== self { addSublayer(front) }
        if let back, back.superlayer !== self { insertSublayer(back, at: 0) }
        fill()
        CATransaction.commit()
    }

    override func layoutSublayers() {
        super.layoutSublayers()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        fill()
        CATransaction.commit()
    }

    private func fill() {
        for layer in sublayers ?? [] {
            layer.frame = layer === front ? spreadOfTheFront?(bounds.size) ?? bounds : bounds
        }
    }
}

extension ScreenPoint {
    init(_ point: CGPoint) { self.init(x: point.x, y: point.y) }
}

extension ScreenSize {
    init(_ size: CGSize) { self.init(width: size.width, height: size.height) }
}

extension CGRect {
    init(_ area: ScreenArea) { self.init(x: area.x, y: area.y, width: area.width, height: area.height) }
}
