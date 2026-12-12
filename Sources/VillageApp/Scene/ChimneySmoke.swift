import CoreGraphics
import Foundation
import VillageCore

/// Two small, staggered wisps per chimney. Shared tiny frames keep the quiet
/// effect on the existing ambient clock, without particles or another timer.
struct ChimneySmoke {
    static let frameCount = 64
    static let cycleSeconds = 16.0
    static let width = 13
    static let height = 18
    static let originX = 5

    struct Emitter: Equatable {
        var x: Int, y: Int, seed: Int
        var isRear: Bool
    }
    let emitters: [Emitter]
    private let frames: [CGImage]
    private let rearFrames: [CGImage]

    init(_ content: Backdrop.Content, art: ArtProvider) {
        let composition = VillageComposition.compute(items:content.items,width:content.width,level:content.landmark.stage)
        emitters = composition.drawOrder.flatMap { placement in
            art.chimneyOutlets(for:placement.item.kind,landmark:content.landmark).map { outlet in
                Emitter(x:placement.item.x+outlet.x,y:content.groundY+outlet.y,
                        seed:placement.sourceIndex*17+outlet.x*7,isRear:placement.isRear)
            }
        }
        frames = emitters.isEmpty ? [] : Self.makeFrames(phase:content.sky)
        rearFrames = emitters.contains(where: \.isRear) ? Self.makeFrames(phase:content.sky,strength:0.70) : []
    }

    static func frameIndex(time: Double, seed: Int) -> Int {
        let seconds = time.isFinite ? max(0,time).truncatingRemainder(dividingBy:cycleSeconds) : 0
        return ((Int(seconds*4)+seed)%frameCount+frameCount)%frameCount
    }

    static func makeFrames(phase: SkyPhase, strength: Double = 1) -> [CGImage] {
        let color: RGB
        let opacity: Double
        switch phase {
        case .day: (color,opacity) = (0x97a4a1,0.30)
        case .dawn,.sunset: (color,opacity) = (0xc1b5ae,0.27)
        case .night: (color,opacity) = (0x8c95aa,0.22)
        }
        return (0..<frameCount).map { index in
            let g = PixelCanvas(width:width,height:height)
            for delay in [0.0,8.0] {
                let age = (Double(index)/4+delay).truncatingRemainder(dividingBy:cycleSeconds)
                guard age<11 else { continue }
                let variation = delay==0 ? 1.0 : 0.86
                let alpha = opacity*strength*variation*min(1,age/1.25)*pow(1-age/11,1.25)
                let x = originX+Int((age*0.18+sin(age*0.55)*0.55).rounded())
                let y = 1+Int(age*1.15)
                let rx = age<4 ? 1 : 2, ry = age<7 ? 1 : 2
                for dy in -ry...ry { for dx in -rx...rx {
                    // Slightly off-centre clusters avoid a cross-shaped sparkle at the smallest size.
                    let nx = (Double(dx)+0.35)/(Double(rx)+0.2)
                    let ny = (Double(dy)-0.25)/(Double(ry)+0.2)
                    let q = nx*nx+ny*ny
                    guard q<=1 else { continue }
                    g.blend(x+dx,y+dy,color,alpha*(dy<0 ? 0.80 : 1))
                } }
            }
            return g.image()
        }
    }

    func sprites(at time: Double) -> [SceneSprite] {
        emitters.map { emitter in
            let images = emitter.isRear ? rearFrames : frames
            return (images[Self.frameIndex(time:time,seed:emitter.seed)],emitter.x-Self.originX,emitter.y)
        }
    }
}
