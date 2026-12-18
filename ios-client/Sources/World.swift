import SceneKit
import UIKit
import simd

final class World {
    static let eyeHeight: Float = 1.6
    static let ipd: Float = 0.064

    let scene = SCNScene()
    let head = SCNNode()
    let leftEye = SCNNode()
    let rightEye = SCNNode()
    let dock = SCNNode()
    private let toast = SCNNode(geometry: SCNPlane(width: 1.3, height: 0.16))
    private var window: WindowNode?
    private var keyboard: KeyboardNode?

    weak var webHost: UIView?
    var onConnect: (() -> Void)?
    var onRecenter: (() -> Void)?
    var handStatus: () -> String = { "" }

    init() {
        buildEnvironment()
        head.position = SCNVector3(0, World.eyeHeight, 0)
        let eyes: [(SCNNode, Float)] = [(leftEye, -World.ipd / 2), (rightEye, World.ipd / 2)]
        for (node, x) in eyes {
            let cam = SCNCamera()
            cam.zNear = 0.03
            cam.zFar = 300
            cam.fieldOfView = 95
            cam.projectionDirection = .vertical
            node.camera = cam
            node.position = SCNVector3(x, 0, 0)
            head.addChildNode(node)
        }
        scene.rootNode.addChildNode(head)
        scene.rootNode.addChildNode(dock)

        toast.geometry?.firstMaterial?.lightingModel = .constant
        toast.position = SCNVector3(0, 2.3, -1.8)
        toast.isHidden = true
        scene.rootNode.addChildNode(toast)

        rebuildDock()
    }

    // MARK: окружение

