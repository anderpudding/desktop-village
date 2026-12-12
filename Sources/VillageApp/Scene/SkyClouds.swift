import Foundation
import VillageCore

/// Sculpted cumulus clusters and thin wind trails, cached as three drifting tiles.
/// Each puff contributes a lit curved surface, so shading follows the individual
/// cloud volumes instead of repeating a horizontal stripe through every cloud.
enum SkyClouds {
    private struct Puff {
        var x: Double, y: Double, rx: Double, ry: Double, depth: Double
    }

    static func draw(_ g: PixelCanvas, phase: SkyPhase, band: Int? = nil) {
        var rng = SeededRNG(seed: 0xc10d)
        let w = Double(g.width), h = Double(g.height)
        let palette: [RGB]
        switch phase {
        case .day: palette = [0x829fbf,0x9bb7cf,0xb2cbdc,0xcaddE6,0xe0eaf0,0xedf4f4,0xfafaf0,0xfffbea]
        case .dawn: palette = [0x897caa,0xa68aae,0xbf9dbd,0xd4adc5,0xe7bfd0,0xf5d0cf,0xffe0d1,0xffebd4]
        case .sunset: palette = [0x987da6,0xb28aaa,0xc99bb5,0xe1acba,0xf0bdbe,0xf9cfbc,0xffddba,0xffebc8]
        case .night: palette = [0x29365c,0x303e66,0x394973,0x44557f,0x50618b,0x5b6e98,0x6b7da3,0x8190b4]
        }
        // Far, long banks near the horizon; small detail gives a sense of distance.
        for i in 0..<max(4,g.width/125) {
            let cx = Double(i)*125 + Double.random(in: -24...24,using: &rng)
            bank(g, x: cx, y: h * Double.random(in: 0.19...0.32,using: &rng),
                 span: Double.random(in: 100...170,using: &rng), rise: 13,
                 palette: palette, alpha: phase == .night ? 0.13 : 0.55, visible:band == nil || band == 0, rng: &rng)
        }
        // Unequal heights and scales: leave an open corridor through the centre sky.
        let positions: [(Double,Double,Double,Double)] = [
            (0.06,0.41,0.33,0.19), (0.80,0.55,0.40,0.24),
            (0.47,0.27,0.27,0.11), (0.96,0.31,0.26,0.13)
        ]
        for (x,y,span,rise) in positions {
            bank(g, x: w*x, y: h*y, span: min(275,max(100,w*span)),
                 rise: min(90,max(28,h*rise)), palette: palette,
                 alpha: phase == .night ? 0.32 : 0.94, visible:band == nil || band == 1, rng: &rng)
        }
        // Swept high cirrus: narrow, broken ribbons rather than isolated round blobs.
        for i in 0..<6 where band == nil || band == 2 {
            let x = Double(i) * w/5 - 40
            let y = h * [0.88,0.73,0.93,0.82,0.70,0.91][i]
            wisps(g,x: x,y: y,length: min(180,w*0.26),palette: palette,
                  alpha: phase == .night ? 0.12 : 0.65,seed: i)
        }
    }

