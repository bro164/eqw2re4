import SceneKit
import UIKit

struct HitInfo {
    var uv: CGPoint
    var distance: Float
    var origin: SIMD3<Float>
    var dir: SIMD3<Float>
}

/// Узел, на который можно навести лазер и «кликнуть» ОК-знаком.
class Interactive: SCNNode {
    var onPress: ((HitInfo) -> Void)?
    var onDrag: ((HitInfo) -> Void)?
    var onRelease: (() -> Void)?
    var planeSize = CGSize.zero
    var hoverEffect = true
    var hovered = false {
        didSet {
            guard hoverEffect, hovered != oldValue else { return }
            simdScale = SIMD3<Float>(repeating: hovered ? 1.08 : 1)
        }
    }

    override init() {
        super.init()
        categoryBitMask = 2
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}

final class ButtonNode: Interactive {
    init(width: CGFloat, height: CGFloat, image: UIImage, action: @escaping () -> Void) {
        super.init()
        let g = SCNPlane(width: width, height: height)
        let m = SCNMaterial()
        m.diffuse.contents = image
        m.lightingModel = .constant
        g.materials = [m]
        geometry = g
        planeSize = CGSize(width: width, height: height)
        onPress = { _ in action() }
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func setImage(_ i: UIImage) { geometry?.firstMaterial?.diffuse.contents = i }
}

class WindowNode: SCNNode {
    var anchor = SCNVector3(0, 1.75, -1.8)
    func willClose() {}
}

enum UI {
    static func render(_ size: CGSize, _ draw: @escaping (CGRect) -> Void) -> UIImage {
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1
        f.opaque = false
        return UIGraphicsImageRenderer(size: size, format: f).image { _ in
            draw(CGRect(origin: .zero, size: size))
        }
    }

    static func text(_ s: String, in r: CGRect, size: CGFloat, color: UIColor = .white) {
        let p = NSMutableParagraphStyle()
        p.alignment = .center
        p.lineBreakMode = .byTruncatingTail
        let attrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: size, weight: .semibold),
            .foregroundColor: color, .paragraphStyle: p]
        let ns = s as NSString
        let h = min(ns.boundingRect(with: CGSize(width: r.width, height: .greatestFiniteMagnitude),
                                    options: .usesLineFragmentOrigin, attributes: attrs, context: nil).height, r.height)
        ns.draw(in: CGRect(x: r.minX, y: r.midY - h / 2, width: r.width, height: h), withAttributes: attrs)
    }

    static func tile(icon: String, title: String, color: UIColor) -> UIImage {
        render(CGSize(width: 256, height: 256)) { r in
            let path = UIBezierPath(roundedRect: r.insetBy(dx: 4, dy: 4), cornerRadius: 56)
            color.withAlphaComponent(0.93).setFill(); path.fill()
            UIColor.white.withAlphaComponent(0.3).setStroke(); path.lineWidth = 3; path.stroke()
            text(icon, in: CGRect(x: 0, y: 24, width: 256, height: 130), size: 100)
            text(title, in: CGRect(x: 10, y: 166, width: 236, height: 72), size: 30)
        }
    }

    static func label(_ s: String, size: CGSize, font: CGFloat,
                      bg: UIColor = UIColor(white: 0.1, alpha: 0.9), fg: UIColor = .white,
                      corner: CGFloat = 36) -> UIImage {
        render(size) { r in
            let p = UIBezierPath(roundedRect: r.insetBy(dx: 2, dy: 2), cornerRadius: corner)
            bg.setFill(); p.fill()
            text(s, in: r.insetBy(dx: 16, dy: 8), size: font, color: fg)
        }
    }

    static func solid(_ c: UIColor) -> UIImage {
        render(CGSize(width: 8, height: 8)) { r in c.setFill(); UIRectFill(r) }
    }

    static func grid() -> UIImage {
        render(CGSize(width: 128, height: 128)) { r in
            UIColor(red: 0.06, green: 0.07, blue: 0.11, alpha: 1).setFill(); UIRectFill(r)
            UIColor(red: 0.2, green: 0.25, blue: 0.4, alpha: 1).setFill()
            UIRectFill(CGRect(x: 0, y: 0, width: 128, height: 2))
            UIRectFill(CGRect(x: 0, y: 0, width: 2, height: 128))
        }
    }
}
