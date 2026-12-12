import CoreGraphics
import Foundation

/// The existing one-pixel stars keep their positions. A sparse subset changes
/// only ten percent of its contrast, behind the cloud layers.
struct StarTwinkle {
    static let minimumContrast = 0.90
    static let levelCount = 9
    static let maximumStars = 64

    struct Star: Equatable {
        var x: Int, y: Int, seed: Int
        var background: RGB, lit: RGB
    }
    let stars: [Star]
    private let frames: [[CGImage]]
    var hasMotion: Bool { !stars.isEmpty }

    init(stars: [Star]) {
        self.stars=stars
        frames=stars.map { star in
            (0..<Self.levelCount).map { level in
                let g=PixelCanvas(width:1,height:1)
                g.set(0,0,mix(star.background,star.lit,Self.contrast(level:level)))
                return g.image()
            }
        }
    }

    static func period(seed: Int) -> Double { 18+Double(seed%141)/10 }

    static func level(time: Double, seed: Int) -> Int {
        let duration=period(seed:seed)
        let seconds=time.isFinite ? max(0,time).truncatingRemainder(dividingBy:duration) : 0
        let phase=Double((seed/149)%1013)/1013 * .pi*2
        let wave=0.5+0.5*sin(seconds * .pi*2/duration+phase)
        return min(levelCount-1,max(0,Int((wave*Double(levelCount-1)).rounded())))
    }

    static func contrast(level: Int) -> Double {
        minimumContrast+(1-minimumContrast)*Double(level)/Double(levelCount-1)
    }

    func sprites(at time: Double, ground: Int) -> [SceneSprite] {
        stars.enumerated().map { i,star in
            (frames[i][Self.level(time:time,seed:star.seed)],star.x,ground+star.y)
        }
    }
}
