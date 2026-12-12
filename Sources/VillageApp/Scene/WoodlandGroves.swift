import Foundation
import VillageCore

/// Five readable tree silhouettes. Large woodland trees recede into orchard trees,
/// saplings and low undergrowth at the village edge, all on the same flat ground.
enum WoodlandGroves {
    enum Species: Int, CaseIterable { case oak, birch, spruce, fruit, blossom }
    struct Tree: Equatable {
        var species: Species
        var x: Int
        /// Overall logical height, including the highest leaf.
        var height: Int
        var radius: Int
        var far: Bool
        var seed: Int
        var start: Int
        var end: Int
    }
    struct Plant: Equatable { var x: Int, radius: Int, height: Int, seed: Int }

    static func plan(framing: VillageFraming) -> [Tree] {
        grovePlan(from:0,to:framing.left,cityAtRight:true,seed:43)
            + grovePlan(from:framing.sceneWidth-framing.right,to:framing.sceneWidth,cityAtRight:false,seed:89)
    }

    static func draw(_ g: PixelCanvas, framing: VillageFraming, ground: Int, includeTrees: Bool = true) {
        let trees=plan(framing:framing)
        if includeTrees {
            for t in trees.filter(\.far) { drawTree(g,tree:t,ground:ground) }
            for t in trees.filter({ !$0.far }) { drawTree(g,tree:t,ground:ground) }
        }
        for (start,end) in [(0,framing.left),(framing.sceneWidth-framing.right,framing.sceneWidth)] {
            guard end-start>=8 else { continue }
            for x in stride(from:start+3,to:end-4,by:9) {
                shrub(g,plant:Plant(x:x,radius:3,height:3+(x%3),seed:x),ground:ground)
            }
            if end-start>=27 {
                g.rect(start+7,ground,8,3,0x6d5745)
                g.rect(start+7,ground+2,8,1,0x9a8058)
            }
        }
    }

    /// Low plants may cross the abstract parcel boundary, but never enter a plot.
    /// They use existing empty pixels, so the dense street and every doorway remain intact.
    static func transitionPlan(framing: VillageFraming, items: [PlacedItem]) -> [Plant] {
        var plants: [Plant]=[]
        for (edge,direction) in [(framing.left,1),(framing.sceneWidth-framing.right,-1)] {
            guard edge>0 && edge<framing.sceneWidth else { continue }
            for (i,distance) in [-6,-2,3,8,14,20,26].enumerated() {
                let x=edge+distance*direction,radius=i<3 ? 3 : 2
                guard x-radius>=0 && x+radius<framing.sceneWidth,
                      !items.contains(where:{ x+radius >= $0.x-1 && x-radius <= $0.x+$0.width }) else { continue }
                plants.append(Plant(x:x,radius:radius,height:max(2,7-i),seed:edge+i*19))
            }
        }
        return plants
    }

    static func drawTransition(_ g: PixelCanvas, framing: VillageFraming, items: [PlacedItem], ground: Int) {
        for p in transitionPlan(framing:framing,items:items) { shrub(g,plant:p,ground:ground) }
    }

    private static func grovePlan(from start: Int,to end: Int,cityAtRight: Bool,seed: Int) -> [Tree] {
        let span=end-start
        guard span>=8 else { return [] }
        var result:[Tree]=[]
        func append(_ species: Species,_ towardCity: Double,_ height: Int,_ radius: Int,_ far: Bool,_ i: Int) {
            let r=max(2,min(radius,max(2,(span-2)/2)))
            let wanted=cityAtRight ? start+Int(Double(span)*towardCity) : end-1-Int(Double(span)*towardCity)
            let x=min(end-1-r,max(start+r,wanted))
            result.append(Tree(species:species,x:x,height:height,radius:r,far:far,seed:seed+i*23,start:start,end:end))
        }
        // The distant layer stops before the inhabited edge; its crowns stay low.
        let distant=max(2,span/20)
        for i in 0..<distant {
            let t=(Double(i)+0.4)/Double(distant)*0.66
            append([Species.oak,.birch,.spruce][i%3],t,29-Int(t*13),min(9,span/5),true,i)
        }
        if span>=45 {
            append(cityAtRight ? .oak : .spruce,0.10,44,13,false,10)
            append(cityAtRight ? .spruce : .oak,0.35,37,10,false,11)
            append(.birch,0.60,29,7,false,12)
            append(cityAtRight ? .fruit : .blossom,0.84,18,6,false,13)
        } else if span>=29 {
            append(cityAtRight ? .oak : .spruce,0.13,36,10,false,10)
            append(.birch,0.48,27,6,false,11)
            append(cityAtRight ? .fruit : .blossom,0.82,17,5,false,12)
        } else {
            append(cityAtRight ? .oak : .spruce,0.18,27,7,false,10)
            append(cityAtRight ? .fruit : .blossom,0.80,15,4,false,11)
        }
        return result
    }

