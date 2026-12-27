// Labels and review composition only. Native relic pixels are authored in make_relics.py.
import Foundation
import CoreGraphics
import CoreText
import ImageIO
import UniformTypeIdentifiers

struct Entry: Decodable {
    let id: String, grade: String, nameKo: String, file: String
    let width: Int, height: Int
}
let manifest=URL(fileURLWithPath:CommandLine.arguments[1])
let source=URL(fileURLWithPath:CommandLine.arguments[2])
let output=URL(fileURLWithPath:CommandLine.arguments[3])
let entries=try JSONDecoder().decode([Entry].self,from:Data(contentsOf:manifest))
let grades=["common","rare","epic","legendary"]
let maximumHeights=["common":12,"rare":16,"epic":20,"legendary":24]
let columns=5,margin=24,gap=12,cellWidth=216,scale=8
let width=margin*2+columns*cellWidth+(columns-1)*gap
let height=grades.reduce(110) { y,grade in
    let count=entries.filter{$0.grade==grade}.count
    return y+54+((count+columns-1)/columns)*(maximumHeights[grade]!*scale+72)+24
}+40
let space=CGColorSpace(name:CGColorSpace.sRGB)!

func color(_ rgb:Int)->CGColor {
    CGColor(colorSpace:space,components:[CGFloat((rgb>>16)&255)/255,CGFloat((rgb>>8)&255)/255,CGFloat(rgb&255)/255,1])!
}
func canvas(_ w:Int,_ h:Int)->CGContext {
    CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:w*4,space:space,
              bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
}
func solid(_ image:CGImage,_ rgb:Int)->CGImage {
    let g=canvas(image.width,image.height)
    g.draw(image,in:CGRect(x:0,y:0,width:image.width,height:image.height))
    let p=g.data!.bindMemory(to:UInt8.self,capacity:image.width*image.height*4)
    for i in 0..<(image.width*image.height) where p[i*4+3]>0 {
        p[i*4]=UInt8((rgb>>16)&255);p[i*4+1]=UInt8((rgb>>8)&255);p[i*4+2]=UInt8(rgb&255);p[i*4+3]=255
    }
    return g.makeImage()!
}
func sheet(_ mode:String,_ file:String) throws {
    let dark=mode=="dark",silhouette=mode=="silhouette"
    let background=dark ? 0x192b35:0xf4ead7
    let card=dark ? 0x243945:0xfffaf0
    let ink=dark ? 0xf1e4c8:0x4c4035
    let muted=dark ? 0xb1c3bd:0x776957
    let g=canvas(width,height)
    func rect(_ x:Int,_ top:Int,_ w:Int,_ h:Int,_ rgb:Int) {
        g.setFillColor(color(rgb));g.fill(CGRect(x:x,y:height-top-h,width:w,height:h))
    }
    func text(_ value:String,_ x:Int,_ top:Int,_ size:Int,_ rgb:Int,_ centered:Bool=false,_ maxWidth:Int=0) {
        var pointSize=CGFloat(size)
        func line()->CTLine {
            let font=CTFontCreateWithName("AppleSDGothicNeo-Regular" as CFString,pointSize,nil)
            let attributes:[NSAttributedString.Key:Any]=[
                NSAttributedString.Key(kCTFontAttributeName as String):font,
                NSAttributedString.Key(kCTForegroundColorAttributeName as String):color(rgb)]
            return CTLineCreateWithAttributedString(NSAttributedString(string:value,attributes:attributes))
        }
        var l=line(),w=CTLineGetTypographicBounds(l,nil,nil,nil)
        while maxWidth>0 && w>Double(maxWidth) && pointSize>10 { pointSize-=1;l=line();w=CTLineGetTypographicBounds(l,nil,nil,nil) }
        g.setShouldAntialias(true)
        g.textPosition=CGPoint(x:CGFloat(x)-(centered ? CGFloat(w)/2:0),y:CGFloat(height-top)-pointSize)
        CTLineDraw(l,g)
    }
    rect(0,0,width,height,background)
    text(silhouette ? "숲 마을의 유물 · 단색 실루엣 30종":"숲 마을의 유물 · 30가지 작은 발견",margin,24,28,ink)
    text("1단계 검토  ·  원본 1px = 시트 8px  ·  이름은 기존 유물 도감 기준",margin,64,14,muted)
    var top=110
    for grade in grades {
        let group=entries.filter{$0.grade==grade},cap=maximumHeights[grade]!
        text("\(grade.uppercased())  ·  \(group.count)종",margin,top,18,ink)
        top+=54
        let cellHeight=cap*scale+72
        for (index,entry) in group.enumerated() {
            let x=margin+(index%columns)*(cellWidth+gap),y=top+(index/columns)*cellHeight
            rect(x,y,cellWidth,cellHeight-gap,card)
            let path=source.appendingPathComponent(entry.file)
            guard let src=CGImageSourceCreateWithURL(path as CFURL,nil),let original=CGImageSourceCreateImageAtIndex(src,0,nil) else {
                throw NSError(domain:"relic-review",code:1,userInfo:[NSLocalizedDescriptionKey:path.path])
            }
            let image=silhouette ? solid(original,0x594838):original
            let bottom=y+16+cap*scale
            g.setShouldAntialias(false);g.interpolationQuality = .none
            g.draw(image,in:CGRect(x:x+(cellWidth-entry.width*scale)/2,y:height-bottom,
                                   width:entry.width*scale,height:entry.height*scale))
            text(entry.nameKo,x+cellWidth/2,bottom+8,14,ink,true,cellWidth-16)
            text(entry.id,x+cellWidth/2,bottom+30,11,muted,true,cellWidth-16)
        }
        top+=((group.count+columns-1)/columns)*cellHeight+24
    }
    text(silhouette ? "색과 표면 디테일을 없애고 물건 자체의 외곽을 비교합니다.":"투명 PNG 원본의 색 그대로입니다. 배경·글자는 검토 시트에만 들어갑니다.",margin,height-31,12,muted)
    let image=g.makeImage()!,path=output.appendingPathComponent(file)
    let destination=CGImageDestinationCreateWithURL(path as CFURL,UTType.png.identifier as CFString,1,nil)!
    CGImageDestinationAddImage(destination,image,nil)
    guard CGImageDestinationFinalize(destination) else { throw NSError(domain:"relic-review",code:2) }
}
try sheet("light","relics-color-light-8x.png")
try sheet("dark","relics-color-dark-8x.png")
try sheet("silhouette","relics-silhouettes-8x.png")
print("Rendered three labeled \(width)×\(height) review sheets at exact 8×.")
