import AVFoundation

final class VideoStack: CALayer {
    func put(_ front: CALayer?, over back: CALayer?) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for layer in sublayers ?? [] where layer !== front && layer !== back { layer.removeFromSuperlayer() }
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
        for layer in sublayers ?? [] { layer.frame = bounds }
    }
}