    private static func bank(_ g: PixelCanvas,x: Double,y: Double,span: Double,rise: Double,
                             palette: [RGB],alpha: Double,visible: Bool,rng: inout SeededRNG) {
        var puffs: [Puff] = []
        // A loosely connected lower skirt with a taller, off-centre crown.
        for i in 0..<15 {
            let u = Double(i)/14
            let rx = span * Double.random(in: 0.055...0.115,using: &rng)
            puffs.append(Puff(x:x-span/2+u*span,y:y+Double.random(in: -3...5,using: &rng),
                              rx:rx,ry:rise*Double.random(in: 0.12...0.27,using: &rng),depth:2))
        }
        for i in 0..<22 {
            let u = Double.random(in: -0.36...0.36,using: &rng)
            let crown = max(0,1-abs(u-0.10)*2.3)
            let yy = y + rise * crown * Double.random(in: 0.18...0.74,using: &rng)
            let r = rise * Double.random(in: 0.12...0.27,using: &rng)
            puffs.append(Puff(x:x+span*u,y:yy,rx:r*Double.random(in: 0.9...1.4,using: &rng),
                              ry:r,depth:Double(i%4)*2))
        }
        let crowns = puffs
        for parent in crowns.suffix(22) {
            for _ in 0..<5 {
                let angle = Double.random(in: 0...Double.pi,using: &rng)
                let r = max(2,parent.ry * Double.random(in: 0.23...0.43,using: &rng))
                puffs.append(Puff(x:parent.x+cos(angle)*parent.rx*0.88,
                                  y:parent.y+sin(angle)*parent.ry*0.9,
                                  rx:r*1.25,ry:r,depth:parent.depth-3))
            }
        }
        // Small lobes on the skirt break the smooth ellipse and its flat bottom.
        for _ in 0..<22 {
            let u = Double.random(in: -0.5...0.5,using: &rng)
            puffs.append(Puff(x:x+span*u,y:y+Double.random(in: -5...10,using: &rng),
                              rx:Double.random(in: 3...8,using: &rng),ry:Double.random(in: 2...5,using: &rng),depth:8))
        }
        guard visible else { return } // Still consume the same shape RNG in every band.
        let x0 = g.wrapsX ? Int(x-span*0.65) : max(0,Int(x-span*0.65))
        let x1 = g.wrapsX ? Int(x+span*0.65) : min(g.width-1,Int(x+span*0.65))
        let y0 = max(0,Int(y-rise*0.35)),y1 = min(g.height-1,Int(y+rise*1.12))
        guard x0<=x1 && y0<=y1 else { return }
        let width=x1-x0+1,height=y1-y0+1
        var z=[Double](repeating: -.infinity,count:width*height)
        var values=[Double](repeating:0,count:z.count)
        for p in puffs {
            let left=max(x0,Int(p.x-p.rx)),right=min(x1,Int(p.x+p.rx))
            let low=max(y0,Int(p.y-p.ry)),high=min(y1,Int(p.y+p.ry))
            guard left<=right && low<=high else { continue }
            for yy in low...high { for xx in left...right {
                let nx=(Double(xx)-p.x)/p.rx,ny=(Double(yy)-p.y)/p.ry
                let q=nx*nx+ny*ny
                guard q<1 else { continue }
                let nz=(1-q).squareRoot(),depth=p.depth+nz*min(p.rx,p.ry)
                let index=(yy-y0)*width+xx-x0
                guard depth>z[index] else { continue }
                z[index]=depth
                let illumination=max(0,-nx*0.43+ny*0.64+nz*0.64)
                let altitude=min(1,max(0,(Double(yy)-y+rise*0.2)/(rise*1.1)))
                let texture = noise(Double(xx)/9,Double(yy)/7,seed:13)*0.6
                    + noise(Double(xx)/21,Double(yy)/17,seed:37)*0.4
                values[index]=min(1,max(0,0.10+illumination*0.12+altitude*0.48+texture*0.40))
            } }
        }
        for yy in y0...y1 { for xx in x0...x1 {
            let index=(yy-y0)*width+xx-x0
            guard z[index] != -.infinity else { continue }
            let tone=min(palette.count-1,Int((values[index]*Double(palette.count-1)).rounded()))
            g.blend(xx,yy,palette[tone],alpha)
        } }
        wisps(g,x:x-span*0.6,y:y-5,length:span*1.15,palette:palette,alpha:alpha*0.45,seed:Int(x))
    }

    /// Coherent broad patches keep the cloud painted in clusters rather than
    /// giving each overlapping lobe a separate concentric "stone" highlight.
    private static func noise(_ x: Double,_ y: Double,seed: Int) -> Double {
        let ix=Int(floor(x)),iy=Int(floor(y))
        func value(_ x: Int,_ y: Int) -> Double {
            var h=UInt64(bitPattern:Int64(x &* 374761393 ^ y &* 668265263 ^ seed))
            h=(h ^ (h >> 13)) &* 1274126177
            return Double((h ^ (h >> 16)) & 1023)/1023
        }
        let fx=x-floor(x),fy=y-floor(y)
        let sx=fx*fx*(3-2*fx),sy=fy*fy*(3-2*fy)
        let a=value(ix,iy)*(1-sx)+value(ix+1,iy)*sx
        let b=value(ix,iy+1)*(1-sx)+value(ix+1,iy+1)*sx
        return a*(1-sy)+b*sy
    }

    private static func wisps(_ g: PixelCanvas,x: Double,y: Double,length: Double,
                              palette: [RGB],alpha: Double,seed: Int) {
        let n=max(1,Int(length))
        for i in 0..<n {
            let t=Double(i)/Double(n),taper=sin(t * .pi)
            let cy=Int(y+sin(t*3.5+Double(seed))*3+t*12)
            let height=max(1,Int(taper*4))
            for row in 0..<height where (i+row*7+abs(seed))%23<18 {
                g.blend(Int(x)+i,cy+row,palette[min(6,3+row)],alpha*taper)
            }
        }
    }
}
