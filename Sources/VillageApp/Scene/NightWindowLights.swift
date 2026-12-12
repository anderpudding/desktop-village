import CoreGraphics
import Foundation
import VillageCore

/// Independent slow glass variation and visit-driven warmth. Small cached masks
/// protect occluding buildings and colored emitters; occupancy adds a little local spill.
struct NightWindowLights {
    static let minimumBrightness = 0.94
    static let levelCount = 9
    static let warmthLevelCount = 17
    static let occupiedColor: RGB = 0xffdf84
    static let occupiedMix = 0.70

    struct Pixel: Hashable { var x: Int, y: Int }
    struct Window {
        var pixels: [Pixel] // Visible warm glass in scene coordinates, never the frame.
        var seed: Int
        var owner: Int
        var isAnimated: Bool { seed%4 != 0 }
    }
    private struct Lamp {
        var window: Window
        var frames: [CGImage]
        var warmFrames: [CGImage]
        var x: Int, y: Int
    }
    let windows: [Window]
    private let lamps: [Lamp]
    var hasMotion: Bool { !lamps.isEmpty }

    init(_ content: Backdrop.Content, art: ArtProvider, foreground: CGImage) {
        guard content.sky == .night, !content.items.isEmpty else { windows=[];lamps=[];return }
        let composition = VillageComposition.compute(items:content.items,width:content.width,level:content.landmark.stage)
        var owner = [Int](repeating:-1,count:content.width*foreground.height)
        var response = [Double](repeating:0,count:owner.count)
        var candidates: [(VillageComposition.Placement,[Pixel])] = []
        for placement in composition.drawOrder {
            // These trees are in the separate layer behind the cached village.
            if case .tree = placement.item.kind { continue }
            let image = art.image(for:placement.item.kind,landmark:content.landmark)
            let source = PixelCanvas(width:image.width,height:image.height)
            source.draw(image,x:0,y:0)
            for y in 0..<image.height { for x in 0..<image.width where source.color(x,y) != nil {
                let xx = placement.item.x+x, yy = content.groundY+y
                if xx>=0 && xx<content.width && yy>=0 && yy<foreground.height {
                    owner[yy*content.width+xx] = placement.sourceIndex
                    response[yy*content.width+xx] = VillageLighting.response(source.color(x,y)!)
                }
            } }
            if VillageComposition.isBuilding(placement.item.kind) {
                for group in Self.groups(in:source) { candidates.append((placement,group)) }
            }
        }
        let surface = PixelCanvas(width:foreground.width,height:foreground.height)
        surface.draw(foreground,x:0,y:0)
        var windows: [Window] = [], lamps: [Lamp] = []
        for (placement,group) in candidates {
            let visible = group.map { Pixel(x:placement.item.x+$0.x,y:content.groundY+$0.y) }.filter {
                $0.x>=0 && $0.x<content.width && $0.y>=0 && $0.y<foreground.height
                && owner[$0.y*content.width+$0.x]==placement.sourceIndex
            }
            guard visible.count>=4 else { continue }
            let x0 = visible.map(\.x).min()!, y0 = visible.map(\.y).min()!
            let x1 = visible.map(\.x).max()!, y1 = visible.map(\.y).max()!
            let x=max(0,x0-2),y=max(0,y0-2)
            let width=min(content.width-1,x1+2)-x+1, height=min(foreground.height-1,y1+2)-y+1
            let mixed = (placement.sourceIndex &* 73856093) ^ (x0 &* 19349663) ^ (y0 &* 83492791)
            let seed = Int(UInt64(bitPattern:Int64(mixed)) & 0x7fff_ffff)
            let window = Window(pixels:visible,seed:seed,owner:placement.sourceIndex)
            windows.append(window)
            let frames = (window.isAnimated ? Array(0..<Self.levelCount) : []).map { level in
                let frame = PixelCanvas(width:width,height:height)
                let brightness = Self.brightness(level:level)
                for pixel in visible {
                    if let color = surface.color(pixel.x,pixel.y) {
                        frame.set(pixel.x-x,pixel.y-y,shade(color,brightness))
                    }
                }
                return frame.image()
            }
            let warmFrames = (0..<Self.warmthLevelCount).map { level in
                let frame=PixelCanvas(width:width,height:height)
                let amount=Double(level)/Double(Self.warmthLevelCount-1)
                if amount>0 {
                    // Tiny area-light landing, restricted to this building's material pixels.
                    // Other windows and colored emitters have zero response and remain untouched.
                    for yy in y..<(y+height) { for xx in x..<(x+width) {
                        let i=yy*content.width+xx
                        guard owner[i]==placement.sourceIndex,response[i]>0 else { continue }
                        let dx=Double(max(0,max(x0-xx,xx-x1)))/3
                        let dy=Double(max(0,max(y0-yy,yy-y1)))/3
                        let distance=dx*dx+dy*dy
                        guard distance<1 else { continue }
                        frame.blend(xx-x,yy-y,0xffc982,0.035*amount*response[i]*pow(1-distance,2))
                    } }
                    for pixel in visible {
                        frame.blend(pixel.x-x,pixel.y-y,Self.occupiedColor,Self.occupiedMix*amount)
                    }
                }
                return frame.image()
            }
            lamps.append(Lamp(window:window,frames:frames,warmFrames:warmFrames,x:x,y:y))
        }
        self.windows=windows
        self.lamps=lamps
    }

