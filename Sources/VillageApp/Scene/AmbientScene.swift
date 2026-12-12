import CoreGraphics
import Foundation
import VillageCore

typealias SceneSprite = (image: CGImage, x: Int, y: Int)

/// Rasterize only when the scene changes. A tick selects small cached tree poses
/// and moves repeated cloud tiles by whole pixels; buildings and sky never rebake.
struct AmbientScene {
    static let cloudSpeeds = [0.12, 0.32, 0.20] // logical pixels per second: distant banks, cumulus, cirrus
    private let content: Backdrop.Content
    private let sky: SkyLayers
    private let front: CGImage
    private let trees: [Tree]
    private let smoke: ChimneySmoke
    private let windows: NightWindowLights
    private let stars: StarTwinkle
    private let fireflies: WoodlandFireflies

    private struct Tree {
        var frames: [CGImage]
        var x: Int, y: Int, seed: Int
    }

    init(_ content: Backdrop.Content, art: ArtProvider) {
        self.content = content
        fireflies = WoodlandFireflies(content)
        smoke = ChimneySmoke(content,art:art)
        sky = art.skyLayers(content.sky,size:CGSize(width:content.width,height:max(1,content.height-content.groundY)))
        stars = StarTwinkle(stars:sky.stars)
        front = Backdrop.foreground(content,art:art,includeTrees:false)
        windows = NightWindowLights(content,art:art,foreground:front)
        var trees: [Tree] = []
        let light = HourLight.of(content.sky)
        if !content.items.isEmpty, let framing = content.framing {
            let plan = WoodlandGroves.plan(framing:framing)
            for original in plan.filter(\.far) + plan.filter({ !$0.far }) {
                var local = original
                local.x = original.radius+1
                local.start = 0
                local.end = original.radius*2+3
                let g = PixelCanvas(width:local.end,height:original.height+1)
                WoodlandGroves.drawTree(g,tree:local,ground:0)
                let image = light.lit(g.image())
                trees.append(Tree(frames:original.far ? [image] : Self.windFrames(image),
                                  x:original.x-original.radius-1-(original.far ? 0 : 1),
                                  y:content.groundY,seed:original.seed))
            }
        }
        // Young villages also have small, individually placed meadow trees.
        for item in content.items {
            guard case .tree = item.kind else { continue }
            let image = light.lit(art.image(for:item.kind,landmark:content.landmark))
            trees.append(Tree(frames:Self.windFrames(image),x:item.x-1,y:content.groundY,seed:item.x))
        }
        self.trees = trees
    }

    var hasMotion: Bool { !sky.clouds.isEmpty || trees.contains { $0.frames.count>1 } || !smoke.emitters.isEmpty || windows.hasMotion || stars.hasMotion || fireflies.hasMotion }

    static func cloudOffset(time: Double, band: Int, width: Int) -> Int {
        guard time.isFinite, time>0, width>0 else { return 0 }
        return Int((time*cloudSpeeds[band]).truncatingRemainder(dividingBy:Double(width)))
    }

    static func windPose(time: Double, seed: Int) -> Int {
        let period = 10 + Double(abs(seed)%31)/10
        let phase = Double(abs(seed)%97)/97 * .pi*2
        return Int((sin(time * .pi*2/period+phase)*2).rounded())+2
    }

    /// One logical pixel at the crown, zero throughout the lower third of the trunk.
    static func windFrames(_ image: CGImage) -> [CGImage] {
        let source = PixelCanvas(width:image.width,height:image.height)
        source.draw(image,x:0,y:0)
        return [-1.0,-0.55,0,0.55,1].map { lean in
            let frame = PixelCanvas(width:image.width+2,height:image.height)
            let fixed = max(1,image.height/3)
            for y in 0..<image.height {
                let height = Double(max(0,y-fixed))/Double(max(1,image.height-1-fixed))
                let offset = Int((lean*height*height).rounded())
                for x in 0..<image.width {
                    if let color = source.color(x,y) { frame.set(x+1+offset,y,color) }
                }
            }
            return frame.image()
        }
    }

    func sprites(at time: Double, windowWarmth: [Int:Double] = [:]) -> [SceneSprite] {
        var result: [SceneSprite] = [(sky.base,0,content.groundY)]
        result.append(contentsOf:stars.sprites(at:time,ground:content.groundY))
        for (band,image) in sky.clouds.enumerated() {
            let offset = Self.cloudOffset(time:time,band:band,width:content.width)
            result.append((image,offset-content.width,content.groundY))
            result.append((image,offset,content.groundY))
        }
        if let horizon = sky.horizon { result.append((horizon,0,content.groundY)) }
        for tree in trees {
            let pose = tree.frames.count==1 ? 0 : Self.windPose(time:time,seed:tree.seed)
            result.append((tree.frames[pose],tree.x,tree.y))
        }
        // Low lights sit in front of the trees, behind the verge and buildings.
        result.append(contentsOf:fireflies.sprites(at:time))
        // The cached village occludes wisps from chimneys behind a neighbouring roof.
        result.append(contentsOf:smoke.sprites(at:time))
        result.append((front,0,0))
        result.append(contentsOf:windows.sprites(at:time,warmth:windowWarmth))
        return result
    }
}
