import CoreGraphics
import Foundation
import VillageCore

/// Cached soft area light from visible emissive clusters. Each window lights its
/// own frontage; a rear window never paints a nearer house with its old halo.
/// Surface response and shallow roof exposure follow pixelcore's material/light
/// decomposition, adapted to the approved native palette and flat street.
enum VillageLighting {
    struct SurfaceMap {
        var owner: [Int]
        var response: [Double]
        var exposedRoof: [Bool]
    }
    struct Emitter {
        var x0: Int, x1: Int, y0: Int, y1: Int
        var color: RGB, owner: Int, pixels: Int
    }

    static func surfaces(width: Int, height: Int, ground: Int,
                         placements: [VillageComposition.Placement], art: ArtProvider,
                         landmark: LandmarkAppearance, includeTrees: Bool) -> SurfaceMap {
        var map=SurfaceMap(owner:[Int](repeating:-1,count:width*height),
                           response:[Double](repeating:0,count:width*height),
                           exposedRoof:[Bool](repeating:false,count:width*height))
        for y in max(0,ground-2)..<min(height,max(0,ground)) {
            for x in 0..<width { map.response[y*width+x]=0.35 }
        }
        for placement in placements {
            if !includeTrees, case .tree = placement.item.kind { continue }
            let image=art.image(for:placement.item.kind,landmark:landmark)
            let g=PixelCanvas(width:image.width,height:image.height)
            g.draw(image,x:0,y:0)
            let building=VillageComposition.isBuilding(placement.item.kind)
            let organic: Bool
            if case .building(.mystic,_) = placement.item.kind { organic=true } else { organic=false }
            let tops=(0..<image.width).map { x in (0..<image.height).reversed().first { g.color(x,$0) != nil } ?? -1 }
            for y in 0..<image.height { for x in 0..<image.width {
                guard let color=g.color(x,y) else { continue }
                let xx=placement.item.x+x,yy=ground+y
                guard xx>=0 && xx<width && yy>=0 && yy<height else { continue }
                let i=yy*width+xx
                map.owner[i]=placement.sourceIndex
                map.response[i]=response(color)
                let clay=[RGB(0x8f4e3d),0xba714e,0xd79a67].contains(color)
                map.exposedRoof[i]=building && (!organic || clay) && isRoof(color) && y>=tops[x]-2
            } }
        }
        return map
    }

    static func response(_ color: RGB) -> Double {
        if Pal.lights.contains(color) { return 0 }
        switch color {
        case 0xaa8975,0xd4b38c,0xead0a4: return 1 // matte plaster
        case 0x4c3740: return 0.60 // a recessed timber joint still receives a little warm spill
        case 0x725040,0xa07350,0xc59965: return 0.82
        case 0x50555d,0x7b7d7d,0xaaa89b: return 0.88
        case 0x436873,0x72999e,0xaec3b9: return 0.30
        case 0x344c40,0x536a46,0x809452,0xadb96b,0x504355,0x78586e,0xa3798a,
             0x8f4e3d,0xba714e,0xd79a67: return 0.28
        default: return 0.40
        }
    }

    private static func isRoof(_ color: RGB) -> Bool {
        [RGB(0x344c40),0x536a46,0x809452,0xadb96b,0x504355,0x78586e,0xa3798a,0x436873,0x8f4e3d,0xba714e,0xd79a67].contains(color)
    }