    /// Bridge one-pixel mullions so panes of the same window breathe together.
    /// One-row light strips, small lamps and coloured research lights stay steady.
    static func groups(in source: PixelCanvas) -> [[Pixel]] {
        var glass = Set<Pixel>()
        for y in 0..<source.height { for x in 0..<source.width where source.color(x,y)==Pal.lamp {
            glass.insert(Pixel(x:x,y:y))
        } }
        var result: [[Pixel]] = []
        for start in glass.sorted(by:{ $0.y==$1.y ? $0.x<$1.x : $0.y<$1.y }) {
            guard glass.remove(start) != nil else { continue }
            var group = [start], cursor = 0
            while cursor<group.count {
                let point = group[cursor];cursor+=1
                for dy in -2...2 { for dx in -2...2 {
                    let next = Pixel(x:point.x+dx,y:point.y+dy)
                    if glass.remove(next) != nil { group.append(next) }
                } }
            }
            let width = group.map(\.x).max()!-group.map(\.x).min()!+1
            let height = group.map(\.y).max()!-group.map(\.y).min()!+1
            if group.count>=4 && width>=2 && height>=2 { result.append(group) }
        }
        return result
    }

    static func period(seed: Int) -> Double { 22+Double(seed%161)/10 }

    static func level(time: Double, seed: Int) -> Int {
        let duration = period(seed:seed)
        let seconds = time.isFinite ? max(0,time).truncatingRemainder(dividingBy:duration) : 0
        let phase = Double((seed/167)%1009)/1009 * .pi*2
        let wave = 0.5+0.5*sin(seconds * .pi*2/duration+phase)
        return min(levelCount-1,max(0,Int((wave*Double(levelCount-1)).rounded())))
    }

    static func brightness(level: Int) -> Double {
        minimumBrightness+(1-minimumBrightness)*Double(level)/Double(levelCount-1)
    }

    static func warmthLevel(_ amount:Double,seed:Int) -> Int {
        let gain=0.88+Double(seed%5)*0.03
        let safe=amount.isFinite ? min(1,max(0,amount)) : 0
        return Int((safe*gain*Double(warmthLevelCount-1)).rounded())
    }

    func sprites(at time: Double, warmth: [Int:Double] = [:]) -> [SceneSprite] {
        var result: [SceneSprite] = []
        for lamp in lamps {
            if lamp.window.isAnimated {
                result.append((lamp.frames[Self.level(time:time,seed:lamp.window.seed)],lamp.x,lamp.y))
            }
        }
        // Tint over the current independent breathing frame, preserving its small variation.
        for lamp in lamps {
            let level=Self.warmthLevel(warmth[lamp.window.owner,default:0],seed:lamp.window.seed)
            if level>0 { result.append((lamp.warmFrames[level],lamp.x,lamp.y)) }
        }
        return result
    }
}
