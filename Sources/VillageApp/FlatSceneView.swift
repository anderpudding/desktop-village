import AppKit
import VillageCore

/// Stand-in scene until the village art lands: one sky colour and a strip of ground.
final class FlatSceneView: NSView, FrameDriven {
    struct Look: Equatable {
        var sky: SkyPhase
        var hasGround: Bool
        /// Points from the bottom edge of the screen where the ground line starts.
        var groundInset: CGFloat
    }

    /// Height of the visible strip above the inset, in logical pixels.
    private static let stripHeight: CGFloat = 8

    private let scene = CALayer()
    private let ground = CALayer()
    private(set) var look: Look?

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        for l in [scene, ground] {
            l.anchorPoint = .zero
            l.contentsScale = 1
            l.magnificationFilter = .nearest
        }
        ground.backgroundColor = CGColor(srgbRed: 0.29, green: 0.45, blue: 0.24, alpha: 1)
        scene.addSublayer(ground)
        layer?.addSublayer(scene)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func show(_ new: Look) {
        guard new != look else { return }
        look = new
        rebuild()
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        rebuild()
    }

    func tick(dt: Double) {}

    private func rebuild() {
        guard let look else { return }
        let scale = FramePolicy.pixelScale(screenHeight: bounds.height)
        let size = FramePolicy.logicalSize(for: bounds.size)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        scene.position = .zero
        scene.bounds = CGRect(origin: .zero, size: size)
        scene.transform = CATransform3DMakeScale(scale, scale, 1)
        scene.backgroundColor = Self.skyColor(look.sky)
        ground.isHidden = !look.hasGround
        ground.position = .zero
        // The Dock is translucent, so the ground fills everything below the strip too.
        ground.bounds = CGRect(x: 0, y: 0, width: size.width, height: look.groundInset / scale + Self.stripHeight)
        CATransaction.commit()
    }

    private static func skyColor(_ phase: SkyPhase) -> CGColor {
        switch phase {
        case .dawn: return CGColor(srgbRed: 0.93, green: 0.70, blue: 0.62, alpha: 1)
        case .day: return CGColor(srgbRed: 0.48, green: 0.72, blue: 0.91, alpha: 1)
        case .sunset: return CGColor(srgbRed: 0.91, green: 0.50, blue: 0.36, alpha: 1)
        case .night: return CGColor(srgbRed: 0.10, green: 0.12, blue: 0.26, alpha: 1)
        }
    }
}