    static func emitters(_ source: PixelCanvas, surfaces: SurfaceMap) -> [Emitter] {
        let width=source.width,height=source.height
        var remaining=Set<Int>()
        for y in 0..<height { for x in 0..<width {
            if let color=source.color(x,y), Pal.lights.contains(color) { remaining.insert(y*width+x) }
        } }
        var result: [Emitter]=[]
        for start in remaining.sorted() {
            guard remaining.remove(start) != nil else { continue }
            let color=source.color(start%width,start/width)!,owner=surfaces.owner[start]
            var group=[start],cursor=0
            while cursor<group.count {
                let i=group[cursor];cursor+=1
                let x=i%width,y=i/width
                for dy in -2...2 { for dx in -2...2 {
                    let xx=x+dx,yy=y+dy
                    guard xx>=0 && xx<width && yy>=0 && yy<height else { continue }
                    let next=yy*width+xx
                    if remaining.contains(next), surfaces.owner[next]==owner, source.color(xx,yy)==color {
                        remaining.remove(next);group.append(next)
                    }
                } }
            }
            result.append(Emitter(x0:group.map { $0%width }.min()!,x1:group.map { $0%width }.max()!,
                                  y0:group.map { $0/width }.min()!,y1:group.map { $0/width }.max()!,
                                  color:color,owner:owner,pixels:group.count))
        }
        return result
    }

    static func render(_ source: PixelCanvas, content: Backdrop.Content,
                       placements: [VillageComposition.Placement], art: ArtProvider, includeTrees: Bool) -> CGImage {
        let w=source.width,h=source.height,light=HourLight.of(content.sky)
        let out=PixelCanvas(width:w,height:min(content.height,content.groundY+136))
        let lit=PixelCanvas(width:w,height:h)
        lit.draw(source.image(),x:0,y:0)
        lit.mapColors(light.apply)
        // Day uses the existing hour transform exactly; no local lights or blue rim.
        guard light.glow>0 else { out.draw(lit.image(),x:0,y:0);return out.image() }
        let map=surfaces(width:w,height:h,ground:content.groundY,placements:placements,art:art,
                         landmark:content.landmark,includeTrees:includeTrees)
        let sources=emitters(source,surfaces:map)
        var energy=[Double](repeating:0,count:w*h)
        var red=energy,green=energy,blue=energy
        for emitter in sources {
            let warm=emitter.color==Pal.lamp
            let reach=warm ? 6 : 4
            let strength=(warm ? 0.24 : 0.12)*light.glow*(emitter.pixels<4 ? 0.55 : 1)
            for y in max(0,emitter.y0-reach)...min(h-1,emitter.y1+reach) {
                for x in max(0,emitter.x0-reach)...min(w-1,emitter.x1+reach) {
                    let i=y*w+x
                    let dx=Double(max(0,max(emitter.x0-x,x-emitter.x1)))/Double(reach)
                    let dy=Double(max(0,max(emitter.y0-y,y-emitter.y1)))/Double(reach)
                    let distance=dx*dx+dy*dy
                    guard distance<1 else { continue }
                    if source.color(x,y) == nil {
                        // A tiny air glow at the silhouette, never a broad coloured fog over the sky.
                        if distance<0.25 { out.blend(x,y,emitter.color,0.035*pow(1-distance*4,2)*light.glow) }
                        continue
                    }
                    guard map.response[i]>0,
                          map.owner[i]==emitter.owner || (map.owner[i] == -1 && y<content.groundY) else { continue }
                    let direction=y>emitter.y1 ? 0.72 : 1.0
                    let amount=strength*pow(1-distance,2)*map.response[i]*direction
                    energy[i]+=amount
                    red[i]+=Double((emitter.color >> 16)&255)*amount
                    green[i]+=Double((emitter.color >> 8)&255)*amount
                    blue[i]+=Double(emitter.color&255)*amount
                }
            }
        }
        for y in 0..<h { for x in 0..<w {
            let i=y*w+x
            guard var color=lit.color(x,y) else { continue }
            if content.sky == .night && map.exposedRoof[i] { color=mix(color,0x8c9bb2,0.06) }
            if energy[i]>0 {
                let hue=(UInt32((red[i]/energy[i]).rounded()) << 16)
                    | (UInt32((green[i]/energy[i]).rounded()) << 8) | UInt32((blue[i]/energy[i]).rounded())
                color=mix(color,hue,min(0.28,energy[i]))
            }
            out.set(x,y,color)
        } }
        return out.image()
    }
}
