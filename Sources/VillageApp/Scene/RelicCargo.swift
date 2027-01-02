import CoreGraphics

/// How a resident takes a relic along: small ones overhead, big ones on a cart.
enum RelicCargo {
    /// Taller relics would dwarf the resident under them.
    static let heldLimit = 13

    static func isPulled(_ relic: CGImage) -> Bool { relic.height > heldLimit }

    /// Only the cart turns round: a relic looks the same as in the Relic Book.
    static func cart(_ relic: CGImage, on cart: CGImage, facing: Int) -> CGImage {
        let g = PixelCanvas(width: max(cart.width, relic.width), height: cart.height + relic.height)
        g.draw(cart, x: (g.width - cart.width) / 2, y: 0, mirrored: facing < 0)
        g.draw(relic, x: (g.width - relic.width) / 2, y: cart.height)
        return g.image()
    }

    /// The lower left corner; y counts from the ground.
    static func origin(image: CGImage, pulled: Bool, residentX: Double, facing: Int, residentWidth: Int,
                       heldHeight: Int, sceneWidth: Int) -> (x: Int, y: Int) {
        let centre = Int(residentX.rounded()), half = residentWidth / 2
        let x = !pulled ? centre - image.width / 2
            : facing > 0 ? centre - half - image.width : centre + half + 1
        return (min(max(x, 0), sceneWidth - image.width), pulled ? 0 : heldHeight)
    }

    /// An exclamation mark with a dark edge, so it can be read against any sky.
    static let surprise: CGImage = {
        let g = PixelCanvas(width: 3, height: 7)
        let edge: RGB = 0x4c463e, stroke: RGB = 0xffe9a8
        g.rect(1, 0, 1, 7, edge); g.rect(0, 1, 3, 5, edge)
        g.set(1, 1, stroke); g.rect(1, 3, 1, 3, stroke)
        return g.image()
    }()
}