    private func buildEnvironment() {
        let top = UIColor(red: 0.04, green: 0.05, blue: 0.12, alpha: 1)
        let mid = UIColor(red: 0.22, green: 0.26, blue: 0.42, alpha: 1)
        let low = UIColor(red: 0.05, green: 0.06, blue: 0.1, alpha: 1)
        let side = UI.render(CGSize(width: 8, height: 512)) { r in
            let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                               colors: [top.cgColor, mid.cgColor, low.cgColor] as CFArray,
                               locations: [0, 0.5, 1])!
            UIGraphicsGetCurrentContext()!.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: r.height), options: [])
        }
        scene.background.contents = [side, side, UI.solid(top), UI.solid(low), side, side]

        let floor = SCNFloor()
        floor.reflectivity = 0.06
        let fm = SCNMaterial()
        fm.diffuse.contents = UI.grid()
        fm.diffuse.wrapS = .repeat
        fm.diffuse.wrapT = .repeat
        fm.diffuse.contentsTransform = SCNMatrix4MakeScale(80, 80, 1)
        fm.lightingModel = .constant
        floor.materials = [fm]
        let fn = SCNNode(geometry: floor)
        fn.physicsBody = SCNPhysicsBody.static()
        scene.rootNode.addChildNode(fn)

        for i in 0..<10 {
            let a = Float(i) / 10 * 2 * Float.pi
            let p = SCNNode(geometry: SCNCylinder(radius: 0.18, height: 4))
            let pm = SCNMaterial()
            pm.diffuse.contents = UIColor(white: 0.18, alpha: 1)
            pm.lightingModel = .blinn
            p.geometry?.materials = [pm]
            p.position = SCNVector3(6 * sin(a), 2, -6 * cos(a))
            let strip = SCNNode(geometry: SCNBox(width: 0.04, height: 3.6, length: 0.04, chamferRadius: 0))
            let sm = SCNMaterial()
            sm.diffuse.contents = UIColor.cyan
            sm.emission.contents = UIColor.cyan
            sm.lightingModel = .constant
            strip.geometry?.materials = [sm]
            strip.position = SCNVector3(-0.19 * sin(a), 0, 0.19 * cos(a))
            p.addChildNode(strip)
            scene.rootNode.addChildNode(p)
        }

        let l = SCNNode()
        l.light = SCNLight()
        l.light?.type = .omni
        l.light?.intensity = 900
        l.position = SCNVector3(0, 3.5, 0)
        scene.rootNode.addChildNode(l)
        let amb = SCNNode()
        amb.light = SCNLight()
        amb.light?.type = .ambient
        amb.light?.intensity = 350
        amb.light?.color = UIColor(red: 0.5, green: 0.55, blue: 0.8, alpha: 1)
        scene.rootNode.addChildNode(amb)
    }

    // MARK: док

    func rebuildDock() {
        dock.childNodes.forEach { $0.removeFromParentNode() }
        struct Item { let icon: String; let title: String; let color: UIColor; let action: () -> Void }
        let blue = UIColor(red: 0.13, green: 0.42, blue: 0.9, alpha: 1)
        let violet = UIColor(red: 0.45, green: 0.3, blue: 0.85, alpha: 1)
        let gray = UIColor(red: 0.32, green: 0.35, blue: 0.42, alpha: 1)
        let teal = UIColor(red: 0.1, green: 0.6, blue: 0.55, alpha: 1)

        var items = [
            Item(icon: "🌐", title: "Браузер", color: blue,
                 action: { [weak self] in if let s = self { s.open(BrowserWindow(world: s, url: "https://www.google.com")) } }),
            Item(icon: "🧊", title: "Песочница", color: violet,
                 action: { [weak self] in if let s = self { s.open(SandboxWindow(world: s)) } }),
            Item(icon: "⚙️", title: "Настройки", color: gray,
                 action: { [weak self] in if let s = self { s.open(SettingsWindow(world: s)) } })
        ]
        for app in Prefs.apps.prefix(5) {
            items.append(Item(icon: String(app.name.prefix(1)).uppercased(), title: app.name, color: teal,
                              action: { [weak self] in if let s = self { s.open(BrowserWindow(world: s, url: app.url)) } }))
        }
        items.append(Item(icon: "➕", title: "Свой URL", color: gray, action: { [weak self] in self?.addApp() }))

        let r: Float = 1.5, step: Float = 0.15, y: Float = 1.05
        let n = items.count
        let span = Float(n) * step + 0.1
        let segs = max(8, Int(span / 0.045))
        for k in 0..<segs {
            let a = -span / 2 + (Float(k) + 0.5) * span / Float(segs)
            let rr = r + 0.03
            let w = 2 * rr * sin(span / Float(segs) / 2) + 0.004
            let seg = SCNNode(geometry: SCNPlane(width: CGFloat(w), height: 0.3))
            let m = SCNMaterial()
            m.diffuse.contents = UIColor(white: 0.04, alpha: 0.6)
            m.lightingModel = .constant
            m.isDoubleSided = true
            m.writesToDepthBuffer = false
            seg.geometry?.materials = [m]
            seg.position = SCNVector3(rr * sin(a), y, -rr * cos(a))
            seg.eulerAngles.y = -a
            dock.addChildNode(seg)
        }
        for (i, it) in items.enumerated() {
            let a = (Float(i) - Float(n - 1) / 2) * step
            let b = ButtonNode(width: 0.2, height: 0.2,
                               image: UI.tile(icon: it.icon, title: it.title, color: it.color), action: it.action)
            b.position = SCNVector3(r * sin(a), y, -r * cos(a))
            b.eulerAngles.y = -a
            dock.addChildNode(b)
        }
        let connect = ButtonNode(
            width: 0.9, height: 0.16,
            image: UI.label("🖥  Подключиться к SteamVR (ПК)", size: CGSize(width: 900, height: 160), font: 54,
                            bg: UIColor(red: 0.1, green: 0.55, blue: 0.25, alpha: 0.95)),
            action: { [weak self] in self?.onConnect?() })
        connect.position = SCNVector3(0, y - 0.27, -r)
        dock.addChildNode(connect)
    }

    private func addApp() {
        askText("URL приложения", initial: "https://") { [weak self] url in
            var t = url.trimmingCharacters(in: .whitespaces)
            if !t.contains("://") { t = "https://" + t }
            guard let u = URL(string: t), let host = u.host else { return }
            var apps = Prefs.apps
            apps.append(CustomApp(name: host.replacingOccurrences(of: "www.", with: ""), url: t))
            Prefs.apps = apps
            self?.rebuildDock()
        }
    }

    // MARK: окна, клавиатура, уведомления

    func open(_ w: WindowNode) {
        closeWindow()
        window = w
        w.position = w.anchor
        scene.rootNode.addChildNode(w)
    }

    func closeWindow() {
        window?.willClose()
        window?.removeFromParentNode()
        window = nil
    }

    func askText(_ title: String, initial: String, done: @escaping (String) -> Void) {
        keyboard?.removeFromParentNode()
        dock.isHidden = true
        let k = KeyboardNode(title: title, initial: initial) { [weak self] text in
            self?.keyboard?.removeFromParentNode()
            self?.keyboard = nil
            self?.dock.isHidden = false
            if let t = text { done(t) }
        }
        k.position = SCNVector3(0, 1.0, -1.25)
        k.eulerAngles.x = -0.45
        scene.rootNode.addChildNode(k)
        keyboard = k
    }

    func showToast(_ s: String) {
        toast.geometry?.firstMaterial?.diffuse.contents = UI.label(
            s, size: CGSize(width: 1300, height: 160), font: 40,
            bg: UIColor(red: 0.5, green: 0.15, blue: 0.15, alpha: 0.92))
        toast.isHidden = false
        toast.removeAllActions()
        toast.runAction(.sequence([.wait(duration: 6), .hide()]))
    }
}
