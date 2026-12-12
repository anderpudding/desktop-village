import CoreGraphics
import Foundation
import VillageCore

/// A few low, slow lights close to the inhabited woodland edge. Fixed flight
/// paths and a shared tiny glow cache use the existing quiet ambient clock.
struct WoodlandFireflies {
    static let maximumCount=5
    static let levelCount=17
    static let coreOpacity=0.28
    static let horizontalRadius=2
    static let verticalRadius=1

    struct Firefly: Equatable {
        var x: Int, y: Int, seed: Int
        var phase: Double
        var start: Int, end: Int // Reserved woodland interval; the whole glow stays inside it.
    }
    struct Position: Equatable { var x: Int, y: Int }
    let fireflies: [Firefly]
    private let frames: [CGImage]
    var hasMotion: Bool { !fireflies.isEmpty }

    init(_ content: Backdrop.Content) {
        fireflies=Self.plan(content)
        frames=fireflies.isEmpty ? [] : Self.makeFrames()
    }

    static func plan(_ content: Backdrop.Content) -> [Firefly] {
        guard content.sky == .night, !content.items.isEmpty, let frame=content.framing,
              frame.sceneWidth==content.width, content.height-content.groundY>=12 else { return [] }
        func edge(_ start: Int,_ end: Int,_ left: Bool) -> [Firefly] {
            let span=end-start
            let count=span>=40 ? (left ? 3 : 2) : span>=18 ? 2 : span>=12 ? 1 : 0
            return (0..<count).map { index in
                let distance=[5,12,23][index]
                let x=left ? end-distance : start+distance
                let y=content.groundY+min(6+(index*5+(left ? 0 : 3))%9,content.height-content.groundY-4)
                let mixed=(x &* 19349663) ^ (index &* 73856093) ^ (left ? 43 : 89)
                let seed=Int(UInt64(bitPattern:Int64(mixed)) & 0x7fff_ffff)
                return Firefly(x:x,y:y,seed:seed,phase:0,start:start,end:end)
            }
        }
        let left=edge(0,frame.left,true),right=edge(frame.sceneWidth-frame.right,frame.sceneWidth,false)
        var result: [Firefly]=[]
        // Spread the initial phases across both forest margins, rather than lighting one side together.
        for index in 0..<max(left.count,right.count) {
            if index<left.count { result.append(left[index]) }
            if index<right.count { result.append(right[index]) }
        }
        for index in result.indices { result[index].phase=Double(index)/Double(result.count) * .pi*2 }
        return result
    }

    static func period(seed: Int) -> Double { 12+Double(seed%81)/10 }

    static func level(time: Double, firefly: Firefly) -> Int {
        let duration=period(seed:firefly.seed)
        let seconds=time.isFinite ? max(0,time).truncatingRemainder(dividingBy:duration) : 0
        let pulse=max(0,sin(seconds * .pi*2/duration+firefly.phase))
        return min(levelCount-1,max(0,Int((pulse*pulse*Double(levelCount-1)).rounded())))
    }

    static func position(time: Double, firefly: Firefly) -> Position {
        let time=time.isFinite ? max(0,time) : 0
        let horizontalPeriod=24+Double(firefly.seed%141)/10
        let verticalPeriod=30+Double((firefly.seed/11)%141)/10
        let dx=Int((Double(horizontalRadius)*sin(time.truncatingRemainder(dividingBy:horizontalPeriod) * .pi*2/horizontalPeriod+firefly.phase)).rounded())
        let dy=Int((Double(verticalRadius)*sin(time.truncatingRemainder(dividingBy:verticalPeriod) * .pi*2/verticalPeriod+firefly.phase*0.73+1.2)).rounded())
        return Position(x:firefly.x+dx,y:firefly.y+dy)
    }

    static func makeFrames() -> [CGImage] {
        (0..<levelCount).map { level in
            let g=PixelCanvas(width:3,height:3),strength=Double(level)/Double(levelCount-1)
            for y in 0..<3 { for x in 0..<3 {
                let opacity=(x==1 && y==1) ? coreOpacity : (x==1 || y==1) ? 0.035 : 0.016
                g.blend(x,y,0xc8d99a,opacity*strength)
            } }
            return g.image()
        }
    }

    func sprites(at time: Double) -> [SceneSprite] {
        fireflies.map { firefly in
            let point=Self.position(time:time,firefly:firefly)
            return (frames[Self.level(time:time,firefly:firefly)],point.x-1,point.y-1)
        }
    }
}