    static func drawTree(_ g: PixelCanvas, tree t: Tree, ground y: Int) {
        let x=t.x,h=t.height,r=t.radius
        let colors: [RGB]
        if t.far { colors=[0x456554,0x58745f,0x6d876b,0x829779,0x96a886] }
        else {
            switch t.species {
            case .oak: colors=[0x37563d,0x4f7044,0x71894d,0x93a259,0xafb36b]
            case .birch: colors=[0x45644a,0x617e52,0x82935d,0xa1aa70,0xb6bc83]
            case .spruce: colors=[0x304f42,0x3e6350,0x54785c,0x6c8c68,0x87a079]
            case .fruit: colors=[0x3e5c40,0x567549,0x7c9359,0xa0aa66,0xb6bb7b]
            case .blossom: colors=[0x5a6b4d,0x7b855d,0x9c9a76,0xb9aa91,0xd3bba8]
            }
        }
        let bark: RGB=t.species == .birch ? (t.far ? 0x879184 : 0xc5bfa6) : (t.far ? 0x576b5b : 0x6e5947)
        let trunkTop=t.species == .spruce ? h*2/3 : h-r/2
        g.rect(x-1,y,2,trunkTop,bark)
        if t.species == .birch {
            for yy in stride(from:y+3,to:y+trunkTop,by:5) { g.rect(x-1,yy,2,1,0x7b7766) }
        }
        if t.species == .spruce {
            for tier in 0..<4 {
                let base=h*(2+tier*2)/10
                let height=max(2,min(h-base,h*3/10))
                let radius=max(2,r*(4-tier)/4)
                for row in 0..<height {
                    let half=radius*(height-row)/height
                    for xx in (x-half)...(x+half) {
                        let tone=(xx<x ? 2 : 1)+((row+t.seed)%4==0 ? 1 : 0)
                        g.set(xx,y+base+row,colors[min(4,tone)])
                    }
                }
                g.rect(x-radius,y+base,2,1,colors[3])
            }
            return
        }
        let crownY=y+h-r
        g.line(x,y+h/3,max(t.start,x-r/2),crownY,bark)
        g.line(x,y+h/2,min(t.end-1,x+r/2),crownY+1,bark)
        switch t.species {
        case .oak:
            for (dx,dy,rx,ry) in [(-r/3,-r/3,r*2/3,r/2),(r/3,-r/4,r*2/3,r/2),(0,r/3,r*2/3,r*2/3)] {
                foliage(g,x:x+dx,y:crownY+dy,rx:max(2,rx),ry:max(1,ry),colors:colors,seed:t.seed)
            }
        case .birch:
            for (dx,dy,rx,ry) in [(-r/3,-r/2,r*2/3,r/2),(r/3,0,r*2/3,r/2),(0,r/2,r/2,r/2)] {
                foliage(g,x:x+dx,y:crownY+dy,rx:max(2,rx),ry:max(1,ry),colors:colors,seed:t.seed+dy)
            }
        case .fruit:
            foliage(g,x:x,y:crownY,rx:r,ry:max(2,r-1),colors:colors,seed:t.seed)
            foliage(g,x:x-r/3,y:crownY+r/2,rx:max(2,r*2/3),ry:max(1,r/2),colors:colors,seed:t.seed+3)
            if !t.far {
                for (dx,dy) in [(-r/2,1),(r/3,r/2),(r/2,-r/3),(-1,-r/2)] {
                    g.set(x+dx,crownY+dy,0xbc7651)
                }
            }
        case .blossom:
            // A spreading ornamental crown rather than a recolored orchard sphere.
            for (dx,dy) in [(-r/2,0),(r/2,1),(0,r/2)] {
                foliage(g,x:x+dx,y:crownY+dy,rx:max(1,r/2),ry:max(1,r/3),colors:colors,seed:t.seed+dx)
            }
            if !t.far {
                for (dx,dy) in [(-r/2,1),(r/2,2),(0,r/2+1)] {
                    g.set(x+dx,crownY+dy,0xe0c8b0)
                }
            }
        case .spruce:break
        }
    }

    private static func foliage(_ g: PixelCanvas,x: Int,y: Int,rx: Int,ry: Int,colors: [RGB],seed: Int) {
        for yy in -ry...ry { for xx in -rx...rx {
            let nx=Double(xx)/Double(rx),ny=Double(yy)/Double(ry)
            guard nx*nx+ny*ny<=1 else { continue }
            let cluster=(((x+xx)/3 &* 31) ^ ((y+yy)/2 &* 17) ^ seed) & 7
            let light=2.0-nx*0.65+ny*0.85+Double(cluster-3)*0.14
            g.set(x+xx,y+yy,colors[min(4,max(0,Int(light.rounded())))])
        } }
    }

    private static func shrub(_ g: PixelCanvas,plant p: Plant,ground: Int) {
        for row in 0..<p.height {
            let t=Double(row)/Double(max(1,p.height))
            let half=Int((Double(p.radius)*(1-t*t).squareRoot()).rounded())
            g.rect(p.x-half,ground+row,half*2+1,1,row<2 ? 0x597446 : 0x8e9d5b)
        }
        g.set(p.x,ground+p.height, p.seed%3==0 ? 0xc8b797 : 0xa4ad6a)
    }
}
